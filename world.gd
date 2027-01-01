extends Node3D
## Builds the world: land, desert, trails, grass, mist and light. Trees and rocks are in nature.gd, houses in town.gd.

const SPAWN := Vector2(0, 22)
const EDGE_N := -84.0
const LIMIT := 112.0
const HILL := Vector2(55, -10)      # the great dune

var rng := RandomNumberGenerator.new()
var nz := FastNoiseLite.new()
var player: Player
var hud
var pack: Inventory             # the screen E opens
var foot: Array = []       # Rect2 footprints where no grass grows
var grass: Array = []
var sun: DirectionalLight3D
var env: Environment
var tx := {}
var loose_mat
var sky_mat: ShaderMaterial
var hour := 0
var mats := {}
var view_mats := {}
var sfx: Sfx
var fx: Fx
var own: Avatar                 # your own body, as it stands in the world
var weapons: Weapons
var view: View                 # third person
var debug: DebugDraw
var net: Net
var town: Town
var nature: Nature
var camps: Array = []
var _cache := {}
var zone_img: Image        # red: desert, green: trail. Half a metre to a pixel
var _feet := {}            # foot, sorted into 4 m squares

func sh(p, d := {}):
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % p)
	for k in d: m.set_shader_parameter(k, d[k])
	for u in m.shader.get_shader_uniform_list(): if tx.has(u.name): m.set_shader_parameter(u.name, tx[u.name])
	return m
func hgt(x: float, z: float) -> float:
	var de := desert(x, z); var y := nz.get_noise_2d(x, z) * 4.5
	if de > 0: var u := (x * .82 + z * .36) * .105 + nz.get_noise_2d(x * .6 + 90, z * .6) * 2.6; y = lerpf(y, y * .5 + 2.6 * pow(1.0 - absf(sin(u)), 1.4) - .4, de) # dunes, sharp along the crest
	var d := Vector2(x, z).distance_to(HILL)
	y = lerpf(y, 0.0, exp(-d * d / 900.0)) + 24.0 * exp(-d * d / (2 * 25.0 * 25.0))
	y += 16.0 * smoothstep(88.0, 135.0, maxf(absf(x), z))
	var td := Vector2(x, z).distance_to(Town.AT); if td < Town.FLAT + 10.0: y = lerpf(1.0, y, smoothstep(Town.FLAT, Town.FLAT + 10.0, td))
	for c in CAMPS: var q := Vector2(x, z).distance_to(c[0]); if q < 16.0: y = lerpf(_flat(c[0]), y, smoothstep(7.0, 16.0, q))
	return y
## 0 in the meadow and forest, 1 in the desert to the east.
func desert(x: float, z: float) -> float: return smoothstep(-6.0, 6.0, x - (29.0 - .17 * z + nz.get_noise_2d(x * .9 + 300, z * 1.4) * 16.0))
func trail(x: float, z: float) -> float: return zone_img.get_pixel(clampi(int((x / 280 + .5) * 560), 0, 559), clampi(int((z / 280 + .5) * 560), 0, 559)).g
## Paints where the desert and the trails are, once, for the ground, the grass and the trees to share.
func _zones():
	var a := Image.create(140, 140, false, Image.FORMAT_RGB8); for i in 140: for j in 140: a.set_pixel(i, j, Color(desert((i + .5) * 2 - 140, (j + .5) * 2 - 140), 0, 0))
	a.resize(560, 560, Image.INTERPOLATE_BILINEAR); zone_img = a
	for t in Nature.TRAILS:
		var c := Curve2D.new(); for i in t.size(): var h: Vector2 = (t[mini(i + 1, t.size() - 1)] - t[maxi(i - 1, 0)]) * .17; c.add_point(t[i], -h, h)
		var L := c.get_baked_length(); var s := 0.0
		while s <= L:
			var p := c.sample_baked(s); var w := 1.3 + nz.get_noise_2d(p.x * 6, p.y * 6) * .9; s += .5; var o := (p / 280 + Vector2.ONE * .5) * 560
			for x in range(-6, 7): for y in range(-6, 7):
				var q := Vector2i(o) + Vector2i(x, y); if q.x < 0 or q.y < 0 or q.x > 559 or q.y > 559: continue
				var v := 1 - smoothstep(w * .55, w * 1.35, (Vector2(q) + Vector2.ONE * .5 - o).length() * .5); var k := zone_img.get_pixelv(q); if v > k.g: k.g = v; zone_img.set_pixelv(q, k)
	tx.zone_map = ImageTexture.create_from_image(zone_img)
