extends Node3D
## Builds the whole test map in code: land, course, pipes, engine, mist.

const SPAWN := Vector2(0, 22)
const EDGE_N := -84.0
const LIMIT := 112.0
const HILL := Vector2(55, -10)
const CX := -20.0          # the climbing course runs north along this line

var rng := RandomNumberGenerator.new()
var nz := FastNoiseLite.new()
var player: Player
var hud
var course: Array = []     # ring positions, in order
var zones: Array = []      # {p, r, t}: hints shown near each station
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
var weapons: Weapons
var factory: Factory
var builder: Builder
var net: Net
var town: Town
var camps: Array = []
var _cache := {}
var ring_mesh: MeshInstance3D
var P := 0.0               # height of the course's top platform
var T := 0.0               # height of the course's middle platforms

func sh(p, d := {}):
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % p)
	for k in d: m.set_shader_parameter(k, d[k])
	for u in m.shader.get_shader_uniform_list(): if tx.has(u.name): m.set_shader_parameter(u.name, tx[u.name])
	return m
func hgt(x: float, z: float) -> float:
	var y := nz.get_noise_2d(x, z) * 4.5
	var d := Vector2(x, z).distance_to(HILL)
	y = lerpf(y, 0.0, exp(-d * d / 900.0)) + 24.0 * exp(-d * d / (2 * 25.0 * 25.0))
	var e := maxf(absf(x), z)
	y += 16.0 * smoothstep(88.0, 135.0, e)
	var pd := Vector2(x, z).distance_to(Vector2(12.5, -23.5)); if pd < 24.0: y = lerpf(1.2, y, smoothstep(14.0, 24.0, pd))
	var yd := Vector2(x, z).distance_to(YARD); if yd < 22.0: y = lerpf(1.0, y, smoothstep(13.0, 22.0, yd))
	var td := Vector2(x, z).distance_to(Town.AT); if td < Town.FLAT + 10.0: y = lerpf(1.0, y, smoothstep(Town.FLAT, Town.FLAT + 10.0, td))
	for c in CAMPS: var q := Vector2(x, z).distance_to(c[0]); if q < 16.0: y = lerpf(_flat(c[0]), y, smoothstep(7.0, 16.0, q))
	return y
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
func block(c: Vector3, s: Vector3, mat, trim = null):
	## c is the centre of the TOP face
	add(Kit.rbox(s, .22), mat, c - Vector3(0, s.y * .5, 0)); var b := BoxShape3D.new(); b.size = s; body(b, Transform3D(Basis(), c - Vector3(0, s.y * .5, 0)))
	foot.append(Rect2(c.x - s.x * .5 - .5, c.z - s.z * .5 - .5, s.x + 1.0, s.z + 1.0))
	var caps := []; var bol := []; var bar := []
	for ax in [0, 2]: # individual cap stones all round, and a brass edge where you can grab
		var o: int = 2 - ax; var L: float = s[ax]
		for sd in [-1.0, 1.0]:
			var a := -L * .5
			while a < L * .5 - .05:
				var w := minf(rng.randf_range(1.0, 1.7), L * .5 - a); if L * .5 - a - w < .4: w = L * .5 - a
				var sz := Vector3.ONE * .42; sz[ax] = w - .025; sz[o] = .70; sz.y = .44
				var p := Vector3(0, -.222 + rng.randf_range(-.012, .0), 0); p[ax] = a + w * .5; p[o] = sd * (s[o] * .5 - .27 + rng.randf_range(0, .035)); caps.append([Kit.rbox(sz, .13), Transform3D(Basis(Vector3.UP, rng.randf_range(-.012, .012)), p)]); a += w
			if trim:
				var q := Vector3.ONE * .10; q[ax] = L + .34; q.y = .17; var p := Vector3(0, -.055, 0); p[o] = sd * (s[o] * .5 + .125); bar.append([Kit.rbox(q, .045), Transform3D(Basis(), p)])
				var up := Vector3.ZERO; up[o] = sd
				for k in int(L / 1.2) + 1: var v := p; v[ax] = -L * .5 + .1 + k * (L - .2) / int(L / 1.2); v += up * .05; bol.append([Kit.rivet(.05), Kit.X(v, up)])
	add(Kit.merge(caps), loose_mat, c)
	if trim: add(Kit.merge(bar + bol), trim, c)
	for k in 2: # stepped footing
		var g := minf(hgt(c.x, c.z), minf(hgt(c.x - s.x * .5, c.z), hgt(c.x + s.x * .5, c.z))); if c.y - s.y < g + .3: add(Kit.rbox(Vector3(s.x + .36 + .3 * k, 2.4, s.z + .36 + .3 * k), .07), mat, Vector3(c.x, g - .55 - .32 * k, c.z))
func multi(mesh, mat, xs: Array, cs := [], shadow := true):
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = cs.size() > 0; mm.mesh = mesh; mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
		if cs.size() > 0: mm.set_instance_custom_data(i, cs[i])
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = mat; add_child(n)
	if not shadow: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func pipe(points: Array, M: Dictionary, rope := false, post_every := 0) -> Dictionary:
	var cv := Curve3D.new(); cv.bake_interval = .25
	for i in points.size():
		var a: Vector3 = points[maxi(i - 1, 0)]; var b: Vector3 = points[mini(i + 1, points.size() - 1)]
		var h := (b - a) * (0.0 if rope else .19); cv.add_point(points[i], -h, h)
	var L := cv.get_baked_length(); var n := maxi(8, int(L / .55)); var pts := []
	for i in n + 1: pts.append(cv.sample_baked(L * i / n, true))
	if rope:
		for k in 3: # three twisted strands
			var q := []; for i in n * 4 + 1: var t := L * i / (n * 4); q.append(cv.sample_baked(t) + Vector3(cos(t * 9 + k * TAU / 3), 0, sin(t * 9 + k * TAU / 3)) * .024)
			add(Kit.tube(q, .030, 6), M.rope)
	else:
		add(Kit.tube(pts, .27, 18), M.spark)
		# brass coupling: collar, two flanges, bolts
		var cp := [[Kit.lathe([[.27, -.20], [.31, -.20], [.31, -.10], [.40, -.09], [.42, -.07], [.42, -.015], [.40, .0], [.42, .015], [.42, .07], [.40, .09], [.31, .10], [.31, .20], [.27, .20]], 28), Transform3D()]]
		for x in Kit.around(.365, 8, .07, false): cp.append([Kit.bolt(.026), x])
		for x in Kit.around(.365, 8, -.07, false): cp.append([Kit.bolt(.026), x * Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO)])
		var xs := []; for i in range(2, n - 1, 5): xs.append(Kit.X(pts[i], pts[i + 1] - pts[i - 1]))
		multi(Kit.merge(cp), M.brass, xs)
		for i in [0, n]: var d: Vector3 = pts[1] - pts[0] if i == 0 else pts[n] - pts[n - 1]; add(Kit.lathe([[.0, -.16], [.36, -.16], [.44, -.10], [.44, .10], [.36, .16], [.0, .16]], 28), M.brass, pts[i]).basis = Kit.X(Vector3.ZERO, d).basis
		if post_every > 0:
			for i in range(post_every / 2, n, post_every):
				var p: Vector3 = pts[i]; var y := hgt(p.x, p.z); var h := p.y - y
				if h < 1.5: continue
				var t := h - .55; var ir := [[Kit.lathe([[.62, -.8], [.62, .12], [.56, .18], [.40, .22], [.30, .45], [.21, .75], [.19, 1.0], [.24, 1.03], [.24, 1.12], [.18, 1.16], [.13, t - .5], [.19, t - .46], [.19, t - .36], [.14, t - .32], [.16, t - .1], [.30, t], [.30, t + .06], [0, t + .06]], 20), Transform3D()]]
				var d: Vector3 = pts[i + 1] - pts[i - 1]; d.y = 0; var by := Basis.looking_at(d.normalized())
				ir.append([Kit.ring(.36, .06, .09), Transform3D(by * Basis(Vector3.RIGHT, PI / 2), Vector3(0, h, 0))]); ir.append([Kit.rbox(Vector3(.62, .12, .24), .03), Transform3D(by, Vector3(0, t + .10, 0))])
				for x in Kit.around(.50, 6, .17, false): ir.append([Kit.bolt(.05), x])
				add(Kit.merge(ir), M.iron, Vector3(p.x, y, p.z)); foot.append(Rect2(p.x - .7, p.z - .7, 1.4, 1.4))
	var d := {"curve": cv, "len": L, "rope": rope}; player.lines.append(d); return d

