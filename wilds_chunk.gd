class_name WildsChunk extends RefCounted
## One 64 m square of the endless land. The make_ functions do the slow work on other threads and return finished nodes; wilds_world.gd hangs them in the world.
##   make_far     a rough shape of the land, seen from far away
##   make_fine    the real ground, with trees, rocks and landmarks
##   make_near    what you bump into, and the small plants
##   make_grass   16 m of grass around you
const N := Wilds.N
const SIZE := Wilds.SIZE
const STEP := Wilds.STEP
const ROUGH := 8               # squares along one side, from far away
const BLADES := 1350           # tufts tried in each 16 m of grass
const TREES := ["CommonTree", "Pine", "DeadTree", "TwistedTree"]
## Every look each thing can have. Made once at the start, so the threads only ever read them
const LOOKS := {"CommonTree": ["", "autumn", "red"], "Pine": ["pine"], "DeadTree": [""], "TwistedTree": ["red", "lilac"], "Rock_Medium": ["", "big", "sand", "sandbig"], "Spire": ["spire"], "Bush_Common": ["", "red", "sage"], "Pebble": ["", "sand"], "RockPath": ["", "sand"]}
class Shared extends RefCounted: # what the chunks share
	var land: Wilds
	var info := {}
	var dressed := {}              # "name|look" -> mesh with its materials on
	var solid := {}                # name -> rock shape
	var ground: Material
	var grass: Material
	var tuft: Mesh
	var tuft_far: Mesh
	var paint: Image               # the meadow's colours
	static func make(nature: Nature, l: Wilds) -> Shared:
		var k := Shared.new(); k.land = l; k.info = nature.info
		for n: String in nature.lib:
			if not k.info.has(n): continue
			var looks: Array = [""]; for a in LOOKS: if n.begins_with(a): looks = LOOKS[a]
			for look: String in looks:
				var m: ArrayMesh = nature.lib[n].duplicate(); var lf = k.info[n].get("leaf"); var full: String = look + "@%.2f-%.2f" % [lf[0], lf[1]] if lf else look
				for i in m.get_surface_count(): var s: String = m.surface_get_material(i).resource_name; m.surface_set_material(i, nature.mat(s, full if s not in Nature.BARK else ""))
				k.dressed[n + "|" + look] = m
			if n.begins_with("Rock_Medium") or n.begins_with("Spire"): k.solid[n] = nature.lib[n].create_trimesh_shape(); k.solid[n + "~"] = nature.lib[n].create_convex_shape()
		return k

var kit: Shared
var land: Wilds
var at: Vector2i
var org: Vector2               # the corner with the lowest x and z
var far: Node3D
var fine: Node3D
var near: Node3D
var grass := {}                # which of the 16 squares of grass are there
var busy := false
var feet: Array[Vector3] = []  # x, z and radius of what stands on the ground, where no grass grows
var trees := []                # [place, name]
var count := {}
var _h: PackedFloat32Array     # heights, with one extra row all round
var _n: PackedVector3Array
var _c: PackedColorArray       # colour of the soil
var _z: PackedVector2Array     # x: desert, y: trail
var _put := {}
var _solid := []               # [what it is made of, shape, transform]
var _marks := []

func _init(k: Shared, a: Vector2i): kit = k; land = k.land; at = a; org = Vector2(a) * SIZE

# ---- the ground

func make_far() -> Node3D:
	var h := PackedFloat32Array(); var c := PackedColorArray(); var z := PackedVector2Array(); var n := PackedVector3Array(); var s := SIZE / ROUGH; var w := ROUGH + 3; h.resize(w * w)
	for j in w: for i in w:
		var p := org + Vector2(i - 1, j - 1) * s; var q := land.probe(p.x, p.y); h[j * w + i] = q.x
		if i > 0 and j > 0 and i < w - 1 and j < w - 1: c.append(land.tint(q)); z.append(Vector2(q.y, 0))
	for j in range(1, w - 1): for i in range(1, w - 1): n.append(Vector3(h[j * w + i - 1] - h[j * w + i + 1], 2 * s, h[j * w - w + i] - h[j * w + w + i]).normalized())
	far = _sheet(ROUGH, h, n, c, z, [], false); return far