## Is something standing here, so no grass can grow?
func blocked(x: float, z: float) -> bool:
	if _feet.size() == 0 and foot.size() > 0 or _feet.get("n", 0) != foot.size():
		_feet = {"n": foot.size()}
		for r in foot: for i in range(floori(r.position.x / 4), floori(r.end.x / 4) + 1): for j in range(floori(r.position.y / 4), floori(r.end.y / 4) + 1): _feet.get_or_add(Vector2i(i, j), []).append(r)
	for r in _feet.get(Vector2i(floori(x / 4), floori(z / 4)), []): if r.has_point(Vector2(x, z)): return true
	return false
func _flat(p: Vector2) -> float: return nz.get_noise_2d(p.x, p.y) * 4.5
func add(mesh: Mesh, mat, pos := Vector3.ZERO, rot := Vector3.ZERO, sc := Vector3.ONE, par: Node = self) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = mesh; i.material_override = mat; i.position = pos; i.rotation_degrees = rot; i.scale = sc; par.add_child(i); return i
func cyl(r, h, r2 := -1.0):
	var c := CylinderMesh.new(); c.bottom_radius = r; c.top_radius = r if r2 < 0 else r2; c.height = h; c.radial_segments = 28; return c
func tor(a, b):
	var t := TorusMesh.new(); t.inner_radius = a; t.outer_radius = b; return t
func box(x, y, z):
	var b := BoxMesh.new(); b.size = Vector3(x, y, z); return b
func sph(r):
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2; return s
func body(shape: Shape3D, xf: Transform3D, made_of := "stone"):
	var b := StaticBody3D.new(); b.set_meta("made_of", made_of); var c := CollisionShape3D.new(); c.shape = shape; b.add_child(c); b.transform = xf; add_child(b)
func multi(mesh, mat, xs: Array, cs := [], shadow := true):
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = cs.size() > 0; mm.mesh = mesh; mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
		if cs.size() > 0: mm.set_instance_custom_data(i, cs[i])
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = mat; add_child(n)
	if not shadow: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

## Something to climb (rope) or ride (zipline). The player finds it through player.lines.
func pipe(points: Array, rope: bool) -> Dictionary:
	var cv := Curve3D.new(); cv.bake_interval = .25
	for i in points.size(): var h: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) * (0.0 if rope else .17); cv.add_point(points[i], -h, h)
	var L := cv.get_baked_length(); var n := maxi(8, int(L / (.55 if rope else 1.2)))
	for k in 3: # three twisted strands
		var q := []; for i in n * 4 + 1: var t := L * i / (n * 4); q.append(cv.sample_baked(t, not rope) + Vector3(cos(t * 9 + k * TAU / 3), sin(t * 9 + k * TAU / 3) * (0.0 if rope else 1.0), sin(t * 9 + k * TAU / 3)) * .024)
		add(Kit.tube(q, .030, 6), mats.rope)
	var d := {"curve": cv, "len": L, "rope": rope}; player.lines.append(d); return d