func _ready():
	rng.seed = 7; nz.seed = 4; nz.frequency = .02
	for a in _keys(): _bind(a[0], a[1])
	tx.brush = load("res://tex/brush.png"); tx.ground_map = load("res://tex/meadow.png")
	var pm := func(lit: Color, shade: Color, d := {}): d.lit = lit; d.shade = shade; d.local = d.get("local", true); return sh("paint", d)
	var M := {
		"brass": pm.call(Color(1.0, .70, .22), Color(.62, .27, .16), {"edge": 0.55, "gloss": .72, "metal": .25, "strokes": .30, "rim_k": .30}),
		"copper": pm.call(Color(1.0, .45, .30), Color(.52, .13, .24), {"edge": 0.5, "gloss": .70, "metal": .25, "strokes": .30, "rim_k": .30}),
		"iron": pm.call(Color(.27, .33, .47), Color(.10, .10, .22), {"edge": 0.5, "gloss": .55, "strokes": .35, "rim_k": .35}),
		"steel": pm.call(Color(.86, .90, .96), Color(.38, .42, .60), {"gloss": .75, "metal": .2, "strokes": .25}),
		"cream": pm.call(Color(.86, .79, .68), Color(.50, .43, .56), {"edge": .7, "edge_col": Color(1, 1, .96), "gloss": .5, "strokes": .28, "rim_k": .25}),
		"teal": pm.call(Color(.08, .58, .62), Color(.04, .27, .48), {"edge": .85, "gloss": .62, "strokes": .35, "rim_k": .3}),
		"navy": pm.call(Color(.16, .20, .42), Color(.07, .07, .22), {"edge": .6, "edge_col": Color(.62, .66, .80), "gloss": .5, "strokes": .35, "rim_k": .3}),
		"red": pm.call(Color(.93, .24, .22), Color(.45, .06, .20), {"edge": 0.6, "gloss": .62, "strokes": .30}),
		"wood": pm.call(Color(.86, .54, .30), Color(.40, .19, .18), {"edge": 0.45, "gloss": .25, "strokes": .9, "scale": .6}),
		"rock": pm.call(Color(.93, .82, .82), Color(.64, .52, .64), {"strata": 1.0, "gloss": .22, "strokes": .16, "local": false, "scale": .10, "mossy": 0.0, "rim_k": .18, "edge": .22, "edge_col": Color(.93, .98, .97)}),
		"cliff": sh("cliff"),
		"loose": pm.call(Color(.97, .88, .90), Color(.56, .46, .66), {"gloss": .22, "strokes": .55, "local": false, "scale": .2, "rim_k": .15}),
		"rope": pm.call(Color(.95, .78, .48), Color(.55, .34, .22), {"gloss": .1}), "spark": sh("spark"), "stone": sh("stone")}
	loose_mat = M.loose
	var bt := func(lit: Color, shade: Color) -> Material: return sh("person", {"textured": true, "tex": load("res://tex/kit/bones.jpg"), "lit": lit, "shade": shade, "gloss": .28, "strokes": .35})
	M.bone_skin = bt.call(Color(1.62, 1.50, 1.30), Color(.92, .72, .84)); M.bone_cool = bt.call(Color(1.42, 1.52, 1.56), Color(.66, .72, 1.0)); M.bone_dark = bt.call(Color(1.40, 1.08, .92), Color(.76, .46, .62)); M.bone_eye = sh("eye")
	M.weapon = sh("person", {"textured": true, "tex": load("res://tex/kit/weapons.png"), "lit": Color(1.28, 1.36, 1.14), "shade": Color(.70, .80, .74), "gloss": .5, "strokes": .2}); M.zone = sh("zone"); M.zone_fill = sh("zone", {"fill": true}); M.swoosh = sh("swoosh")
	for q in [["hex", Color(1, .16, .45), 3.0], ["beam", Color(1, .12, .10), 3.0]]: var e := StandardMaterial3D.new(); e.albedo_color = q[1]; e.emission_enabled = true; e.emission = q[1]; e.emission_energy_multiplier = q[2]; e.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL; e.rim_enabled = true; M[q[0]] = e
	M.bone = pm.call(Color(1, .93, .76), Color(.66, .46, .44), {"gloss": .5}); M.cloth = pm.call(Color(.98, .80, .46), Color(.62, .32, .30), {"gloss": .1, "strokes": .8, "scale": .5}); M.cloth2 = pm.call(Color(.96, .34, .32), Color(.44, .10, .30), {"gloss": .1, "strokes": .8, "scale": .5}); M.grass_bit = pm.call(Color(.45, .84, .42), Color(.10, .42, .30), {"gloss": .1, "strokes": .2}); M.fire = sh("fire")
	mats = M; var vm := {"view": true, "strokes": .30, "rim_k": .3}
	for k in ["wood", "brass", "teal", "steel", "navy", "copper"]: view_mats[k] = (M[k] as ShaderMaterial).duplicate(); view_mats[k].set_shader_parameter("view", true); view_mats[k].set_shader_parameter("scale", 2.2); view_mats[k].set_shader_parameter("edge", .30); view_mats[k].set_shader_parameter("mist_k", 0.0)
	view_mats.spark = (M.spark as ShaderMaterial).duplicate(); view_mats.spark.set_shader_parameter("view", true); view_mats.spark.set_shader_parameter("along", 6.0); view_mats.spark.set_shader_parameter("power", 1.3)
	view_mats.gun = pm.call(Color(.20, .50, .56), Color(.055, .110, .235), vm.merged({"gloss": .50, "strokes": .24, "scale": 3.0, "edge": .34, "edge_col": Color(.62, .92, .90), "mist_k": 0.0}, true)); view_mats.walnut = pm.call(Color(1.0, .56, .25), Color(.50, .160, .165), vm.merged({"gloss": .35, "strokes": .50, "scale": 2.4, "edge": .20, "mist_k": 0.0}, true))
	view_mats.glove = pm.call(Color(.86, .46, .24), Color(.40, .13, .16), vm.merged({"gloss": .35, "scale": 3.0, "mist_k": 0.0})); view_mats.sleeve = pm.call(Color(.30, .36, .62), Color(.12, .11, .30), vm.merged({"gloss": .2, "scale": 3.0, "mist_k": 0.0}))
	player = Player.new(); add_child(player); net = Net.new(); net.name = "Net"; net.world = self; add_child(net)
	_land(); _course(M, M.stone, M.brass); _engine(M); _camp_spots(); foot.append_array(Town.footprints()); town = Town.new(); town.world = self; add_child(town); town.build(); _trees(M); _rocks(M); _mist_and_light(); _grass()
	ring_mesh = add(tor(1.80, 2.0), sh("spark", {"along": 6.0, "power": 1.6}))
	hud = preload("res://hud.gd").new(); hud.world = self; add_child(hud)
	sfx = Sfx.new(); sfx.world = self; add_child(sfx); sfx.place("engine", Vector3(12, hgt(12, -24) + 1.5, -24), .9, 7, 60); fx = Fx.new(); fx.world = self; add_child(fx); fx.setup()
	weapons = Weapons.new(); weapons.world = self; weapons.player = player; player.cam.add_child(weapons); player.died.connect(_on_died); _make_camps()
	factory = Factory.new(); factory.world = self; add_child(factory); factory.setup(); builder = Builder.new(); builder.world = self; builder.fac = factory; builder.player = player; add_child(builder); builder.setup()
	if OS.get_cmdline_user_args().is_empty(): factory.saving = true; factory.load_save()
	respawn(); net.start_from_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("testnet"): var tn = load("res://tests_net.gd").new(); tn.world = self; tn.mode = a; add_child(tn); continue
		if a == "tour": var tb = load("res://tour.gd").new(); tb.world = self; add_child(tb)
		if a == "bench": var bn = load("res://bench.gd").new(); bn.world = self; add_child(bn)
		if a.begins_with("test") or a.begins_with("shots") or a.begins_with("fight"):
			var t = load("res://tests.gd").new(); t.world = self; t.mode = a; add_child(t)

