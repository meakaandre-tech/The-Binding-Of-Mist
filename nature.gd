class_name Nature extends Node3D
## Plants the world: trees, rocks and plants from the nature and desert packs (art/nature.py), plus the trails, ropes and ziplines between them.
## Each kind of land has its own mix. To change what grows where, look at build().
const TRAILS := [ # places a trail runs through
	[Vector2(-15, 40), Vector2(-8, 31), Vector2(0, 22), Vector2(7, 10), Vector2(19, 3), Vector2(30, 0), Vector2(43, -4)],
	[Vector2(7, 10), Vector2(2, -3), Vector2(-5, -14), Vector2(-16, -27), Vector2(-28, -38), Vector2(-38, -44)],
	[Vector2(-8, 31), Vector2(-21, 18), Vector2(-33, 8), Vector2(-50, -2)],
	[Vector2(0, 22), Vector2(11, 32), Vector2(20, 45), Vector2(32, 52)],
	[Vector2(-5, -14), Vector2(-4, -22)], [Vector2(43, -4), Vector2(56, 18), Vector2(66, 40)]]
const LOOKOUT := Vector2(-3, -42)  # the big climbable rock in the pines
const DUNE_END := Vector2(11, 17); const PINE_END := Vector2(-13, 15) # where the two ziplines come down
const BARK := {"M_Bark_NormalTree": "bark1", "M_Bark_TwistedTree": "bark2", "M_Bark_DeadTree": "bark3"}
const GREEN := [Color(.78, .94, .34), Color(.26, .68, .34), Color(.04, .32, .36)]
const PINE := [Color(.46, .80, .46), Color(.10, .48, .42), Color(.03, .18, .34)]
const AUTUMN := [Color(1.0, .78, .30), Color(.96, .44, .18), Color(.52, .12, .26)]
const RED := [Color(1.0, .52, .42), Color(.88, .18, .28), Color(.36, .06, .32)]
const LILAC := [Color(.96, .78, 1.0), Color(.70, .46, .92), Color(.30, .18, .62)]
var world
var r := RandomNumberGenerator.new()
var lib := {}                      # name -> mesh
var info := {}
var count := {}                    # how many of each thing stand in the world
var trees := []                    # [place, name] of everything with a trunk
var _mats := {}
var _put := {}
var _taken := {}                   # 8 m squares of [place, radius]
var _lines := []                   # keep the air under ziplines free