func make_fine() -> Node3D:
	var w := N + 3; _h.resize(w * w); _n.resize((N + 1) * (N + 1)); _c.resize(_n.size()); _z.resize(_n.size())
	for j in w: for i in w:
		var p := org + Vector2(i - 1, j - 1) * STEP; var q := land.probe(p.x, p.y); _h[j * w + i] = q.x
		if i > 0 and j > 0 and i < w - 1 and j < w - 1: var k := (j - 1) * (N + 1) + i - 1; _c[k] = land.tint(q); _z[k] = Vector2(q.y, land.trail(p.x, p.y))
	for j in N + 1: for i in N + 1:
		var a := (j + 1) * w + i + 1; var v := Vector3(_h[a - 1] - _h[a + 1], 2 * STEP, _h[a - w] - _h[a + w]).normalized(); _n[j * (N + 1) + i] = v
	var node := Node3D.new(); node.position = Vector3(org.x, 0, org.y); var faces := PackedVector3Array(); var sheet := _sheet(N, _h, _n, _c, _z, [faces], true); sheet.position = Vector3.ZERO; node.add_child(sheet)
	_marks = land.marks(Rect2(org, Vector2.ONE * SIZE)); _landmarks(); _wood(); _stones(); _plant(node, SIZE); fine = node; return node
## A square sheet of ground. Its rim hangs down a little, so no gaps show where a rough square meets a fine one
func _sheet(n: int, h: PackedFloat32Array, nr: PackedVector3Array, c: PackedColorArray, z: PackedVector2Array, _faces: Array, shade: bool) -> MeshInstance3D:
	var v := PackedVector3Array(); var s := SIZE / n; var w := n + 3; var ix := PackedInt32Array(); nr = nr.duplicate(); c = c.duplicate(); z = z.duplicate()
	for j in n + 1: for i in n + 1: v.append(Vector3(i * s, h[(j + 1) * w + i + 1], j * s))
	for j in n: for i in n: var a := j * (n + 1) + i; ix.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	for side in 4:
		var first := v.size()
		for i in n + 1: var a: int = [i, (n + 1) * n + i, i * (n + 1), i * (n + 1) + n][side]; v.append(v[a] + Vector3.DOWN * (1.5 if n == N else 7.0)); nr.append(nr[a]); c.append(c[a]); z.append(z[a])
		for i in n:
			var a: int = [i, (n + 1) * n + i, i * (n + 1), i * (n + 1) + n][side]; var b: int = a + (1 if side < 2 else n + 1); var e := first + i
			ix.append_array([a, e, b, b, e, e + 1] if side in [0, 3] else [a, b, e, b, e + 1, e])
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = nr; ar[Mesh.ARRAY_COLOR] = c; ar[Mesh.ARRAY_TEX_UV] = z; ar[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); var o := MeshInstance3D.new(); o.mesh = m; o.material_override = kit.ground; o.position = Vector3(org.x, 0, org.y)
	if not shade: o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return o
## The ground at a place in this chunk, exactly as drawn
func ground(p: Vector2) -> float:
	var q := (p - org) / STEP; if q.x < 0 or q.y < 0 or q.x >= N or q.y >= N: return land.surface(p.x, p.y)
	var i := int(q.x); var j := int(q.y); var u := q.x - i; var v := q.y - j; var w := N + 3; var a := (j + 1) * w + i + 1
	if u + v < 1: return _h[a] + u * (_h[a + 1] - _h[a]) + v * (_h[a + w] - _h[a])
	return _h[a + w + 1] + (1 - u) * (_h[a + w] - _h[a + w + 1]) + (1 - v) * (_h[a + 1] - _h[a + w + 1])