func _keys(): return [["fwd", [KEY_W, KEY_UP]], ["back", [KEY_S, KEY_DOWN]], ["left", [KEY_A, KEY_LEFT]], ["right", [KEY_D, KEY_RIGHT]], ["jump", [KEY_SPACE]], ["dash", [KEY_SHIFT]], ["crouch", [KEY_CTRL, KEY_C]], ["grab", [KEY_E]], ["restart", [KEY_T]], ["reload", [KEY_R]], ["attack", [-1]], ["aim", [-2]], ["weapon1", [KEY_1]], ["weapon2", [KEY_2]], ["swap", [-4, -5, KEY_Q]], ["build", [KEY_B]], ["use", [KEY_F]], ["recipe", [KEY_G]], ["remove", [KEY_X]], ["slot_next", [-5]], ["slot_prev", [-4]], ["slot1", [KEY_1]], ["slot2", [KEY_2]], ["slot3", [KEY_3]], ["slot4", [KEY_4]], ["slot5", [KEY_5]], ["slot6", [KEY_6]], ["slot7", [KEY_7]], ["slot8", [KEY_8]], ["slot9", [KEY_9]], ["help", [KEY_H]], ["pause", [KEY_ESCAPE]], ["night", [KEY_N]]]
func _bind(n, ks):
	if InputMap.has_action(n): return
	InputMap.add_action(n)
	for k in ks:
		if k < 0: var m := InputEventMouseButton.new(); m.button_index = -k; InputMap.action_add_event(n, m) # negative = mouse button
		else: var e := InputEventKey.new(); e.physical_keycode = k; InputMap.action_add_event(n, e)

func impact(h: Dictionary, n := 6, sp := 4.0): # chips and sound that match whatever was hit
	var k: String = h.collider.get_meta("made_of", "stone") if h.collider else "stone"
	match k:
		"wood": fx.chips(h.position, h.normal, mats.wood, n + 4, sp, Vector3(.42, 2.4, .5)); fx.chips(h.position, h.normal, mats.bone, int(n * .7), sp, Vector3(.3, 1.8, .35)); sfx.at("wood", h.position, .8)
		"metal": fx.chips(h.position, h.normal, fx.spark, n + 2, sp * 1.5, Vector3(.35, 1.2, .35)); sfx.at("clang", h.position, .5)
		"cloth": fx.chips(h.position, h.normal, mats.cloth, n, sp * .6, Vector3(1.2, .25, 1.2)); sfx.at("thud", h.position, .5, 1.2)
		"ground": fx.chips(h.position, h.normal, mats.grass_bit, n + 2, sp, Vector3(.5, 1.7, .22)); sfx.at("thud", h.position, .5)
		_: fx.chips(h.position, h.normal, mats.loose, n, sp); sfx.at("clang", h.position, .45, .8)
const YARD := Vector2(1, 36) # level ground for your first factory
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

func _course(M, stone, trim):
	var g := hgt(CX, 2)
	# 1. ledges: jump and hold forward to mantle
	var y := g; var i := 0
	for up in [1.8, 2.1, 2.3, 2.5]:
		y += up; block(Vector3(CX, y, -2.0 - 4.0 * i), Vector3(7, y - g + 6, 4), stone, trim); i += 1
	T = y # last ledge spans z -12..-16
	# 2. gaps: 6.5 m sprint jump, then 10 m dash jump
	block(Vector3(CX, T, -25.5), Vector3(7, 26, 6), stone, trim)
	block(Vector3(CX, T, -45.5), Vector3(7, 28, 14), stone, trim) # -38.5..-52.5
	# 3. wall jump alley, 4 m wide, climbing 9.5 m
	P = T + 9.5
	for s in [-1, 1]: block(Vector3(CX + s * 2.6, P + 2.0, -47.5), Vector3(1.2, 11.5, 10), stone)
	block(Vector3(CX, P, -57.0), Vector3(12, 40, 9), stone, trim) # -52.5..-61.5
	# rope: the easy way up the outside
	pipe([Vector3(CX + 6.5, hgt(CX + 6.5, -57) + .4, -57), Vector3(CX + 6.5, P + 1.6, -57)], M, true)
	add(box(1.6, .22, .22), M.iron, Vector3(CX + 6.0, P + 1.7, -57)); add(box(.22, 1.8, .22), M.iron, Vector3(CX + 5.3, P + .9, -57))
	# 4. the long pipe to the hill
	var top := hgt(HILL.x, HILL.y)
	var main := pipe([Vector3(CX + 3, P + 1.6, -59), Vector3(-2, P + 5, -64), Vector3(24, P + 8, -52), Vector3(42, top + 3.4, -30), Vector3(51, top + 2.2, -17)], M, false, 26)
	add(cyl(.5, 1.6), M.brass, Vector3(CX + 3, P + .8, -59))
	# rings, in running order
	course = [Vector3(CX, g + 1.8 + 1.4, -2), Vector3(CX, T + 1.4, -14), Vector3(CX, T + 1.6, -25.5), Vector3(CX, T + 1.6, -41), Vector3(CX, P + 1.6, -56)]
	for f in [.35, .75]: course.append(main.curve.sample_baked(main.len * f) + Vector3.UP * 1.3)
	for p in [Vector2(51, -6), Vector2(38, 4), Vector2(22, 14), Vector2(SPAWN.x + 4, SPAWN.y - 1)]: course.append(Vector3(p.x, hgt(p.x, p.y) + 1.3, p.y))
	zones = [
		{"p": Vector3(CX, g, 4), "r": 9.0, "t": "Ledges: jump, then keep holding W to climb. Hold Ctrl as you climb for a speed boost."},
		{"p": Vector3(CX, T, -15), "r": 5.0, "t": "Small gap: sprint and jump."},
		{"p": Vector3(CX, T, -26), "r": 5.0, "t": "Big gap: dash (Shift), then jump during the dash."},
		{"p": Vector3(CX, T, -45), "r": 8.0, "t": "Two walls: jump, then press Space against each wall to bounce up."},
		{"p": Vector3(CX, P, -58), "r": 7.0, "t": "Spark pipe: look along it and press E to ride. Space jumps off."},
		{"p": Vector3(CX + 6.5, g, -57), "r": 5.0, "t": "Rope: press E to grab, W and S to climb."},
		{"p": Vector3(HILL.x, top, HILL.y), "r": 11.0, "t": "Hold Ctrl to slide downhill. Jump out of a slide to keep your speed."},
		{"p": Vector3(0, 0, EDGE_N), "r": 14.0, "t": "The mist is too thick to enter in this test."}]