func _ready():
	rng.seed = 7; nz.seed = 4; nz.frequency = .02
	for a in _keys(): _bind(a[0], a[1])
	tx.brush = load("res://tex/brush.png"); tx.ground_map = load("res://tex/meadow.png"); _zones()
	var pm := func(lit: Color, shade: Color, d := {}): d.lit = lit; d.shade = shade; d.local = d.get("local", true); return sh("paint", d)
	var M := {
		"iron": pm.call(Color(.27, .33, .47), Color(.10, .10, .22), {"edge": 0.5, "gloss": .55, "strokes": .35, "rim_k": .35}),
		"steel": pm.call(Color(.86, .90, .96), Color(.38, .42, .60), {"gloss": .75, "metal": .2, "strokes": .25}),
		"wood": pm.call(Color(.86, .54, .30), Color(.40, .19, .18), {"edge": 0.45, "gloss": .25, "strokes": .9, "scale": .6}),
		"rock": pm.call(Color(.93, .82, .82), Color(.64, .52, .64), {"strata": 1.0, "gloss": .22, "strokes": .16, "local": false, "scale": .10, "mossy": 0.0, "rim_k": .18, "edge": .22, "edge_col": Color(.93, .98, .97)}),
		"loose": pm.call(Color(.97, .88, .90), Color(.56, .46, .66), {"gloss": .22, "strokes": .55, "local": false, "scale": .2, "rim_k": .15}),
		"rope": pm.call(Color(.95, .78, .48), Color(.55, .34, .22), {"gloss": .1}), "stone": sh("stone")}
	loose_mat = M.loose
	var bt := func(lit: Color, shade: Color) -> Material: return sh("person", {"textured": true, "tex": load("res://tex/kit/bones.jpg"), "lit": lit, "shade": shade, "gloss": .28, "strokes": .35})
	M.bone_skin = bt.call(Color(1.62, 1.50, 1.30), Color(.92, .72, .84)); M.bone_cool = bt.call(Color(1.42, 1.52, 1.56), Color(.66, .72, 1.0)); M.bone_dark = bt.call(Color(1.40, 1.08, .92), Color(.76, .46, .62)); M.bone_eye = sh("eye")
	M.weapon = sh("person", {"textured": true, "tex": load("res://tex/kit/weapons.png"), "lit": Color(1.10, 1.08, 1.0), "shade": Color(.70, .72, .80), "gloss": .5, "strokes": .2}); M.gun = sh("person", {"textured": true, "tex": load("res://tex/kit/gun.png"), "lit": Color(1.15, 1.12, 1.05), "shade": Color(.62, .60, .74), "gloss": .55, "strokes": .2}); M.zone = sh("zone"); M.zone_fill = sh("zone", {"fill": true}); M.swoosh = sh("swoosh")
	for q in [["hex", Color(1, .16, .45), 3.0], ["beam", Color(1, .12, .10), 3.0]]: var e := StandardMaterial3D.new(); e.albedo_color = q[1]; e.emission_enabled = true; e.emission = q[1]; e.emission_energy_multiplier = q[2]; e.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL; e.rim_enabled = true; M[q[0]] = e
	M.bone = pm.call(Color(1, .93, .76), Color(.66, .46, .44), {"gloss": .5}); M.cloth = pm.call(Color(.98, .80, .46), Color(.62, .32, .30), {"gloss": .1, "strokes": .8, "scale": .5}); M.cloth2 = pm.call(Color(.96, .34, .32), Color(.44, .10, .30), {"gloss": .1, "strokes": .8, "scale": .5}); M.grass_bit = pm.call(Color(.45, .84, .42), Color(.10, .42, .30), {"gloss": .1, "strokes": .2}); M.fire = sh("fire")
	mats = M; M.sand = pm.call(Color(.98, .74, .42), Color(.72, .40, .26), {"gloss": .1, "strokes": .2})
	var sg := func(d: Dictionary) -> Material: return sh("person", {"textured": true, "tex": load("res://tex/spark_gun.png"), "lit": Color(1.15, 1.12, 1.05), "shade": Color(.62, .60, .74), "gloss": .45, "strokes": .0}.merged(d, true)) # our own guns: painted, glowing, and a cell that is spent
	M.spark_body = sg.call({}); M.spark_glow = sg.call({"lit": Color(1, 1, 1), "shade": Color(.8, .85, .9), "glow": 1.1}); M.spark_dead = sg.call({"lit": Color(.20, .24, .28), "shade": Color(.12, .14, .20)})
	for k in ["spark_body", "spark_glow", "spark_dead"]: view_mats[k] = (M[k] as ShaderMaterial).duplicate(); view_mats[k].set_shader_parameter("view", true)
	for k in ["gun", "weapon"]: view_mats[k] = (M[k] as ShaderMaterial).duplicate(); view_mats[k].set_shader_parameter("view", true); view_mats[k].set_shader_parameter("lit", Color(.92, .92, .90)); view_mats[k].set_shader_parameter("shade", Color(.80, .80, .92))
	player = Player.new() if Hero.OLD in OS.get_cmdline_user_args() else Hero.new(); add_child(player); net = Net.new(); net.name = "Net"; net.world = self; add_child(net)
	_land(); _camp_spots(); foot.append_array(Town.footprints()); town = Town.new(); town.world = self; add_child(town); town.build(); nature = Nature.new(); nature.world = self; add_child(nature); nature.build(); _mist_and_light(); _grass()
	hud = preload("res://hud.gd").new(); hud.world = self; add_child(hud)
	sfx = Sfx.new(); sfx.world = self; add_child(sfx); fx = Fx.new(); fx.world = self; add_child(fx); fx.setup()
	own = Avatar.new(); own.own = true; own.world = self; add_child(own); player.struck.connect(func(blow): own.act(Net.HURT, blow); net.act(Net.HURT, blow)); weapons = Weapons.new(); weapons.world = self; weapons.player = player; player.cam.add_child(weapons); view = View.new(); view.world = self; add_child(view); debug = DebugDraw.new(); debug.world = self; add_child(debug); player.died.connect(_on_died); pack = Inventory.new(); pack.world = self; add_child(pack); _make_camps()
	respawn(); net.start_from_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("testnet"): var tn = load("res://tests_net.gd").new(); tn.world = self; tn.mode = a; add_child(tn); continue
		if a == "tour": var tb = load("res://tour.gd").new(); tb.world = self; add_child(tb)
		if a == "bench": var bn = load("res://bench.gd").new(); bn.world = self; add_child(bn)
		if a.begins_with("test") or a.begins_with("shots") or a.begins_with("fight"):
			var t = load("res://tests.gd").new(); t.world = self; t.mode = a; add_child(t)