func mat(n: String, look := "") -> Material:
	var k := n + look; if _mats.has(k): return _mats[k]
	var t := func(f: String) -> Texture2D: return load("res://tex/kit/" + f)
	var m: Material
	if BARK.has(n): m = world.sh("nature", {"tex": t.call(BARK[n] + ".jpg"), "nrm": t.call(BARK[n] + "_n.jpg"), "tint": {"bark1": Color(.92, .84, .84), "bark2": Color(1.05, .92, .96), "bark3": Color(.86, .74, .86)}[BARK[n]], "gloss": .1})
	elif n in ["M_Leaves_NormalTree", "M_Leaves_Pine", "M_Leaves_TwistedTree"]:
		var c: Array = {"": GREEN, "pine": PINE, "autumn": AUTUMN, "red": RED, "lilac": LILAC, "sage": [Color(.86, .82, .46), Color(.62, .52, .28), Color(.34, .20, .24)]}[look.get_slice("@", 0)]; var s := look.get_slice("@", 1).split_floats("-") if "@" in look else PackedFloat64Array([0, 1.4])
		m = world.sh("foliage", {"tex": t.call({"M_Leaves_NormalTree": "leaf1.png", "M_Leaves_Pine": "leaf2.png", "M_Leaves_TwistedTree": "leaf3.png"}[n]), "top": c[0], "mid": c[1], "low": c[2], "span": Vector2(s[0], s[1])})
	elif n in ["M_Leaves", "M_Flowers"]: m = world.sh("plant", {"tex": t.call("plants.png" if n == "M_Leaves" else "flowers.png"), "tall": 1.2, "tint": Color(1.05, 1.1, 1.0)})
	elif n == "M_Rocks" and look == "sand": m = world.sh("nature", {"tex": t.call("sandstone.jpg"), "tint": Color(1.12, .92, .84), "cool": Color(.80, .52, .74), "base": Color(.92, .56, .34), "sand": .7})
	elif n == "M_Rocks" and look == "sandbig": m = world.sh("nature", {"tex": t.call("sandstone.jpg"), "tint": Color(1.12, .90, .82), "cool": Color(.78, .50, .74), "base": Color(.92, .56, .36), "sand": .8, "even": .25})
	elif n == "M_Rocks": m = world.sh("nature", {"tex": t.call("rock.jpg"), "tint": Color(1.20, 1.16, 1.16), "cool": Color(.62, .66, .92), "base": Color(.80, .77, .78), "moss": .85, "even": .35 if look == "big" else .15, "sat": .75})
	elif n == "M_Desert": m = world.sh("nature", {"tex": t.call("desert.jpg"), "tint": Color(1.24, 1.10, 1.02) if look != "spire" else Color(1.42, 1.14, 1.0), "cool": Color(.66, .56, .90), "sand": .55 if look == "spire" else 0.0, "gloss": .25})
	elif n == "M_PathRocks" and look == "sand": m = world.sh("nature", {"tex": t.call("pebbles.jpg"), "tint": Color(1.25, .92, .72), "even": .6, "base": Color(.86, .60, .42)})
	elif n == "M_PathRocks": m = world.sh("nature", {"tex": t.call("pebbles.jpg"), "tint": Color(1.1, 1.08, 1.06), "even": .5, "base": Color(.78, .75, .74)})
	elif n == "M_Mushrooms": m = world.sh("nature", {"tex": t.call("mushrooms.jpg"), "tint": Color(1.35, 1.15, 1.1), "gloss": .4})
	else: push_error("No material for " + n); m = world.mats.stone
	_mats[k] = m; return m

func put(n: String, xf: Transform3D, look := "", far := 0.0, shadow := true): _put.get_or_add([n, look, far, shadow, Vector2i(floori(xf.origin.x / 48), floori(xf.origin.z / 48))], []).append(xf); count[n] = count.get(n, 0) + 1
func ground(p: Vector2, sink := 0.0) -> Vector3: return Vector3(p.x, world.hgt(p.x, p.y) - sink, p.y)
func open(p: Vector2, rad: float) -> bool:
	if absf(p.x) > 122 or p.y > 122 or p.y < -98 or p.distance_to(Town.AT) < 22.0 + rad or p.distance_to(world.SPAWN) < 4.0 + rad: return false
	for c in world.CAMPS: if p.distance_to(c[0]) < 10.5 + rad: return false
	for l in _lines: if p.distance_to(Geometry2D.get_closest_point_to_segment(p, l[0], l[1])) < 2.2 + rad: return false
	for k in 6: if world.trail(p.x + cos(k * TAU / 6) * (rad + .4), p.y + sin(k * TAU / 6) * (rad + .4)) > .3: return false
	if world.trail(p.x, p.y) > .2: return false
	var c := Vector2i((p / 8.0).floor())
	for x in range(-3, 4): for y in range(-3, 4): for q in _taken.get(c + Vector2i(x, y), []): if p.distance_to(q[0]) < rad + q[1]: return false
	return true
func take(p: Vector2, rad: float): _taken.get_or_add(Vector2i((p / 8.0).floor()), []).append([p, rad])