func _engine(M):
	var e := Node3D.new(); add_child(e); e.position = Vector3(12, hgt(12, -24) + .1, -24); e.rotation_degrees.y = -28; foot.append(Rect2(4.5, -31, 15.5, 14))
	var bs := BoxShape3D.new(); bs.size = Vector3(10, 2.7, 6.6); body(bs, e.transform * Transform3D(Basis(), Vector3(.2, -.7, .3)), "metal")
	var cs := CylinderShape3D.new(); cs.radius = 1.8; cs.height = 7.2; body(cs, e.transform * Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(-.3, 2.9, 0)), "metal")
	var P_ := {"brass": [], "copper": [], "iron": [], "steel": [], "red": [], "wood": [], "cream": [], "teal": [], "navy": []}
	var pt := func(k: String, m: Mesh, p := Vector3.ZERO, r := Vector3.ZERO, sc := Vector3.ONE): P_[k].append([m, Transform3D(Basis.from_euler(r * PI / 180.0).scaled_local(sc), p)])
	add(Kit.rbox(Vector3(10, 2.7, 6.6), .22), M.navy, Vector3(.2, -.7, .3), Vector3.ZERO, Vector3.ONE, e); add(Kit.rbox(Vector3(10.4, .34, 7.0), .15), M.cream, Vector3(.2, .55, .3), Vector3.ZERO, Vector3.ONE, e)
	var by := 2.9; var lay := Vector3(0, 0, 90)
	# boiler: overlapping plates, riveted straps
	for q in [[-2.1, 1.70], [-.2, 1.665], [1.7, 1.70]]: pt.call("cream" if q[0] < 1 else "teal", Kit.lathe([[q[1] - .05, -.99], [q[1], -.96], [q[1], .96], [q[1] - .05, .99]], 64), Vector3(q[0], by, 0), lay)
	for x in [-3.05, -1.15, .75, 2.62]:
		pt.call("brass", Kit.ring(1.775, .12, .15, .025), Vector3(x, by, 0), lay)
		for sd in [-.09, .09]: for rv in Kit.around(1.775, 40, sd): P_.brass.append([Kit.rivet(.038), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(x, by, 0)) * rv])
	pt.call("teal", Kit.lathe([[1.70, 0], [1.70, .10], [1.60, .34], [1.32, .60], [.90, .78], [.45, .87], [.0, .90]], 56), Vector3(2.7, by, 0), Vector3(0, 0, -90))
	# smokebox front with door, hinges and locking wheel
	pt.call("teal", Kit.lathe([[1.76, 0], [1.78, .55], [1.72, .62], [1.30, .64], [1.30, .70], [1.22, .74], [.75, .86], [0, .90]], 56), Vector3(-3.15, by, 0), Vector3(0, 0, 90))
	for rv in Kit.around(1.50, 24, .635, false): P_.brass.append([Kit.rivet(.05), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(-3.15, by, 0)) * rv])
	pt.call("brass", Kit.ring(.36, .05, .03), Vector3(-4.16, by, 0), lay); pt.call("brass", Kit.cyl(.07, .3), Vector3(-4.08, by, 0), lay); for k in 2: pt.call("brass", Kit.cyl(.022, .66), Vector3(-4.16, by, 0), Vector3(45 + 90 * k, 0, 0))
	for y in [-.55, .55]: pt.call("iron", Kit.rbox(Vector3(.08, .16, 1.0), .03), Vector3(-3.94, by + y, .85), Vector3(0, -12, 0))
	for x in [-2.5, -.2, 2.0]: pt.call("iron", Kit.rbox(Vector3(.42, 1.5, 2.9), .06), Vector3(x, 1.35, 0)); pt.call("iron", Kit.rbox(Vector3(.8, .18, 3.3), .04), Vector3(x, .74, 0)); for z in [-1.5, 1.5]: pt.call("steel", Kit.bolt(.08), Vector3(x + .25, .83, z))
	# firebox
	pt.call("navy", Kit.rbox(Vector3(1.9, 1.45, 1.0), .20), Vector3(-1.35, 1.42, 1.75)); pt.call("iron", Kit.rbox(Vector3(1.5, .14, .3), .03), Vector3(-1.35, 2.02, 2.33)); pt.call("iron", Kit.rbox(Vector3(1.7, .12, .55), .03), Vector3(-1.35, .80, 2.45))
	for c in [[-2.2, .8], [-.5, .8], [-2.2, 2.05], [-.5, 2.05]]: pt.call("brass", Kit.bolt(.06), Vector3(c[0], c[1], 2.25), Vector3(90, 0, 0))
	var fire := StandardMaterial3D.new(); fire.albedo_color = Color.BLACK; fire.emission_enabled = true; fire.emission = Color(1, .36, .07); fire.emission_energy_multiplier = 5.0; add(Kit.rbox(Vector3(1.25, .78, .1), .04), fire, Vector3(-1.35, 1.45, 2.23), Vector3.ZERO, Vector3.ONE, e)
	for k in 8: pt.call("iron", Kit.cyl(.035, .9, .01, 8), Vector3(-1.9 + k * .157, 1.45, 2.32))
	# chimneys and steam dome
	for c in [[-2.5, 7.0, .50], [-.75, 5.4, .40]]:
		var r: float = c[2]; var h: float = c[1]
		pt.call("cream", Kit.lathe([[r * 1.7, 1.25], [r * 1.65, 1.62], [r * 1.18, 1.80], [r, 2.1], [r * .84, h - .5], [r * .86, h - .35]], 40), Vector3(c[0], by, 0)); pt.call("teal", Kit.lathe([[r * .90, h - .42], [r * 1.02, h - .36], [r * .98, h - .2], [r * 1.18, h + .15], [r * 1.55, h + .42], [r * 1.60, h + .50], [r * 1.50, h + .54], [r * 1.05, h + .2], [r * .8, h - .4]], 40), Vector3(c[0], by, 0))
		for y in [2.05, h * .52, h * .75]: pt.call("brass", Kit.ring(lerpf(r, r * .84, (y - 2.1) / (h - 2.6)) + .05, .08, .07), Vector3(c[0], by + y, 0))
		for rv in Kit.around(r * 1.02, 14, 2.05 + .14): P_.brass.append([Kit.rivet(.03), Transform3D(Basis(), Vector3(c[0], by, 0)) * rv])
	pt.call("copper", Kit.lathe([[.86, 1.45], [.84, 1.62], [.66, 1.72], [.62, 1.82], [.62, 2.45], [.55, 2.72], [.36, 2.90], [.12, 2.97], [.0, 2.98]], 44), Vector3(1.6, by, 0)); pt.call("brass", Kit.ring(.68, .08, .06), Vector3(1.6, by + 1.86, 0)); pt.call("brass", Kit.lathe([[.10, 0], [.10, .18], [.17, .20], [.17, .28], [.08, .32], [.06, .55], [.12, .58], [.0, .64]], 20), Vector3(1.6, by + 2.95, 0))
	# cylinder, slide bars, pipework
	var cy := 2.75; var cz := 2.55
	pt.call("teal", Kit.cyl(.44, 1.5, .03, 40), Vector3(-2.35, cy, cz), lay); for x in [-3.12, -1.58]: pt.call("iron", Kit.cyl(.54, .14, .03, 40), Vector3(x, cy, cz), lay); for rv in Kit.around(.46, 10, .07, false): P_.steel.append([Kit.bolt(.045), Transform3D(Basis(Vector3.BACK, PI / 2 * (1 if x < -2 else -1)), Vector3(x, cy, cz)) * rv])
	pt.call("iron", Kit.rbox(Vector3(1.0, .5, .9), .06), Vector3(-2.35, cy + .1, 1.9)); for y in [-.2, .2]: pt.call("steel", Kit.rbox(Vector3(1.9, .07, .16), .02), Vector3(-.65, cy + y, cz))
	pt.call("copper", Kit.tube(Kit.curve([Vector3(1.05, 5.0, .1), Vector3(.45, 5.05, .9), Vector3(-1.2, 4.75, 2.0), Vector3(-2.35, 4.2, 2.55), Vector3(-2.35, 3.15, 2.55)], 40, .5), .11, 16)); pt.call("brass", Kit.cyl(.17, .14), Vector3(-2.35, 3.25, 2.55))
	pt.call("copper", Kit.tube(Kit.curve([Vector3(2.2, 4.9, 0), Vector3(3.6, 5.15, .2), Vector3(5.0, 5.2, .8), Vector3(5.6, 4.7, 1.2)], 36, .5), .16, 18)); pt.call("copper", Kit.tube(Kit.curve([Vector3(3.1, 1.6, .5), Vector3(4.0, 1.2, .9), Vector3(4.9, 1.2, 1.2)], 20, .5), .12, 14))
	# gauges and valve wheels
	var dial := StandardMaterial3D.new(); dial.albedo_color = Color(.85, .80, .66); dial.roughness = .3
	for g in [[Vector3(.55, 3.95, 1.55), .26, -28.0], [Vector3(1.35, 4.25, 1.28), .19, -28.0]]:
		pt.call("brass", Kit.ring(g[1] + .04, .07, .07), g[0], Vector3(62, 0, 0)); add(Kit.cyl(g[1], .08), dial, g[0], Vector3(62, 0, 0), Vector3.ONE, e); pt.call("red", Kit.rbox(Vector3(.022, .05, g[1] * .8), .008), g[0] + Vector3(.05, .03, .06), Vector3(62, 35, 0))
	for v in [Vector3(3.55, 1.95, 1.35), Vector3(4.3, 5.75, .45)]: pt.call("red", Kit.ring(.26, .05, .025), v, Vector3(70, 0, 0)); pt.call("red", Kit.cyl(.018, .48), v, Vector3(70, 0, 90)); pt.call("red", Kit.cyl(.018, .48), v, Vector3(-20, 0, 0)); pt.call("brass", Kit.cyl(.05, .5), v - Vector3(0, .1, .2), Vector3(70, 0, 0))
	# spark tank
	var tk := Vector3(5.6, 0, 1.2); add(Kit.lathe([[.80, .85], [.80, 3.95]], 40), sh("spark", {"along": 140.0, "power": 1.3}), tk, Vector3.ZERO, Vector3.ONE, e)
	pt.call("brass", Kit.lathe([[1.15, .5], [1.15, .72], [1.05, .80], [.92, .86], [.90, 1.05], [.80, 1.06]], 40), tk); pt.call("cream", Kit.lathe([[.80, 3.72], [.92, 3.74], [.92, 3.95], [.86, 4.15], [.66, 4.42], [.36, 4.58], [.34, 4.75]], 40), tk)
	for y in [1.75, 2.75]: pt.call("brass", Kit.ring(.93, .09, .07), tk + Vector3(0, y, 0))
	for k in 6: var a := TAU * k / 6; pt.call("brass", Kit.cyl(.045, 3.0, .01, 10), tk + Vector3(cos(a) * .90, 2.35, sin(a) * .90))
	for rv in Kit.around(1.05, 12, .78, false): P_.steel.append([Kit.bolt(.055), Transform3D(Basis(), tk) * rv])
	cs = CylinderShape3D.new(); cs.radius = .95; cs.height = 5.4; body(cs, e.transform * Transform3D(Basis(), Vector3(5.6, 1.4, 1.2)), "metal")
	# railing, crates, barrels
	for x in 6: pt.call("iron", Kit.cyl(.03, 1.05, .01, 8), Vector3(-4.6 + x * 1.86, 1.2, -2.85)); 
	for y in [1.25, 1.7]: pt.call("iron", Kit.cyl(.028, 9.4, .01, 8), Vector3(.05, y, -2.85), lay)
	for c in [[Vector3(-5.9, .35, 2.2), .9, 12.0], [Vector3(-6.0, 1.15, 2.1), .7, -22.0], [Vector3(-5.6, .3, .7), .8, 31.0]]: _crate(e, M, c[0], c[1], c[2])
	for c in [Vector3(6.4, .55, 3.6), Vector3(7.4, .55, 3.0)]: pt.call("wood", Kit.lathe([[0, -.55], [.33, -.55], [.42, -.2], [.43, .1], [.35, .55], [0, .55]], 24), c); for y in [-.36, .36]: pt.call("iron", Kit.ring(.41, .04, .05), c + Vector3(0, y, 0))
	for k in P_: if P_[k].size() > 0: add(Kit.merge(P_[k]), M[k], Vector3.ZERO, Vector3.ZERO, Vector3.ONE, e)
	# moving parts
	var w := Node3D.new(); w.set_script(preload("res://spin.gd")); e.add_child(w); w.position = Vector3(2.0, cy, cz + .28)
	var ro := Node3D.new(); w.add_child(ro); w.rotor = ro; var R := Basis(Vector3.RIGHT, PI / 2); var rp := [[Kit.lathe([[1.62, -.16], [1.66, -.20], [1.98, -.20], [2.02, -.16], [2.02, -.09], [1.96, -.05], [1.96, .05], [2.02, .09], [2.02, .16], [1.98, .20], [1.66, .20], [1.62, .16], [1.62, -.16]], 72), Transform3D(R, Vector3.ZERO)], [Kit.lathe([[0, -.3], [.30, -.3], [.36, -.24], [.36, .24], [.30, .3], [0, .3]], 32), Transform3D(R, Vector3.ZERO)]]
	for k in 6:
		var a := TAU * k / 6; var pts := []; var rr := []
		for i in 9: var u := i / 8.0; var q := lerpf(.3, 1.68, u); var b := a + .34 * sin(u * PI * .5); pts.append(Vector3(cos(b) * q, sin(b) * q, 0)); rr.append(.115 - .05 * sin(u * PI))
		rp.append([Kit.tube(pts, rr, 12), Transform3D()])
	for x in Kit.around(1.82, 18, .2, false): rp.append([Kit.rivet(.05), Transform3D(R, Vector3.ZERO) * x])
	add(Kit.merge(rp), M.red, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, ro); add(Kit.merge([[Kit.cyl(.09, .42), Transform3D(R, Vector3(.62, 0, .32))], [Kit.cyl(.17, .72), Transform3D(R, Vector3.ZERO)], [Kit.rbox(Vector3(.85, .26, .12), .05), Transform3D(Basis(), Vector3(.31, 0, .30))]]), M.steel, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, ro)
	w.rod = add(Kit.merge([[Kit.rbox(Vector3(1, .15, .09), .03), Transform3D()], [Kit.cyl(.17, .13), Transform3D(R, Vector3(-.5, 0, 0))], [Kit.cyl(.17, .13), Transform3D(R, Vector3(.5, 0, 0))]]), M.steel, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, w)
	w.head = add(Kit.merge([[Kit.rbox(Vector3(.34, .34, .3), .05), Transform3D()], [Kit.cyl(.07, 1.5), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(-.75, 0, -.2))]]), M.steel, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, w)
	for l in [[Vector3(-1.35, 1.5, 3.0), Color(1, .42, .12), 5.0, 6.5], [Vector3(5.6, 2.3, 2.6), Color(.2, .95, .85), 2.2, 6.0]]: var o := OmniLight3D.new(); o.position = l[0]; o.light_color = l[1]; o.light_energy = l[2]; o.omni_range = l[3]; o.light_volumetric_fog_energy = .4; e.add_child(o)
	var s0: Vector3 = e.transform * Vector3(5.6, 4.8, 1.2)
	pipe([s0, s0 + Vector3(0, 3.0, -4), Vector3(10, hgt(10, -48) + 9, -48), Vector3(3, hgt(3, -64) + 9, -64), Vector3(-2, hgt(-2, -80) + 9, -80)], M, false, 30)
	var px := []; var pc := []
	for c in [Vector3(-2.5, 10.4, 0), Vector3(-.75, 8.8, 0)]: for i in 14: px.append(Transform3D(Basis(), e.transform * c)); pc.append(Color(i / 14.0, rng.randf(), 0))
	var ps := SphereMesh.new(); ps.radius = .5; ps.height = 1.0; ps.radial_segments = 20; ps.rings = 10
	var pf = multi(ps, sh("puff"), px, pc, false); pf.custom_aabb = AABB(e.position + Vector3(-10, 5, -15), Vector3(40, 30, 30))