func _keys(): return [["fwd", [KEY_W, KEY_UP]], ["back", [KEY_S, KEY_DOWN]], ["left", [KEY_A, KEY_LEFT]], ["right", [KEY_D, KEY_RIGHT]], ["jump", [KEY_SPACE]], ["dash", [KEY_SHIFT]], ["crouch", [KEY_CTRL, KEY_C]], ["grab", [KEY_F]], ["bag", [KEY_E, KEY_TAB]], ["bash", [KEY_V]], ["restart", [KEY_T]], ["reload", [KEY_R]], ["attack", [-1]], ["aim", [-2]], ["weapon1", [KEY_1]], ["weapon2", [KEY_2]], ["swap", [-4, -5, KEY_Q]], ["help", [KEY_H]], ["pause", [KEY_ESCAPE]], ["night", [KEY_N]], ["view", [KEY_F5]], ["debug", [KEY_F3]], ["oldrun", [KEY_F4]]]
func _bind(n, ks):
	if InputMap.has_action(n): return
	InputMap.add_action(n)
	for k in ks:
		if k < 0: var m := InputEventMouseButton.new(); m.button_index = -k; InputMap.action_add_event(n, m) # negative = mouse button
		else: var e := InputEventKey.new(); e.physical_keycode = k; InputMap.action_add_event(n, e)