func tree(n: String, p: Vector2, s: float, look := "", room := 1.6):
	var I: Dictionary = info[n]; var yaw := r.randf() * TAU; var lf = I.get("leaf"); if lf: look += "@%.2f-%.2f" % [lf[0], lf[1]]
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3(r.randfn(), 0, r.randfn()).normalized(), r.randf() * .05); put(n, Transform3D(b.scaled(Vector3(s, s * r.randf_range(.92, 1.12), s)), ground(p, .05)), look)
	var tr: Array = I.trunk; var cs := CylinderShape3D.new(); cs.radius = minf(tr[2], .95 if n.begins_with("Twisted") else .36) * s; cs.height = 6.0 * s; var o := b * (Vector3(tr[0], 0, tr[1]) * s if not n.begins_with("Pine") else Vector3.ZERO)
	world.body(cs, Transform3D(Basis(), ground(p) + o + Vector3.UP * 2.6 * s), "wood"); var q: float = cs.radius + .15; world.foot.append(Rect2(p.x + o.x - q, p.y + o.z - q, q * 2, q * 2)); take(p, room * s); trees.append([p, n])
## A rock with a real surface to stand on. s: size in all three directions.
func rock(n: String, p: Vector2, s: Vector3, look := "", sink := .12, yaw := -1.0, tilt := .10) -> Transform3D:
	var b := Basis(Vector3.UP, r.randf() * TAU if yaw < 0 else yaw) * Basis(Vector3(r.randfn(), 0, r.randfn()).normalized(), r.randf() * tilt); var R: float = info[n].r * maxf(s.x, s.z); var y := INF
	for k in 8: y = minf(y, world.hgt(p.x + cos(k * TAU / 8) * R * .7, p.y + sin(k * TAU / 8) * R * .7)) # sits on the lowest side, so nothing floats on a slope
	var xf := Transform3D(b * Basis.from_scale(s), Vector3(p.x, minf(y, world.hgt(p.x, p.y)) - sink * s.y, p.y)); put(n, xf, look)
	var m: ArrayMesh = lib[n]; world.body(m.create_trimesh_shape() if s.y > 1.6 or n.begins_with("Spire") else m.create_convex_shape(), xf); var f := R * .72; world.foot.append(Rect2(p.x - f, p.y - f, f * 2, f * 2)); take(p, R * .95); return xf
## How high the top of a placed rock is at some spot, or -INF
var _tri := {}
func top_of(n: String, xf: Transform3D, x: float, z: float) -> float:
	if not _tri.has(n): _tri[n] = (lib[n] as ArrayMesh).generate_triangle_mesh()
	var inv := xf.affine_inverse(); var h: Dictionary = (_tri[n] as TriangleMesh).intersect_ray(inv * Vector3(x, 200, z), (inv.basis * Vector3.DOWN).normalized()); return (xf * (h.position as Vector3)).y if not h.is_empty() else -INF

func small(n: String, p: Vector2, s: float, look := "", far := 75.0, sink := .02, lean := .12): put(n, Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3(r.randfn(), 0, r.randfn()).normalized(), r.randf() * lean) * Basis.from_scale(Vector3.ONE * s), ground(p, sink)), look, far, far > 80)
func near(p: Vector2, a: float, b: float) -> Vector2: return p + Vector2.from_angle(r.randf() * TAU) * r.randf_range(a, b)
func clear_of(p: Vector2, rad := .2) -> bool: # small plants only need bare soil
	if world.trail(p.x, p.y) > .25 or p.distance_to(Town.AT) < 19 or world.blocked(p.x, p.y): return false
	for c in world.CAMPS: if p.distance_to(c[0]) < 9: return false
	return true