func _crate(e, M, p: Vector3, s: float, yaw: float):
	var a := []; var ir := []
	for ax in 3:
		for sd in [-1, 1]:
			for k in 4: var q := Vector3.ONE * s * .24; q[ax] = .05; q[(ax + 2) % 3] = s; var o := Vector3.ZERO; o[ax] = sd * s * .5; o[(ax + 1) % 3] = (k - 1.5) * s * .25; a.append([Kit.rbox(q, .015), Transform3D(Basis(), o)])
	for x in [-1, 1]: for y in [-1, 1]: for z in [-1, 1]: ir.append([Kit.rbox(Vector3.ONE * s * .20, .02), Transform3D(Basis(), Vector3(x, y, z) * s * .455)])
	add(Kit.merge(a), M.wood, p, Vector3(0, yaw, 0), Vector3.ONE, e); add(Kit.merge(ir), M.iron, p, Vector3(0, yaw, 0), Vector3.ONE, e)

func _leafball(st: SurfaceTool, c: Vector3, R: float, r: RandomNumberGenerator, y0: float, y1: float):
	## a puffy ball of big overlapping leaves, laid like scales so the outline stays round and soft
	var n := int(125 * R * R / 2.2)
	for i in n:
		var y := 1.0 - 2.0 * (i + .5) / n; var a := i * 2.39996; var q := sqrt(1 - y * y); var d := Vector3(cos(a) * q, y, sin(a) * q)
		d = (d + Vector3(r.randfn(), r.randfn(), r.randfn()) * .10).normalized(); var p := c + d * R * Vector3(1, .84, 1)
		var dn := (Vector3.DOWN - d * Vector3.DOWN.dot(d) + d * .42 + Vector3(r.randfn(), 0, r.randfn()) * (.16 + 1.1 * smoothstep(.45, .95, absf(d.y))) - d * .34 * smoothstep(.45, .95, absf(d.y))).normalized(); var sd := dn.cross(d).normalized(); var L := r.randf_range(.50, .78) * sqrt(R / 1.6); var W := L * .34
		var h := clampf((p.y - y0) / (y1 - y0) * .8 + d.y * .28 + .06, 0, 1); var col := Color(h, r.randf(), 1)
		var v := [p - dn * L * .35, p + dn * L * .10 - sd * W + d * .03, p + dn * L * .10 + sd * W + d * .03, p + dn * L * .45 - sd * W * .72, p + dn * L * .45 + sd * W * .72, p + dn * L + d * .02]
		for k in [0, 1, 2, 1, 3, 2, 2, 3, 4, 3, 5, 4]: st.set_normal(d); st.set_color(Color(clampf(h + (.10 if k == 5 else 0.0), 0, 1), col.g, 1)); st.add_vertex(v[k])