func impact(h: Dictionary, n := 6, sp := 4.0): # chips and sound that match whatever was hit
	var k: String = h.collider.get_meta("made_of", "stone") if h.collider else "stone"; if k == "ground" and desert(h.position.x, h.position.z) > .5: k = "sand"
	match k:
		"wood": fx.chips(h.position, h.normal, mats.wood, n + 4, sp, Vector3(.42, 2.4, .5)); fx.chips(h.position, h.normal, mats.bone, int(n * .7), sp, Vector3(.3, 1.8, .35)); sfx.at("wood", h.position, .8)
		"metal": fx.chips(h.position, h.normal, fx.spark, n + 2, sp * 1.5, Vector3(.35, 1.2, .35)); sfx.at("clang", h.position, .5)
		"cloth": fx.chips(h.position, h.normal, mats.cloth, n, sp * .6, Vector3(1.2, .25, 1.2)); sfx.at("thud", h.position, .5, 1.2)
		"sand": fx.chips(h.position, h.normal, mats.sand, n + 2, sp * .8, Vector3(.4, .4, .4)); sfx.at("thud", h.position, .4, 1.2)
		"ground", "plant": fx.chips(h.position, h.normal, mats.grass_bit, n + 2, sp, Vector3(.5, 1.7, .22)); sfx.at("thud", h.position, .5)
		_: fx.chips(h.position, h.normal, mats.loose, n, sp); sfx.at("clang", h.position, .45, .8)
const CAMPS := [[Vector2(-50, -2), [0, 1, 2, 0], 11], [Vector2(32, 52), [0, 3, 2, 1, 5, 6], 23], [Vector2(-38, -44), [4, 0, 2, 3, 1, 7, 8, 6], 37]] # who holds each camp, see arsenal.gd
func shared(k: String, make: Callable) -> Mesh:
	if not _cache.has(k): _cache[k] = make.call()
	return _cache[k]
func _camp_spots(): for c in CAMPS: foot.append(Rect2(c[0].x - 4.2, c[0].y - 4.2, 8.4, 8.4))
func _make_camps():
	for c in camps: c.queue_free()
	camps = []
	for i in CAMPS.size(): camps.append(null); make_camp(i)
func make_camp(i: int):
	if camps[i]: camps[i].queue_free()
	var c: Array = CAMPS[i]; var n := Camp.new(); n.world = self; n.ci = i; camps[i] = n; add_child(n); n.build(c[0], c[1], c[2])
## The closest player an enemy could go for, on any computer.
func nearest_player(at: Vector3):
	var best = player; var bd := INF if player.dead else player.global_position.distance_squared_to(at)
	for a in net.avatars.values(): var d: float = INF if a.dead else a.global_position.distance_squared_to(at); if d < bd: bd = d; best = a
	return best
func _on_died():
	hud.toast("You died"); await get_tree().create_timer(2.0).timeout; respawn()

func respawn():
	if net.mode != Net.OFF: var a := randf() * TAU; var p := Town.AT + Vector2(cos(a), sin(a)) * 3.0 + Vector2(0, 3); player.teleport(Vector3(p.x, hgt(p.x, p.y) + .3, p.y), 0); return # online, everyone starts in town
	player.teleport(Vector3(SPAWN.x, hgt(SPAWN.x, SPAWN.y) + .3, SPAWN.y), deg_to_rad(38))

func _physics_process(_d):
	if Inp.tap("night"): set_time(hour + 1)
	if player.global_position.y < -30: respawn()