func _corner(p: Vector2) -> int: var q := ((p - org) / STEP).round(); return clampi(int(q.y), 0, N) * (N + 1) + clampi(int(q.x), 0, N)
func _steep(p: Vector2) -> float: return _n[_corner(p)].y
func _mine(p: Vector2) -> bool: return Rect2(org, Vector2.ONE * SIZE).has_point(p)

# ---- what stands on it

func _pick(r: RandomNumberGenerator, a: String, n: int) -> String: return "%s_%d" % [a, r.randi_range(1, n)]
## part: how wide the squares are that are drawn, and hidden from far away, as one
func _add(n: String, look: String, xf: Transform3D, far_ := 0.0, shade := true, part := SIZE):
	var o := Vector3(org.x, 0, org.y); xf.origin -= o; var k := Vector2i(floori(clampf(xf.origin.x, 0, SIZE - .01) / part), floori(clampf(xf.origin.z, 0, SIZE - .01) / part))
	_put.get_or_add([n + "|" + look, far_, shade, k], []).append(xf); count[n] = count.get(n, 0) + 1
func _plant(node: Node3D, part: float):
	for k in _put:
		var xs: Array = _put[k]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = kit.dressed[k[0]]; mm.instance_count = xs.size(); var o := Vector3((k[3].x + .5) * part, xs[0].origin.y, (k[3].y + .5) * part)
		for i in xs.size(): mm.set_instance_transform(i, xs[i].translated(-o))
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.position = o; node.add_child(n)
		if k[1] > 0: n.visibility_range_end = k[1]
		if not k[2]: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_put = {}
func _lean(r: RandomNumberGenerator, most: float) -> Basis: return Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3(r.randfn(), .0, r.randfn() + .001).normalized(), r.randf() * most)
func _tree(r: RandomNumberGenerator, n: String, p: Vector2, s: float, look := ""):
	var I: Dictionary = kit.info[n]; var b := _lean(r, .05); var y := ground(p); _add(n, look, Transform3D(b.scaled(Vector3(s, s * r.randf_range(.92, 1.12), s)), Vector3(p.x, y - .05 - (1 - _steep(p)) * .9, p.y)))
	var t: Array = I.trunk; var cs := CylinderShape3D.new(); cs.radius = minf(t[2], .95 if n.begins_with("Twisted") else .36) * s; cs.height = 6.0 * s
	var o := b * (Vector3(t[0], 0, t[1]) * s) if not n.begins_with("Pine") else Vector3.ZERO; _solid.append(["wood", cs, Transform3D(Basis(), Vector3(p.x, y + 2.6 * s, p.y) + o)]); feet.append(Vector3(p.x + o.x, p.y + o.z, cs.radius + .15)); trees.append([p, n])
func _rock(r: RandomNumberGenerator, n: String, p: Vector2, s: Vector3, look := "", sink := .12, tilt := .10):
	var R: float = kit.info[n].r * maxf(s.x, s.z); var y := land.height(p.x, p.y); for k in 8: y = minf(y, land.height(p.x + cos(k * TAU / 8) * R * .7, p.y + sin(k * TAU / 8) * R * .7)) # sits on the lowest side, so nothing floats on a slope
	var xf := Transform3D(_lean(r, tilt) * Basis.from_scale(s), Vector3(p.x, y - sink * s.y, p.y)); _add(n, look, xf); _solid.append(["stone", kit.solid[n if s.y > 1.6 or n.begins_with("Spire") else n + "~"], xf]); feet.append(Vector3(p.x, p.y, R * .78))