func _tree(sd: int) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = sd; var wd := []; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var core := []
	var lean := Vector3(r.randf_range(-.5, .5), 0, r.randf_range(-.5, .5)); var top := Vector3(0, 4.3, 0) + lean
	wd.append([Kit.tube(Kit.curve([Vector3(0, -.6, 0), Vector3(0, .5, 0) - lean * .15, Vector3(0, 2.4, 0) + lean * .2, top + Vector3.UP], 14, .6), [.62, .52, .44, .39, .36, .33, .31, .30, .29, .28, .27, .25, .23, .20, .16], 14), Transform3D()])
	for k in 5: var a := TAU * k / 5 + r.randf() * .5; var o := Vector3(cos(a), 0, sin(a)); wd.append([Kit.tube(Kit.curve([o * .1 + Vector3.UP * .75, o * .5 + Vector3.UP * .22, o * 1.05 - Vector3.UP * .3], 6, .5), [.26, .25, .22, .19, .15, .11, .06], 8), Transform3D()])
	var balls := [[top + Vector3(0, 1.75, 0), 1.75]]
	for k in 4: var a := TAU * k / 4 + r.randf(); var p := top + Vector3(cos(a) * r.randf_range(1.5, 1.95), r.randf_range(-.1, .9), sin(a) * r.randf_range(1.5, 1.95)); balls.append([p, r.randf_range(1.15, 1.5)]); wd.append([Kit.tube(Kit.curve([top - Vector3.UP * .9, (top + p) * .5 - Vector3.UP * .35, p], 6, .5), [.22, .19, .17, .15, .13, .11, .09], 8), Transform3D()])
	for b in balls: _leafball(st, b[0], b[1], r, 3.0, 8.2); var s := SphereMesh.new(); s.radial_segments = 18; s.rings = 9; core.append([s, Transform3D(Basis().scaled(Vector3(1.42, 1.04, 1.42) * b[1]), b[0])])
	return [Kit.merge(wd), st.commit(), Kit.merge(core)]

func _cypress(sd: int) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = sd; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var H := 8.6; var prof := []
	for i in 13: var u := i / 12.0; prof.append([1.02 * pow(sin(PI * pow(u, .58)), .85) * .80 + .001, 1.5 + H * u * .97])
	for i in 620:
		var u := (i + .5) / 620.0; var a := i * 2.39996 + r.randf() * .3; var R := 1.02 * pow(sin(PI * pow(u, .58)), .85); var d := Vector3(cos(a), 0, sin(a)); var p := d * R * .86 + Vector3.UP * (1.45 + H * u)
		var dn := (Vector3.UP + d * r.randf_range(.12, .42)).normalized(); var sw := dn.cross(d).normalized(); var L := r.randf_range(.65, 1.0) * lerpf(1.0, .7, u); var W := L * .23; var n := (d + Vector3.UP * .25).normalized()
		var v := [p - dn * L * .3, p + dn * L * .1 - sw * W, p + dn * L * .1 + sw * W, p + dn * L * .5 - sw * W * .75, p + dn * L * .5 + sw * W * .75, p + dn * L]; var g := r.randf(); var h := clampf(u * .85 + r.randf_range(-.08, .14), 0, 1)
		for k in [0, 2, 1, 1, 2, 3, 2, 4, 3, 3, 4, 5]: st.set_normal(n); st.set_color(Color(clampf(h + (.14 if k == 5 else 0.0), 0, 1), g, .6)); st.add_vertex(v[k])
	var wd := [[Kit.tube([Vector3(0, -.6, 0), Vector3(0, .1, 0), Vector3(0, .9, 0), Vector3(0, 2.4, 0)], [.42, .26, .19, .16], 12), Transform3D()]]
	for k in 4: var a := TAU * k / 4 + r.randf() * .5; var o := Vector3(cos(a), 0, sin(a)); wd.append([Kit.tube([o * .08 + Vector3.UP * .5, o * .32 + Vector3.UP * .12, o * .75 - Vector3.UP * .3], [.17, .14, .05], 8), Transform3D()])
	return [Kit.merge(wd), st.commit(), Kit.lathe(prof, 18)]