func build():
	r.seed = 11; info = JSON.parse_string(FileAccess.get_file_as_string("res://models/nature.json")); var g: Node = load("res://models/nature.glb").instantiate()
	for m in g.find_children("*", "MeshInstance3D", true, false): lib[String(m.name)] = m.mesh
	g.free(); _lines = [[Vector2(-3, -34), PINE_END], [world.HILL, DUNE_END]]
	var pick := func(a: String, n: int) -> String: return "%s_%d" % [a, r.randi_range(1, n)]
	_lookout()
	# landmarks: old twisted trees, each in its own clearing
	for q in [[-13, 3, 1.0, 1, "red"], [18, 24, .85, 5, "red"], [-60, 34, 1.1, 3, "lilac"], [-9, 60, 1.0, 2, "lilac"], [-66, -30, 1.1, 4, "red"], [16, -34, .95, 3, "red"], [-86, 66, 1.2, 1, "lilac"]]: tree("TwistedTree_%d" % q[3], Vector2(q[0], q[1]), q[2], q[4], 5.0)
	# rock outcrops you can climb: where, how big, how many smaller ones lean on it
	for q in [[-62, 14, 4.2, 5], [-76, -8, 5.5, 6], [-20, 72, 4.0, 5], [-58, 74, 4.6, 4], [12, -66, 4.2, 5], [-62, -62, 5.0, 5], [-34, -20, 2.6, 4], [22, -20, 2.4, 3], [-24, -72, 4.4, 4], [-88, 34, 5.0, 4]]: outcrop(Vector2(q[0], q[1]), q[2], q[3], "")
	for q in [[78, 22, 5.2, 5], [88, -34, 5.6, 5], [52, 78, 5.0, 5], [62, -58, 4.6, 5], [40, 26, 2.6, 4], [92, 60, 5.4, 4], [44, -40, 3.2, 4]]: outcrop(Vector2(q[0], q[1]), q[2], q[3], "sand")
	for q in [[70, 2, 4.2, 7], [84, 44, 4.0, 2], [48, -72, 4.6, 3], [36, 78, 3.6, 1], [74, -78, 4.8, 5], [96, 6, 5.0, 8], [30, -52, 2.6, 6], [58, 60, 2.8, 4], [76, -46, 3.0, 2]]:
		var p := Vector2(q[0], q[1]); if open(p, 1.0): rock("Spire_%d" % q[3], p, Vector3(q[2], q[2] * r.randf_range(1.1, 1.5), q[2]), "spire", .06, -1, .04)
	_edge()
	# trees, by the kind of land. thick: how much of the darts stick. Low noise leaves clearings
	for i in 4200:
		var p := Vector2(r.randf_range(-120, 120), r.randf_range(-97, 120)); var d: float = world.desert(p.x, p.y); var n: float = world.nz.get_noise_2d(p.x * 1.7 + 500, p.y * 1.7)
		if d > .5:
			if r.randf() > .10 or not open(p, 1.8): continue
			if n > .12: tree(pick.call("DeadTree", 2), p, r.randf_range(.55, .85), "", 5.0)
			else: _cactus(p)
		elif p.y < -12 + world.nz.get_noise_2d(p.x, 70) * 22: # pines, thicker towards the mist
			var thick := smoothstep(-10, -60, p.y) * .5 + n * 1.2 + .28; if r.randf() > thick or not open(p, 1.7): continue
			if p.y < -66 and r.randf() < .30: tree(pick.call("DeadTree", 5), p, r.randf_range(.7, 1.0), "", 3.0)
			else: tree(pick.call("Pine", 5), p, r.randf_range(.9, 1.55), "pine", 1.7)
		elif p.y > 54 + n * 20 and p.x > -44: # the autumn wood in the south
			if r.randf() > .45 + n or not open(p, 1.8): continue
			tree(pick.call("CommonTree", 5), p, r.randf_range(.9, 1.4), "autumn", 1.9)
		elif n > .06 and r.randf() < .5 and open(p, 2.4): tree(pick.call("CommonTree", 5), p, r.randf_range(.85, 1.35), "" if n < .30 else "autumn", 2.4) # small groves in the meadow
	# loose stones, and the bigger plants
	for i in 420:
		var p := Vector2(r.randf_range(-108, 108), r.randf_range(-88, 108)); var d: float = world.desert(p.x, p.y) > .5
		if i < 90 and open(p, .8): rock(pick.call("Rock_Medium", 3), p, Vector3.ONE * r.randf_range(.35, 1.1) * Vector3(1, r.randf_range(.8, 1.2), 1), "sand" if d else "", .10, -1, .25)
		elif i >= 90 and clear_of(p) and open(p, .5):
			if d: small("Bush_Common", p, r.randf_range(.5, .9), "sage", 110, .1)
			elif p.y < -18: small("Fern_1", p, r.randf_range(.7, 1.2), "", 90)
			else: small("Bush_Common" if i % 3 else "Bush_Common_Flowers", p, r.randf_range(.8, 1.35), "red" if i % 7 == 0 else "", 110, .1)
	_undergrowth(); _trail_stones(); _plant(); _zips()