func _landmarks():
	for m in _marks:
		if not _mine(m.p): continue
		if m.kind == "camp": feet.append(Vector3(m.p.x, m.p.y, 4.4)); continue # wilds_world.gd builds it, here it only keeps its floor bare
		var r := RandomNumberGenerator.new(); r.seed = m.dice; var p: Vector2 = m.p; var s: float = m.s; var big := "sandbig" if m.sand else "big"
		match m.kind:
			"giant": _rock(r, m.name, p, Vector3(s, s * r.randf_range(1.1, 1.9), s), "spire" if m.name.begins_with("Spire") else big, .14, .10); _steps(r, p, s * 1.5, s * .30, 5, m.sand)
			"rocks": _rock(r, _pick(r, "Rock_Medium", 3), p, Vector3(s, s * r.randf_range(1.0, 1.35), s), big, .10); _steps(r, p, s * 1.55, s * .42, r.randi_range(3, 6), m.sand)
			"spires": for i in r.randi_range(1, 3): var q := s * (1.0 if i == 0 else r.randf_range(.45, .7)); var o := p + (Vector2.from_angle(r.randf() * 2 + i * 2.6) * s * 2.3 if i > 0 else Vector2.ZERO); if i == 0 or land.off_trail(o, q * 1.5): _rock(r, _pick(r, "Spire", 8), o, Vector3(q, q * r.randf_range(1.1, 1.5), q), "spire", .08, .04)
			"tree": _tree(r, _pick(r, "TwistedTree", 5), p, s, "lilac" if m.biome == Wilds.BLOSSOM and r.randf() < .75 else "red")
## Smaller rocks that lean on a big one like steps
func _steps(r: RandomNumberGenerator, p: Vector2, out: float, size: float, n: int, sand: bool):
	for i in n:
		var q := size * r.randf_range(.68, 1.3); var o := p + Vector2.from_angle(TAU * i / n + r.randf() * .7) * (out + q * .5)
		if land.off_trail(o, q * 1.6): _rock(r, _pick(r, "Rock_Medium", 3), o, Vector3(q, q * r.randf_range(.8, 1.3), q), ("sandbig" if sand else "big") if q > 1.8 else "sand" if sand else "", .12, .2)
## Is there room, clear of trails and landmarks?
func _open(p: Vector2, rad: float) -> bool:
	for m in _marks: if p.distance_squared_to(m.p) < (m.r + rad) * (m.r + rad): return false
	for k in 4: var o := Vector2.from_angle(k * TAU / 4) * (rad + .3); if land.trail(p.x + o.x, p.y + o.y) > .25: return false
	return land.trail(p.x, p.y) < .2

func _wood():
	var r := land.dice(3, at); var mix := [r.randi(), r.randi(), r.randi()]; var C := 4.0
	var kind := func(a: String, n: int) -> String: return "%s_%d" % [a, 1 + (mix[r.randi() % 3] % n)] # three sorts of each tree to a chunk, which keeps the drawing cheap
	for i in int(SIZE / C): for j in int(SIZE / C):
		var p := org + (Vector2(i, j) + Vector2(r.randf_range(.24, .76), r.randf_range(.24, .76))) * C; var dart := r.randf(); var blur := r.randfn() * .012; if dart > .62: continue
		var q := land.probe(p.x, p.y); var n := land.patch(p.x, p.y); var b := land.biome(q, blur); var high := land.rugged(p.x, p.y); var thick := 0.0
		match b:
			Wilds.PINE: thick = .30 + n * .9
			Wilds.AUTUMN: thick = .20 + n * .9
			Wilds.BLOSSOM: thick = .12 + n * .8
			Wilds.DEAD: thick = .13 + n * .5
			Wilds.DESERT: thick = .045 + maxf(0, n) * .12
			_: thick = .022 if n < .08 else .22
		thick *= 1 - .75 * high * smoothstep(30, 70, q.x)
		if dart > thick or _steep(p) < (.90 if b == Wilds.DESERT else .78) or not _open(p, 1.6): continue
		match b:
			Wilds.PINE: _tree(r, kind.call("Pine", 5), p, r.randf_range(.9, 1.55), "pine")
			Wilds.AUTUMN: _tree(r, kind.call("CommonTree", 5), p, r.randf_range(.9, 1.4), "autumn")
			Wilds.BLOSSOM: _tree(r, kind.call("CommonTree", 5), p, r.randf_range(.85, 1.3), "red" if n > 0 else "")
			Wilds.DEAD: _tree(r, kind.call("DeadTree", 5), p, r.randf_range(.7, 1.05))
			Wilds.DESERT:
				if r.randf() < .18: _tree(r, kind.call("DeadTree", 2), p, r.randf_range(.5, .8))
				else: _cactus(r, p)
			_: _tree(r, kind.call("CommonTree", 5), p, r.randf_range(.85, 1.35), "autumn" if r.randf() < .06 else "")