func _trees(M):
	var spots := [[-8, 6, 1.0], [10, 2, 1.1], [-38, -8, 1.25], [-32, -28, 1.0], [4, -44, .95], [26, -34, 1.1], [-44, 18, 1.2], [20, 34, 1.2], [-9, 44, 1.1], [52, 34, 1.0], [-24, -68, 1.1], [30, -66, 1.1], [-66, -34, 1.35], [72, 24, 1.2], [84, -30, 1.3], [-70, 10, 1.3], [-64, -66, 1.2], [62, -62, 1.2], [0, 62, 1.3], [-56, 56, 1.2], [50, 70, 1.3], [-78, -40, 1.2], [70, -8, 1.0], [-34, 74, 1.3], [-6, -70, 1.0], [80, 60, 1.3], [-80, 44, 1.2], [-41, 14, .8], [23, 38, .8], [-69, -28, .9]]
	var kinds := [sh("leaf"), sh("leaf", {"top": Color(.36, .90, .70), "mid": Color(.10, .56, .60), "low": Color(.10, .22, .56)}), sh("leaf", {"top": Color(1.0, .68, .74), "mid": Color(.90, .32, .56), "low": Color(.36, .12, .48)})]; var cm := [Color(.55, .10, .30), Color(.08, .32, .48), Color(.45, .14, .42)]; var sets := [[], [], []]
	for i in spots.size():
		var t = spots[i]; var s: float = t[2]; var p := Vector3(t[0], hgt(t[0], t[1]), t[1]); sets[i % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), p))
		var cs := CylinderShape3D.new(); cs.radius = .36 * s; cs.height = 7 * s; body(cs, Transform3D(Basis(), p + Vector3.UP * 2.4 * s), "wood"); get_child(-1).set_meta("tree", true); foot.append(Rect2(t[0] - .6 * s, t[1] - .6 * s, 1.2 * s, 1.2 * s))
	for k in 3: var m := _cypress(9) if k == 1 else _tree(41 + k * 5); multi(m[0], M.wood, sets[k]); multi(m[1], kinds[k], sets[k]); multi(m[2], sh("paint", {"lit": cm[k], "shade": cm[k] * .85, "gloss": .1, "rim_k": 0.0}), sets[k])

func _rock(sd: int, planes := 13, soft := 64.0, flat := .72, N := 14) -> ArrayMesh:
	## a chunky faceted boulder: a handful of flat cuts blended with soft bevels
	var r := RandomNumberGenerator.new(); r.seed = sd; var pl := []
	for i in planes: var y := 1.0 - 2.0 * (i + .5) / planes; var a := i * 2.4 + r.randf() * .9; var q := sqrt(1 - y * y); pl.append([Vector3(cos(a) * q, y, sin(a) * q).rotated(Vector3.RIGHT, r.randf() * .5).normalized(), r.randf_range(.70, 1.0)])
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var base := 0
	for ax in 3:
		for sg in [-1.0, 1.0]:
			for i in N + 1:
				for j in N + 1:
					var c := Vector3(); c[ax] = sg; c[(ax + 1) % 3] = tan((float(i) / N * 2 - 1) * PI / 4); c[(ax + 2) % 3] = tan((float(j) / N * 2 - 1) * PI / 4); var d := c.normalized()
					var s := 0.0; var g := Vector3.ZERO; var k1 := 0.0; var k2 := 0.0
					for p in pl:
						var k: float = d.dot(p[0]) / p[1]
						if k > .05: s += exp(k * soft); g = g * exp(minf(0, (k1 - k) * soft)) + p[0] / p[1] * exp((k - maxf(k, k1)) * soft) # kept near 1 so it cannot overflow
						if k > k1: k2 = k1; k1 = k
						elif k > k2: k2 = k
					var R := soft / log(s); st.set_color(Color(smoothstep(.0, 3.2 / N, k1 - k2), 1, 1)); st.set_normal((g * Vector3(1, 1 / flat, 1)).normalized()); st.add_vertex(d * R * Vector3(1, flat, 1))
			for i in N:
				for j in N: var q := base + i * (N + 1) + j; for k in ([q, q + 1, q + N + 1, q + 1, q + N + 2, q + N + 1] if sg > 0 else [q, q + N + 1, q + 1, q + 1, q + N + 1, q + N + 2]): st.add_index(k)
			base += (N + 1) * (N + 1)
	return st.commit()

## A cluster of rock columns of different heights, each with ledges and a grass cap that hangs over the edge.
func _mesa(sd: int, cols := 6) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = sd; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in cols:
		var ca := TAU * c / maxf(1, cols - 1) + r.randf_range(-.35, .35); var cd := 0.0 if c == 0 else r.randf_range(.42, .66); var o := Vector3(cos(ca) * cd, 0, sin(ca) * cd); var top := .92 if c == 0 else r.randf_range(.05, .80); var rad := .56 if c == 0 else r.randf_range(.30, .46); var ns := r.randi_range(5, 7)
		var an := []; var rr := [] # corners are doubled to leave a thin worn edge between faces
		for k in ns: var a := TAU * k / ns + r.randf_range(-.24, .24); var q := r.randf_range(.86, 1.12); var g := .10; an.append_array([a - g, a + g]); rr.append_array([q, q])
		var H := top + 1.0; var L := [[-1.0, 1.16, 0.0]]; var lv := r.randi_range(2, 3)
		for k in lv: var y := -1.0 + H * (k + 1.0) / (lv + 1.0) + r.randf_range(-.06, .06); var f := 1.12 - .12 * (k + 1); L.append([y - .012, f + .02, 0.0]); L.append([y + .012, f - .045, 0.0]) # small ledges
		var ft: float = L[-1][1] - .03; var cap := .055 + rad * .10; L.append([top - cap * 1.9, ft, .30]); L.append([top - cap * 1.25, ft + .015, .50]); L.append([top - cap, ft + .075, .95]); L.append([top - cap * .3, ft + .055, 1.0]); L.append([top, ft - .10, 1.0]); L.append([top + cap * .35, .0, 1.0])
		var tone := []; for k in an.size(): tone.append(r.randf())
		var rows := []
		for l in L:
			var row := []
			for k in an.size():
				var jag: float = 1.0 + (r.randf_range(-.02, .02) if l[2] == 0 else 0.0); var dy: float = r.randf_range(-.6, .5) * cap if l[2] == .5 or l[2] == .3 else 0.0
				row.append(o + Vector3(cos(an[k]) * rad * rr[k] * l[1] * jag, l[0] + dy, sin(an[k]) * rad * rr[k] * l[1] * jag))
			rows.append(row)
		for i in L.size() - 1:
			for k in an.size():
				var j := (k + 1) % an.size(); var edge := 0.0 if k % 2 == 0 else 1.0; var A: Vector3 = rows[i][k]; var B: Vector3 = rows[i][j]; var C: Vector3 = rows[i + 1][j]; var D: Vector3 = rows[i + 1][k]; var ga: float = L[i][2]; var gb: float = L[i + 1][2]
				for t in [[A, B, C, ga, ga, gb], [A, C, D, ga, gb, gb]]:
					var nr: Vector3 = (t[2] - t[0]).cross(t[1] - t[0]); if nr.length() < 1e-7: continue
					nr = nr.normalized()
					if gb > .9: nr = (nr + Vector3.UP * .6).normalized()
					for q in 3: st.set_normal(nr); st.set_color(Color(edge, t[q + 3], tone[k])); st.add_vertex(t[q])
	return st.commit()