func _land():
	var N := 280; var S := 1.0
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in N + 1:
		for j in N + 1:
			var x := (j - N / 2.0) * S; var z := (i - N / 2.0) * S; st.add_vertex(Vector3(x, hgt(x, z), z))
	for i in N:
		for j in N:
			var a := i * (N + 1) + j
			for k in [a, a + 1, a + N + 1, a + 1, a + N + 2, a + N + 1]: st.add_index(k)
	st.generate_normals(); var m := st.commit(); add(m, sh("terrain")); body(m.create_trimesh_shape(), Transform3D(), "ground")
	# invisible limits: the mist to the north, high ground elsewhere
	for w in [[Vector3(0, 40, EDGE_N - 1), Vector3(400, 200, 2)], [Vector3(LIMIT, 40, 0), Vector3(2, 200, 400)], [Vector3(-LIMIT, 40, 0), Vector3(2, 200, 400)], [Vector3(0, 40, LIMIT), Vector3(400, 200, 2)]]:
		var b := BoxShape3D.new(); b.size = w[1]; body(b, Transform3D(Basis(), w[0]))

func _tuft(fans: int, leaves: int, fine: bool) -> ArrayMesh:
	## crossed fans of broad, round-tipped leaves
	var g := SurfaceTool.new(); g.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pf := [[0.0, .32], [.42, .95], [.80, .82], [.96, .38], [1.0, .06]] if fine else [[0.0, .55], [.72, 1.0], [1.0, .35]]
	for f in fans:
		var side := Vector3.RIGHT.rotated(Vector3.UP, PI * f / fans + rng.randf_range(-.25, .25)); var fwd := side.cross(Vector3.UP)
		for l in leaves:
			var u := (l + .5) / leaves * 2.0 - 1.0; var a := u * .62 + rng.randf_range(-.10, .10); var h := rng.randf_range(.25, .37) * (1.0 - .28 * absf(u)); var w := h * rng.randf_range(.13, .175)
			var up := (Vector3.UP * cos(a) + side * sin(a)); var sd := (side * cos(a) - Vector3.UP * sin(a)); var o := side * u * .17 + fwd * rng.randf_range(-.05, .05) + Vector3.DOWN * .03; var tone := rng.randf(); var bend := fwd * rng.randf_range(-.10, .10)
			for i in pf.size() - 1:
				var q := []; for e in 2: var y: float = pf[i + e][0]; var c := o + up * y * h + bend * y * y * h; q.append([c - sd * w * pf[i + e][1], y]); q.append([c + sd * w * pf[i + e][1], y])
				for k in [0, 1, 2, 1, 3, 2]: g.set_uv(Vector2(tone, q[k][1])); g.set_normal(Vector3.UP); g.add_vertex(q[k][0])
	return g.commit()

func _grass():
	var near := _tuft(2, 6, true); var farm := _tuft(2, 3, false); var mat = sh("grass"); var C := 20; var im: Image = (tx.ground_map as Texture2D).get_image(); if im.is_compressed(): im.decompress()
	var W := im.get_width()
	for cx in range(-6, 6):
		for cz in range(-5, 6):
			var xs := []; var cs := []; var o := Vector3((cx + .5) * C, 0, (cz + .5) * C); o.y = hgt(o.x, o.z)
			for i in 2100:
				var x := (cx + rng.randf()) * C; var z := (cz + rng.randf()) * C
				var px := im.get_pixel(clampi(int((x / 280.0 + .5) * W), 0, W - 1), clampi(int((z / 280.0 + .5) * W), 0, W - 1))
				if px.a > .45: continue
				var zc := zone_img.get_pixel(clampi(int((x / 280 + .5) * 560), 0, 559), clampi(int((z / 280 + .5) * 560), 0, 559)); if zc.g > .42 or zc.r > .16 + .5 * absf(nz.get_noise_2d(x * 9, z * 9)): continue
				if blocked(x, z): continue
				var y := hgt(x, z); if absf(hgt(x + .5, z) - y) > .70 or absf(hgt(x, z + .5) - y) > .70: continue
				xs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(.8, 1.25) * lerpf(1.15, .70, px.a * 2.0)), Vector3(x, y, z) - o)); cs.append(px)
			if xs.is_empty(): continue
			for v in [[near, 0.0, 28.0], [farm, 28.0, 82.0]]: var half: bool = v[0] == farm; var tufts := xs.slice(0, xs.size() / 2).map(func(q): return q.scaled_local(Vector3.ONE * 1.3)) if half else xs; var n = multi(v[0], mat, tufts, cs, false); n.set_meta("tufts", tufts); n.position = o; n.visibility_range_begin = v[1]; n.visibility_range_end = v[2]; n.extra_cull_margin = 1.0; grass.append(n)