func _cactus(r: RandomNumberGenerator, p: Vector2):
	var k := r.randf(); var n := "Cactus_2" if k < .55 else "Cactus_1" if k < .8 else "Cactus_3"; var s := r.randf_range(1.5, 2.6) if n != "Cactus_3" else r.randf_range(1.0, 2.0); var y := ground(p)
	_add(n, "", Transform3D(_lean(r, 0).scaled(Vector3.ONE * s), Vector3(p.x, y - .06, p.y))); var cs := CylinderShape3D.new(); cs.radius = (.17 if n != "Cactus_3" else .30) * s; cs.height = kit.info[n].top * s; _solid.append(["plant", cs, Transform3D(Basis(), Vector3(p.x, y + cs.height * .5, p.y))]); feet.append(Vector3(p.x, p.y, cs.radius)); trees.append([p, n])
func _stones():
	var r := land.dice(4, at); var C := 8.0
	for i in int(SIZE / C): for j in int(SIZE / C):
		var p := org + (Vector2(i, j) + Vector2(r.randf_range(.1, .9), r.randf_range(.1, .9))) * C; var high := land.rugged(p.x, p.y); if r.randf() > .09 + .28 * high: continue
		var s := r.randf_range(.35, 1.1) * (1 + high); if not _open(p, s * 1.6) or feet.any(func(f): return p.distance_to(Vector2(f.x, f.y)) < f.z + s * 1.5): continue
		_rock(r, _pick(r, "Rock_Medium", 3), p, Vector3(s, s * r.randf_range(.8, 1.2), s), "sand" if _z[_corner(p)].x > .5 else "", .12, .25)

# ---- only close by

func make_near() -> Node3D:
	var node := Node3D.new(); node.position = Vector3(org.x, 0, org.y); var bodies := {}
	var faces := PackedVector3Array(); var w := N + 3; var v := func(i: int, j: int) -> Vector3: return Vector3(i * STEP, _h[(j + 1) * w + i + 1], j * STEP)
	for j in N: for i in N: var b: Vector3 = v.call(i + 1, j); var c: Vector3 = v.call(i, j + 1); faces.append_array([v.call(i, j), b, c, b, v.call(i + 1, j + 1), c])
	var sh := ConcavePolygonShape3D.new(); sh.set_faces(faces)
	for s in [["ground", sh, Transform3D(Basis(), node.position)]] + _solid:
		if not bodies.has(s[0]): var b := StaticBody3D.new(); b.set_meta("made_of", s[0]); node.add_child(b); bodies[s[0]] = b
		var cs := CollisionShape3D.new(); cs.shape = s[1]; cs.transform = s[2].translated(-node.position); bodies[s[0]].add_child(cs)
	var had := count.duplicate(); _small(); _plant(node, 32.0); near = node
	_near_count = {}; for k in count: if count[k] != had.get(k, 0): _near_count[k] = count[k] - had.get(k, 0)
	return node
var _near_count := {}
func drop_near(): near.queue_free(); near = null; for k in _near_count: count[k] -= _near_count[k]
func _little(r: RandomNumberGenerator, n: String, p: Vector2, s: float, look := "", far_ := 75.0, sink := .02, lean := .12):
	if _mine(p): _add(n, look, Transform3D(_lean(r, lean) * Basis.from_scale(Vector3.ONE * s), Vector3(p.x, ground(p) - sink, p.y)), far_ + 18.0, far_ > 80, 32.0)