func outcrop(p: Vector2, s: float, n: int, look: String):
	if not open(p, 1.0): push_warning("No room for the rocks at %s" % p); return
	var big := "big" if look == "" else "sandbig"; rock("Rock_Medium_%d" % r.randi_range(1, 3), p, Vector3(s, s * r.randf_range(1.0, 1.35), s), big, .10)
	for i in n: # smaller ones lean on it like steps
		var a := TAU * i / n + r.randf() * .7; var q := s * r.randf_range(.28, .55); var o := p + Vector2.from_angle(a) * (s * 1.55 + q * .5)
		if world.trail(o.x, o.y) < .2 and not world.CAMPS.any(func(c): return o.distance_to(c[0]) < 10 + q * 1.6) and o.distance_to(Town.AT) > 20 + q * 1.6: rock("Rock_Medium_%d" % r.randi_range(1, 3), o, Vector3(q, q * r.randf_range(.8, 1.3), q), look if q < 1.8 else big, .12, -1, .2)
func _cactus(p: Vector2):
	var k := r.randf(); var n := "Cactus_2" if k < .55 else ("Cactus_1" if k < .8 else "Cactus_3"); var s := r.randf_range(1.5, 2.6) if n != "Cactus_3" else r.randf_range(1.0, 2.0)
	put(n, Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * s), ground(p, .06)), "", 0.0); var cs := CylinderShape3D.new(); cs.radius = (.17 if n != "Cactus_3" else .30) * s; cs.height = info[n].top * s; world.body(cs, Transform3D(Basis(), ground(p) + Vector3.UP * cs.height * .5), "plant"); take(p, 1.8 * s)
	for i in r.randi_range(0, 2): var q := near(p, 1.2, 2.6); if clear_of(q): small("Aloe", q, r.randf_range(.5, .9), "", 90)

func _undergrowth():
	for t in trees:
		var p: Vector2 = t[0]; var d: bool = world.desert(p.x, p.y) > .4; if d: continue
		var pine: bool = (t[1] as String).begins_with("Pine")
		for i in r.randi_range(0, 3):
			var q := near(p, .8, 3.0); if not clear_of(q): continue
			var k := r.randf()
			if pine or p.y < -20: small("Fern_1" if k < .55 else "Mushroom_Common" if k < .8 else "Clover_1", q, r.randf_range(.5, 1.0) if k < .55 else r.randf_range(.7, 1.3) if k < .8 else .42, "", 90.0 if k < .55 else 45.0)
			else: small("Clover_2" if k < .4 else "Plant_1_Big" if k < .65 else "Mushroom_Common" if k < .8 else "Fern_1", q, .42 if k < .65 else .8, "", 60)
	for i in 130: # flowers come in little crowds
		var c := Vector2(r.randf_range(-105, 60), r.randf_range(-45, 105)); if world.desert(c.x, c.y) > .3: continue
		var kind: String = ["Flower_3_Group", "Flower_4_Group", "Plant_7_Big"][r.randi() % 3]
		for k in r.randi_range(4, 11): var q := c + Vector2(r.randfn(), r.randfn()) * 1.7; if clear_of(q): small(kind, q, r.randf_range(.30, .46) if kind != "Plant_7_Big" else r.randf_range(.5, .8), "", 62)
	for t in trees: # shelf mushrooms on some old trunks
		if not (t[1] as String).begins_with("Twisted"): continue
		var a := r.randf() * TAU; var q: Vector2 = t[0] + Vector2.from_angle(a) * .95; put("Mushroom_Laetiporus", Transform3D(Basis(Vector3.UP, -a + PI / 2).scaled(Vector3.ONE * .8), ground(q) + Vector3.UP * 1.1), "", 70)