func _mist_and_light():
	sun = DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-38, 128, 0); sun.shadow_enabled = true; sun.shadow_blur = 1.5; sun.shadow_normal_bias = 5.0; sun.shadow_bias = .10; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.directional_shadow_split_1 = .22; sun.directional_shadow_max_distance = 95; add_child(sun)
	var we := WorldEnvironment.new(); env = Environment.new(); we.environment = env; add_child(we); var en := env
	sky_mat = sh("sky"); var sk := Sky.new(); sk.sky_material = sky_mat; sk.process_mode = Sky.PROCESS_MODE_QUALITY; en.sky = sk; en.background_mode = Environment.BG_SKY; en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; en.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	en.tonemap_mode = Environment.TONE_MAPPER_LINEAR; en.adjustment_enabled = true; en.glow_enabled = true; en.glow_intensity = .35; en.glow_bloom = .04; en.glow_hdr_threshold = 1.05
	en.fog_enabled = true; en.fog_sky_affect = 0.0
	en.volumetric_fog_enabled = true; en.volumetric_fog_density = 0.0; en.volumetric_fog_length = 200; en.volumetric_fog_detail_spread = 1.6; en.volumetric_fog_ambient_inject = .6; en.volumetric_fog_sky_affect = 1.0
	var n3 := FastNoiseLite.new(); n3.seed = 3; n3.frequency = .035; n3.fractal_octaves = 3; var im := n3.get_seamless_image_3d(48, 48, 48); var t3 := ImageTexture3D.new(); t3.create(im[0].get_format(), 48, 48, 48, false, im)
	var fv := FogVolume.new(); fv.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX; fv.size = Vector3(420, 110, 150); fv.position = Vector3(0, 38, -138); fv.material = sh("mist", {"vol": t3}); add_child(fv)
	set_time(0)

func set_time(t: int) -> void:
	## 0 midday, 1 sunset, 2 night
	hour = t % 3; var en := env; var T: Dictionary = [
		{"sun": Color(1.0, .89, .68), "se": 1.62, "ang": Vector3(-44, 128, 0), "amb": Color(.60, .62, .90), "ae": .56, "fog": Color(.66, .76, .94), "fd": .0022, "sat": 1.08, "bg": 1.0},
		{"sun": Color(1.0, .74, .52), "se": 1.45, "ang": Vector3(-24, 128, 0), "amb": Color(.70, .52, .90), "ae": .66, "fog": Color(.78, .55, .56), "fd": .0066, "sat": 1.06, "bg": 1.0},
		{"sun": Color(.38, .66, 1.0), "se": .62, "ang": Vector3(-44, 128, 0), "amb": Color(.07, .30, .80), "ae": .66, "fog": Color(.02, .17, .42), "fd": .010, "sat": 1.10, "bg": .8}][hour]
	sun.light_color = T.sun; sun.light_energy = T.se; sun.rotation_degrees = T.ang; sun.light_volumetric_fog_energy = .6; en.ambient_light_color = T.amb; en.ambient_light_energy = T.ae
	en.fog_light_color = T.fog; en.fog_density = T.fd; en.fog_sun_scatter = .10 if hour == 1 else 0.0; en.adjustment_saturation = T.sat; en.adjustment_contrast = 1.05; en.background_energy_multiplier = T.bg
	sky_mat.set_shader_parameter("night", 1.0 if hour == 2 else 0.0); sky_mat.set_shader_parameter("dusk", 1.0 if hour == 1 else 0.0)