func _bare(p: Vector2) -> bool: # small plants only need free soil that isn't too steep
	if not _mine(p) or _z[_corner(p)].y > .25 or _steep(p) < .74: return false
	for f in feet: if absf(f.x - p.x) < f.z and absf(f.y - p.y) < f.z: return false
	return true
func _round(r: RandomNumberGenerator, p: Vector2, a: float, b: float) -> Vector2: return p + Vector2.from_angle(r.randf() * TAU) * r.randf_range(a, b)
func _small():
	var r := land.dice(5, at)
	for t in trees: # what grows in the shade
		var p: Vector2 = t[0]; var b := land.biome(land.probe(p.x, p.y)); var old: bool = t[1].begins_with("Twisted")
		for i in r.randi_range(0, 3) + (5 if old else 0):
			var q := _round(r, p, .8 if not old else 1.6, 3.0 if not old else 6.0); var k := r.randf(); if not _bare(q): continue
			if b == Wilds.DESERT:
				if k < .5: _little(r, "Aloe", q, r.randf_range(.5, .9), "", 90)
			elif b == Wilds.DEAD: _little(r, "Mushroom_Common", q, r.randf_range(.8, 1.7), "", 55)
			elif b == Wilds.PINE: _little(r, "Fern_1" if k < .55 else "Mushroom_Common" if k < .8 else "Clover_1", q, r.randf_range(.5, 1.0) if k < .55 else r.randf_range(.7, 1.3) if k < .8 else .42, "", 90.0 if k < .55 else 45.0)
			else: _little(r, "Clover_2" if k < .4 else "Plant_1_Big" if k < .65 else "Mushroom_Common" if k < .8 else "Fern_1", q, .42 if k < .65 else .8, "", 60)
		if old or t[1].begins_with("Dead") and b == Wilds.DEAD and r.randf() < .3: # shelf mushrooms on old trunks
			var a := r.randf() * TAU; var q := p + Vector2.from_angle(a) * (.95 if old else .30); _add("Mushroom_Laetiporus", "", Transform3D(Basis(Vector3.UP, -a + PI / 2).scaled(Vector3.ONE * (.8 if old else .5)), Vector3(q.x, ground(p) + 1.1, q.y)), 80, false, 32.0)
	for i in 30: # bushes and ferns in the open
		var p := org + Vector2(r.randf(), r.randf()) * SIZE; var b := land.biome(land.probe(p.x, p.y)); if not _bare(p) or not _open(p, .5) or b == Wilds.DEAD and i > 5: continue
		if b == Wilds.DESERT: _little(r, "Bush_Common" if i % 3 else "Aloe", p, r.randf_range(.5, .9), "sage" if i % 3 else "", 110, .1)
		elif b in [Wilds.PINE, Wilds.DEAD]: _little(r, "Fern_1", p, r.randf_range(.7, 1.2), "", 90)
		elif i < 20: _little(r, "Bush_Common" if i % 3 else "Bush_Common_Flowers", p, r.randf_range(.8, 1.35), "red" if i % 7 == 0 or b == Wilds.AUTUMN and i % 2 else "", 110, .1)
	for i in 16: # flowers come in little crowds
		var c := org + Vector2(r.randf(), r.randf()) * SIZE; var b := land.biome(land.probe(c.x, c.y)); var kind: String = ["Flower_3_Group", "Flower_4_Group", "Plant_7_Big"][r.randi() % 3]; var n := r.randi_range(4, 11)
		if b in [Wilds.DESERT, Wilds.DEAD] or b != Wilds.BLOSSOM and i > (4 if b == Wilds.PINE else 10): continue
		for k in n: var q := c + Vector2(r.randfn(), r.randfn()) * 1.7; if _bare(q): _little(r, kind, q, r.randf_range(.30, .46) if kind != "Plant_7_Big" else r.randf_range(.5, .8), "", 62)
	for i in 450: # stones along the trails, and some lying about on high ground
		var p := org + Vector2(r.randf(), r.randf()) * SIZE; var z := _z[_corner(p)]; var k := r.randf(); var look := "sand" if z.x > .5 else ""
		if z.y < .22 and (i > 50 or land.rugged(p.x, p.y) < .3 and i > 8): continue
		if k < .35 and z.y > .22: _little(r, _pick(r, "RockPath_Round_Small", 3) if k < .29 else "RockPath_Round_Thin" if k < .32 else "RockPath_Round_Wide", p, r.randf_range(.8, 1.3), look, 60, .05, .03)
		else: _little(r, _pick(r, "Pebble_Round", 5), p, r.randf_range(.8, 2.4), look, 45, .03)