func _trail_stones():
	for t in TRAILS:
		var c := Curve2D.new(); for i in t.size(): var h: Vector2 = (t[mini(i + 1, t.size() - 1)] - t[maxi(i - 1, 0)]) * .17; c.add_point(t[i], -h, h)
		var s := 0.0
		while s < c.get_baked_length():
			var p := c.sample_baked(s) + Vector2(r.randfn(), r.randfn()) * .7; s += r.randf_range(.8, 3.4); var d: bool = world.desert(p.x, p.y) > .5
			if p.distance_to(Town.AT) < 14 or world.CAMPS.any(func(q): return p.distance_to(q[0]) < 6): continue
			if r.randf() < .35: small("RockPath_Round_Small_%d" % r.randi_range(1, 3), p, r.randf_range(.8, 1.3), "sand" if d else "", 60, .05, .03)
			else: small("Pebble_Round_%d" % r.randi_range(1, 5), p, r.randf_range(.8, 2.4), "sand" if d else "", 45, .03)

## The giant rocks round the edge of the map, two staggered rows: green-topped on the meadow side, sandstone on the desert side.
func _edge():
	for row in 2:
		var n := 30 + row * 6
		for i in n:
			var a := TAU * (i + r.randf_range(-.25, .25) + row * .5) / n; var R := 132.0 + row * 36.0; var x := cos(a) * R; var z := sin(a) * R; if z < -92: continue
			var s := r.randf_range(9, 13) * (1.0 + row * .45); var sand: bool = world.desert(x * .82, z * .82) > .5; var spire := sand and r.randf() < .35
			put("Spire_%d" % [2, 3, 7][r.randi() % 3] if spire else "Rock_Medium_%d" % r.randi_range(1, 3), Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3(r.randfn(), 0, r.randfn()).normalized(), r.randf() * .12) * Basis.from_scale(Vector3(s, s * r.randf_range(1.2, 2.2), s) * (.8 if spire else 1.0)), Vector3(x, 4, z)), ("spire" if spire else "sandbig") if sand else "big", 0.0, false)

var _top := Vector3.ZERO
var _rock_at := Transform3D()
func _lookout():
	var n := "Rock_Medium_3"; var xf := rock(n, LOOKOUT, Vector3(5.4, 7.4, 5.4), "big", .06, .4, .0); _rock_at = xf; var best := -INF
	for x in range(-8, 9): for z in range(-8, 9): var h := top_of(n, xf, LOOKOUT.x + x, LOOKOUT.y + z); if h - Vector2(x, z).length() * .10 > best: best = h - Vector2(x, z).length() * .10; _top = Vector3(LOOKOUT.x + x, h, LOOKOUT.y + z)
	# the rope lies along the south face, pulled tight from the top down to the ground
	var pts := []; var z1 := _top.z + 2.5
	while top_of(n, xf, _top.x, z1) > _top.y - .5 and z1 < _top.z + 9: z1 += .25
	while z1 < _top.z + 30:
		var h := top_of(n, xf, _top.x, z1); var gy: float = world.hgt(_top.x, z1); pts.append(Vector2(z1, maxf(h, gy))); z1 += .25
		if h < gy + .2: break
	pts.append(Vector2(z1 + 1.0, world.hgt(_top.x, z1 + 1.0))); var hull := [pts[-1]]
	for i in range(pts.size() - 2, -1, -1): # taut: only the points that stick out furthest
		while hull.size() > 1 and ((hull[-1] - hull[-2]) as Vector2).cross(pts[i] - hull[-2]) <= 0: hull.pop_back()
		hull.append(pts[i])
	var line := []; for q in hull: line.append(Vector3(_top.x, q.y + .16, q.x))
	world.pipe(line, true)["lift"] = .02; _stake(line[0], .5); _stake(line[-1], .5)
	for k in 5:
		var a := TAU * k / 5 + 1.2
		if absf(angle_difference(a, PI / 2)) > .7: rock("Rock_Medium_%d" % (1 + k % 3), LOOKOUT + Vector2.from_angle(a) * 11.5, Vector3.ONE * r.randf_range(1.6, 2.8), "big", .12, -1, .2)