func _rocks(M):
	var kinds := []; for k in 4: kinds.append(_rock(k * 3 + 5, 10 + k)); 
	var xs := [[], [], [], []]
	for g in 26: # small families of stones, one big and a few little ones leaning on it
		var x := rng.randf_range(-84, 84); var z := rng.randf_range(-82, 84)
		if Rect2(6, -92, 38, 36).has_point(Vector2(x, z)) or Vector2(x, z).distance_to(Town.AT) < 21.0 or CAMPS.any(func(c): return Vector2(x, z).distance_to(c[0]) < 13.0): continue
		if Rect2(-29, -68, 20, 78).has_point(Vector2(x, z)) or Rect2(-14, -4, 62, 34).has_point(Vector2(x, z)) or Rect2(3, -34, 20, 20).has_point(Vector2(x, z)) or Vector2(x, z).distance_to(HILL) < 30: continue
		for i in rng.randi_range(2, 5):
			var s := rng.randf_range(1.0, 2.3) if i == 0 else rng.randf_range(.25, .8); var a := rng.randf() * TAU; var px := x + (cos(a) * 2.0 if i > 0 else 0.0); var pz := z + (sin(a) * 2.0 if i > 0 else 0.0); var k := rng.randi() % 4
			var xf := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-.25, .25), rng.randf() * TAU, rng.randf_range(-.25, .25))).scaled(Vector3(s * 1.15, s, s)), Vector3(px, hgt(px, pz) + s * .22, pz)); xs[k].append(xf); body(kinds[k].create_convex_shape(), xf); foot.append(Rect2(px - s * .7, pz - s * .7, s * 1.4, s * 1.4))
	for k in 4: multi(kinds[k], M.rock, xs[k])
	for q in [[-52, 34, 6, 13], [-60, 26, 4.5, 8], [-46, 40, 3.5, 5], [-74, -14, 8, 17], [-66, -8, 5, 8], [47, -78, 5, 12], [74, 44, 8, 15], [66, 50, 5, 8], [-12, 78, 8, 13], [-3, 82, 5, 7], [-58, -58, 5, 12], [90, 2, 7, 14]]:
		var m := _mesa(int(q[0]) + 200); var xf := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-.06, .06), rng.randf() * TAU, rng.randf_range(-.06, .06))).scaled(Vector3(q[2], q[3], q[2] * .9)), Vector3(q[0], hgt(q[0], q[1]) + q[3] * .35, q[1])); add(m, M.cliff).transform = xf; body(m.create_trimesh_shape(), xf); foot.append(Rect2(q[0] - q[2] * .8, q[1] - q[2] * .8, q[2] * 1.6, q[2] * 1.6))
	# giant cliffs round the edge of the map, two staggered rows
	var big := [[], [], [], []]
	for row in 2:
		var n := 30 + row * 6
		for i in n:
			var a := TAU * (i + rng.randf_range(-.25, .25) + row * .5) / n; var D := 128.0 + row * 34.0; var x := cos(a) * D; var z := sin(a) * D
			if z < -92: continue
			var s := rng.randf_range(15, 23) * (1.0 + row * .45); big[rng.randi() % 4].append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-.12, .12), rng.randf() * TAU, rng.randf_range(-.12, .12))).scaled(Vector3(s, s * rng.randf_range(1.3, 2.7), s)), Vector3(x, 8, z)))
	for k in 4: multi(_mesa(k * 3 + 20, 9), M.cliff, big[k], [], false) # too far away for their shadows to show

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
	var fl := []
	for cx in range(-6, 6):
		for cz in range(-5, 6):
			var xs := []; var cs := []; var o := Vector3((cx + .5) * C, 0, (cz + .5) * C); o.y = hgt(o.x, o.z)
			for i in 2100:
				var x := (cx + rng.randf()) * C; var z := (cz + rng.randf()) * C
				var px := im.get_pixel(clampi(int((x / 280.0 + .5) * W), 0, W - 1), clampi(int((z / 280.0 + .5) * W), 0, W - 1))
				if px.a > .45: continue
				var skip := false
				for r in foot: if r.has_point(Vector2(x, z)): skip = true; break
				if skip: continue
				var y := hgt(x, z); if absf(hgt(x + .5, z) - y) > .70 or absf(hgt(x, z + .5) - y) > .70: continue
				xs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(.8, 1.25) * lerpf(1.15, .70, px.a * 2.0)), Vector3(x, y, z) - o)); cs.append(px)
			# flowers come in little crowds
			if rng.randf() < .42:
				var fx := (cx + rng.randf()) * C; var fz := (cz + rng.randf()) * C
				for i in rng.randi_range(9, 20):
					var x := fx + rng.randfn() * 1.3; var z := fz + rng.randfn() * 1.0; var ok := true
					for r in foot: if r.has_point(Vector2(x, z)): ok = false
					if ok: fl.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-.16, .16), rng.randf() * TAU, rng.randf_range(-.16, .16))).scaled(Vector3.ONE * rng.randf_range(.75, 1.25)), Vector3(x, hgt(x, z), z)))
			if xs.is_empty(): continue
			for v in [[near, 0.0, 28.0], [farm, 28.0, 82.0]]: var half: bool = v[0] == farm; var tufts := xs.slice(0, xs.size() / 2).map(func(q): return q.scaled_local(Vector3.ONE * 1.3)) if half else xs; var n = multi(v[0], mat, tufts, cs, false); n.set_meta("tufts", tufts); n.position = o; n.visibility_range_begin = v[1]; n.visibility_range_end = v[2]; n.extra_cull_margin = 1.0; grass.append(n)
	# a glossy lantern-shaped bloom with folded petals and a bright heart
	_spread(Kit.tube([Vector3(0, -.05, 0), Vector3(.02, .22, 0), Vector3(.01, .45, .01), Vector3(0, .60, 0)], [.016, .013, .011, .012], 6), sh("paint", {"lit": Color(.62, .86, .60), "shade": Color(.22, .42, .38), "gloss": .3, "local": true, "strokes": .1}), fl)
	var petals := []; for k in 5: var a := TAU * k / 5; var m := SphereMesh.new(); m.radius = .062; m.height = .10; m.radial_segments = 9; m.rings = 4; petals.append([m, Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -.55), Vector3(cos(a) * .052, .635, sin(a) * .052))])
	_spread(Kit.merge(petals), sh("paint", {"lit": Color(1.0, .42, .40), "shade": Color(.72, .12, .24), "gloss": .85, "local": true, "strokes": .1, "rim_k": .5}), fl)
	var hm := StandardMaterial3D.new(); hm.albedo_color = Color(1, .85, .6); hm.emission_enabled = true; hm.emission = Color(1, .72, .42); hm.emission_energy_multiplier = 1.1; var hs := SphereMesh.new(); hs.radius = .035; hs.height = .06; hs.radial_segments = 10; hs.rings = 5
	var hx := []; for x in fl: hx.append(x * Transform3D(Basis(), Vector3(0, .672, 0)))
	_spread(hs, hm, hx)
func _spread(mesh, mat, xs: Array): # small plants in 40 m squares, so only the near ones are drawn
	var by := {}
	for x in xs: var k := Vector2i((x.origin / 40.0).floor().x, (x.origin / 40.0).floor().z); by.get_or_add(k, []).append(x)
	for k in by: var o := Vector3(k.x * 40 + 20, 0, k.y * 40 + 20); o.y = hgt(o.x, o.z); var n = multi(mesh, mat, by[k].map(func(q): return q.translated(-o)), [], false); n.position = o; n.visibility_range_end = 75

func _mist_and_light():
	var tr := Node3D.new(); add_child(tr); tr.position = Vector3(24, hgt(24, -88) - .3, -88); tr.scale = Vector3.ONE * 1.7; tr.rotation_degrees.y = -14
	add(load("res://troll.obj"), sh("paint", {"lit": Color(.42, .86, .72), "shade": Color(.12, .20, .48), "gloss": .55, "strokes": .22, "scale": .11, "local": true, "rim_k": .8, "mist_k": .30}), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, tr)
	add(load("res://troll_horn.obj"), sh("paint", {"lit": Color(1, .90, .70), "shade": Color(.60, .36, .38), "gloss": .6, "local": true, "mist_k": .3}), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, tr)
	var ey := StandardMaterial3D.new(); ey.albedo_color = Color.BLACK; ey.emission_enabled = true; ey.emission = Color(1, .72, .20); ey.emission_energy_multiplier = 4.0
	for x in [-.36, .36]: add(sph(.13), ey, Vector3(x, 8.61, 2.12), Vector3.ZERO, Vector3(1, .8, .7), tr)
	var tl := SpotLight3D.new(); tl.position = Vector3(3, 7.5, 13); tl.light_color = Color(.85, .95, 1.0); tl.light_energy = 9.0; tl.spot_range = 26; tl.spot_angle = 42; tl.light_volumetric_fog_energy = 0.0; tr.add_child(tl); tl.look_at_from_position(tr.to_global(Vector3(3, 7.5, 13)), tr.to_global(Vector3(0, 5.8, 0)))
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