## c: which 16 m of the chunk. stands: the feet of everything in this chunk and the ones around it
func make_grass(c: Vector2i, stands: Array) -> Array:
	var r := land.dice(6, at * 4 + c); var P := SIZE / 4; var o := Vector3((c.x + .5) * P, 0, (c.y + .5) * P); var corner := org + Vector2(c) * P; o.y = ground(corner + Vector2.ONE * P * .5); var close := []; var box := Rect2(corner, Vector2.ONE * P)
	for s in stands: for f in s: if box.grow(f.z).has_point(Vector2(f.x, f.y)): close.append(f)
	var A := PackedFloat32Array(); var B := PackedFloat32Array(); var W := kit.paint.get_width(); var n := 0
	for i in BLADES:
		var p := corner + Vector2(r.randf(), r.randf()) * P; var yaw := r.randf() * TAU; var s := r.randf_range(.8, 1.25)
		var px := kit.paint.get_pixel(posmod(int((p.x / 280.0 + .5) * W), W), posmod(int((p.y / 280.0 + .5) * W), W)); if px.a > .45: continue
		var g := (p - org) / STEP; var x := mini(int(g.x), N - 1); var y := mini(int(g.y), N - 1); var k := y * (N + 1) + x; if _n[k].y < .80: continue
		var z := _z[k].lerp(_z[k + 1], g.x - x).lerp(_z[k + N + 1].lerp(_z[k + N + 2], g.x - x), g.y - y); var q := _c[k]
		if z.y > .42 or z.x > .16 + .9 * absf(land._patch.get_noise_2d(p.x * 5, p.y * 5)) or q.a > .1 and r.randf() < q.a * 1.3: continue
		var hit := false
		for f in close: if (f.x - p.x) * (f.x - p.x) + (f.y - p.y) * (f.y - p.y) < f.z * f.z: hit = true; break
		if hit: continue
		s *= lerpf(1.15, .70, px.a * 2.0); var cs := cos(yaw) * s; var sn := sin(yaw) * s; var h := ground(p) - o.y; var lx := p.x - org.x - o.x; var lz := p.y - org.y - o.z; var col := [px.r * q.r * 2, px.g * q.g * 2, px.b * q.b * 2, px.a]
		A.append_array([cs, 0, sn, lx, 0, s, 0, h, -sn, 0, cs, lz]); A.append_array(col); n += 1
		if n % 2: cs *= 1.3; sn *= 1.3; B.append_array([cs, 0, sn, lx, 0, s * 1.3, 0, h, -sn, 0, cs, lz]); B.append_array(col)
	var out := []; if n == 0: return out
	for v in [[kit.tuft, A, 0.0, 28.0], [kit.tuft_far, B, 28.0, 82.0]]:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = v[0]; mm.instance_count = v[1].size() / 16; mm.buffer = v[1]
		var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.material_override = kit.grass; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visibility_range_begin = v[2]; m.visibility_range_end = v[3]; m.extra_cull_margin = 1.0; m.position = Vector3(org.x, 0, org.y) + o; out.append(m)
	return out