func _stake(p: Vector3, h: float): world.add(Kit.cyl(.11, h + .6, .03, 12), world.mats.wood, p + Vector3.UP * (h * .5 - .3))
func _post(p: Vector3, h: float, along: Vector3):
	var y := atan2(along.x, along.z); world.add(Kit.merge([[Kit.lathe([[.24, -.8], [.22, .1], [.15, .5], [.13, h - .2], [.16, h], [.16, h + .22], [0, h + .3]], 12), Transform3D()], [Kit.rbox(Vector3(1.1, .16, .16), .04), Transform3D(Basis(), Vector3(0, h + .05, 0))], [Kit.cyl(.06, 1.7, .02, 8), Transform3D(Basis(Vector3.RIGHT, .55), Vector3(0, .6, -.5))]]), world.mats.wood, p, Vector3(0, rad_to_deg(y), 0))
	var c := CylinderShape3D.new(); c.radius = .16; c.height = h; world.body(c, Transform3D(Basis(), p + Vector3.UP * h * .5), "wood")
func _zips():
	for q in [[_top, PINE_END], [ground(world.HILL), DUNE_END]]:
		var a: Vector3 = q[0]; var b := ground(q[1]); var f := (b - a) * Vector3(1, 0, 1); f = f.normalized()
		if q[0] != _top: a += f * 9.0; a.y = world.hgt(a.x, a.z)
		var h := 2.7; _post(a, h, f); _post(b, h, -f); var A := a + Vector3.UP * (h + .05); var B := b + Vector3.UP * (h + .05); var L := A.distance_to(B)
		var sag := .035
		while sag > -.05: # as much sag as leaves room to hang under it
			var low := 99.0
			for i in range(3, int(L) - 3): var u := i / L; var w := A.lerp(B, u) + Vector3.DOWN * L * sag * 4 * u * (1 - u); low = minf(low, w.y - maxf(world.hgt(w.x, w.z), top_of("Rock_Medium_3", _rock_at, w.x, w.z)))
			if low > 2.5: break
			sag -= .01
		world.pipe([A, A.lerp(B, .5) + Vector3.DOWN * L * sag, B], false); world.foot.append(Rect2(b.x - .5, b.z - .5, 1, 1))

func _plant():
	for k in _put:
		var n: String = k[0]; var look: String = k[1]; var xs: Array = _put[k]; var o := Vector3((k[4].x + .5) * 48, 0, (k[4].y + .5) * 48); o.y = world.hgt(o.x, o.z)
		var key := n + "|" + look; var m: ArrayMesh = _dressed.get(key)
		if m == null: # one copy of the mesh for each look, with its materials put on. Keeps the lighter versions for the distance
			m = lib[n].duplicate(); for i in m.get_surface_count(): m.surface_set_material(i, mat(m.surface_get_material(i).resource_name, look if m.surface_get_material(i).resource_name not in BARK else ""))
			_dressed[key] = m
		var mm: MultiMeshInstance3D = world.multi(m, null, xs.map(func(x): return x.translated(-o)), [], k[3]); mm.position = o; mm.visibility_range_end = k[2] + (12.0 if k[2] > 0 else 0.0)
	_put = {}
var _dressed := {}
