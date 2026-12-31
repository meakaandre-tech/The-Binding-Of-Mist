class_name Factory extends Node3D
## The simulation: machines, belts, spark pipes and what you are carrying. No input or drawing of menus here (see builder.gd).

const ITEMS := {"ore": "Iron ore", "coal": "Coal", "wood": "Wood", "ingot": "Iron ingot", "plate": "Iron plate", "rod": "Iron rod"}
const TINT := {"ore": Color(.86, .42, .28), "coal": Color(.20, .19, .30), "wood": Color(.80, .48, .26), "ingot": Color(.74, .78, .90), "plate": Color(.60, .70, .88), "rod": Color(.90, .88, .80)}
## size: width, height, depth. in/out: belt ports. spark: made (+) or used (-) per minute. Belts leave from +Z and arrive at -Z.
const KINDS := {
	"miner": {"name": "Miner", "size": Vector3(4, 4.6, 4), "cost": {"plate": 10, "rod": 5}, "in": 0, "out": 1, "spark": -10, "does": "Digs up 60 a minute. Place it on a deposit."},
	"smelter": {"name": "Smelter", "size": Vector3(3.4, 4.2, 3.8), "cost": {"rod": 8}, "in": 1, "out": 1, "spark": -10, "does": "Melts iron ore into ingots, 30 a minute."},
	"workshop": {"name": "Workshop", "size": Vector3(3.8, 4.0, 4.2), "cost": {"plate": 8, "rod": 4}, "in": 1, "out": 1, "spark": -10, "does": "Presses ingots into plates or rods."},
	"storage": {"name": "Storage", "size": Vector3(2.6, 2.4, 2.6), "cost": {"plate": 6}, "in": 1, "out": 1, "spark": 0, "does": "Holds 400 items."},
	"burner": {"name": "Burner", "size": Vector3(2.2, 3.6, 2.2), "cost": {"plate": 6}, "in": 0, "out": 0, "spark": 30, "does": "Burns wood you put in by hand. Makes 30 spark."},
	"engine": {"name": "Steam engine", "size": Vector3(4.4, 4.4, 5.2), "cost": {"plate": 15, "rod": 10}, "in": 1, "out": 0, "spark": 80, "does": "Burns coal from a belt. Makes 80 spark, slow to warm up."},
	"forge": {"name": "Forge", "size": Vector3(3.6, 2.6, 2.8), "cost": {"plate": 10, "rod": 5}, "in": 0, "out": 0, "spark": 0, "does": "Upgrades your sword."}}
## what goes in, how many, what comes out, how many, seconds
const RECIPES := {"smelter": [["ore", 1, "ingot", 1, 2.0]], "workshop": [["ingot", 3, "plate", 2, 6.0], ["ingot", 1, "rod", 1, 4.0]]}
const FUEL := {"burner": ["wood", 12.0, 30], "engine": ["coal", 4.0, 40]}   # item, seconds each one lasts, how many fit
const BELT_SPEED := 1.2
const GAP := 1.2                # one item every 1.2 m: 60 a minute
const BELT_MAX := 40.0
const PIPE_MAX := 45.0
const START := {"plate": 46, "rod": 34, "wood": 10}
const SWORD := [{}, {"plate": 20, "rod": 10}, {"plate": 50, "rod": 30}, {"plate": 100, "rod": 60}]
const SWORD_TEXT := ["", "Heavy hits send out a shockwave", "Hits jump to a second skeleton", "Charges twice as fast"]
const SAVE := "user://factory.json"

class Machine:
	var kind := ""; var node: Node3D; var deposit := {}; var recipe := 0; var store := {}; var out := {}; var t := 0.0; var fuel := 0.0; var heat := 0.0
	var belts_in: Array = []; var belts_out: Array = []; var net = null; var state := ""; var moving: Array = []; var lamp: MeshInstance3D; var grass: Array = []; var rate := 0.0
	func n(d: Dictionary, k: String) -> int: return d.get(k, 0)
	func total(d: Dictionary) -> int:
		var s := 0; for k in d: s += d[k]
		return s
class Belt:
	var a: Machine; var b: Machine; var curve: Curve3D; var length := 0.0; var items: Array = []; var node: Node3D; var grass: Array = []
class Pipe:
	var a: Machine; var b: Machine; var line := {}; var node: Node3D

var world
var bag := {}
var machines: Array = []
var belts: Array = []
var pipes: Array = []
var nets: Array = []
var deposits: Array = []
var sword := 1
var saving := false
var _mm := {}
var _save_t := 0.0
var _lamps := {}

func setup():
	bag = START.duplicate(); var M: Dictionary = world.mats
	for q in [["on", Color(.35, 1, .55), 2.2], ["wait", Color(1, .72, .20), 1.8], ["off", Color(1, .20, .22), 1.6]]: var e := StandardMaterial3D.new(); e.albedo_color = q[1]; e.emission_enabled = true; e.emission = q[1]; e.emission_energy_multiplier = q[2]; _lamps[q[0]] = e
	var shapes := {"ore": world._rock(5, 9, 40.0, .85, 5), "coal": world._rock(9, 8, 40.0, .8, 5), "wood": Kit.cyl(.11, .62, .02, 10), "ingot": Kit.rbox(Vector3(.24, .16, .52), .04), "plate": Kit.rbox(Vector3(.52, .06, .52), .02), "rod": Kit.cyl(.055, .66, .015, 10)}
	for k in ITEMS:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = shapes[k]; mm.instance_count = 500; mm.visible_instance_count = 0; var i := MultiMeshInstance3D.new(); i.multimesh = mm; i.custom_aabb = AABB(Vector3(-150, -30, -150), Vector3(300, 90, 300))
		i.material_override = world.sh("paint", {"lit": TINT[k] * 1.15, "shade": TINT[k] * .5, "local": true, "gloss": .65 if k in ["ingot", "plate", "rod"] else .2, "strokes": .25, "scale": 1.2}); add_child(i); _mm[k] = mm
	for d in DEPOSITS: _deposit(d[0], d[1], M)

const DEPOSITS := [["ore", Vector2(-8, 37)], ["ore", Vector2(9, 28)], ["coal", Vector2(7, 43)]]
func _deposit(k: String, p: Vector2, M):
	var r := RandomNumberGenerator.new(); r.seed = int(p.x * 7 + p.y); var c := Vector3(p.x, world.hgt(p.x, p.y), p.y); var st := []; var ng := []
	for i in 11: var a := TAU * i / 11 + r.randf() * .3; var d := r.randf_range(1.5, 2.3); var s := r.randf_range(.35, .75); st.append([world.shared("dep%d" % (i % 3), func(): return world._rock(60 + i % 3, 9, 50.0, .7, 6)), Transform3D(Basis(Vector3.UP, r.randf() * 6).scaled(Vector3(s, s * .55, s)), Vector3(cos(a) * d, .04, sin(a) * d))])
	for i in 16: var a := r.randf() * TAU; var d := sqrt(r.randf()) * 1.9; var s := r.randf_range(.16, .36); ng.append([_mm[k].mesh, Transform3D(Basis(Vector3.UP, r.randf() * 6).scaled(Vector3.ONE * s), Vector3(cos(a) * d, .08, sin(a) * d))])
	var n := Node3D.new(); add_child(n); n.position = c; _mi(n, Kit.merge(st), M.rock); _mi(n, Kit.merge(ng), (get_child(ITEMS.keys().find(k)) as MultiMeshInstance3D).material_override)
	deposits.append({"kind": k, "pos": c, "node": n, "used": null}); clear_grass(Rect2(p.x - 2.1, p.y - 2.1, 4.2, 4.2))
func _mi(par: Node3D, mesh: Mesh, mat) -> MeshInstance3D: var i := MeshInstance3D.new(); i.mesh = mesh; i.material_override = mat; par.add_child(i); return i

## Hides grass tufts under a building and remembers them, so they come back when it is removed.
func clear_grass(r: Rect2) -> Array:
	var out := []
	for g in world.grass:
		if not r.intersects(Rect2(g.position.x - 10.5, g.position.z - 10.5, 21, 21)): continue
		# positions come from our own list: asking the graphics card for them one by one takes minutes
		var tufts: Array = g.get_meta("tufts"); var gone: Dictionary = g.get_meta("gone", {}); var ox: float = r.position.x - g.position.x; var oz: float = r.position.y - g.position.z
		for i in tufts.size():
			var x: Vector3 = tufts[i].origin
			if x.x < ox or x.z < oz or x.x > ox + r.size.x or x.z > oz + r.size.y: continue
			gone[i] = gone.get(i, 0) + 1; out.append([g, i]); if gone[i] == 1: g.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * .0001), x))
		g.set_meta("gone", gone)
	return out
func _regrow(a: Array): # a tuft comes back once nothing covers it any more
	for q in a:
		var gone: Dictionary = q[0].get_meta("gone"); gone[q[1]] -= 1
		if gone[q[1]] <= 0: gone.erase(q[1]); q[0].multimesh.set_instance_transform(q[1], q[0].get_meta("tufts")[q[1]])

# ---- carrying things
func give(k: String, n: int, tell := true):
	if n <= 0: return
	bag[k] = bag.get(k, 0) + n; if tell: world.hud.feed("+%d %s" % [n, ITEMS[k].to_lower()])
func has(cost: Dictionary) -> bool:
	for k in cost: if bag.get(k, 0) < cost[k]: return false
	return true
func pay(cost: Dictionary): for k in cost: bag[k] = bag.get(k, 0) - cost[k]
func refund(cost: Dictionary): for k in cost: bag[k] = bag.get(k, 0) + cost[k]
static func belt_cost(l: float) -> Dictionary: return {"plate": maxi(1, ceili(l / 5.0))}
static func pipe_cost(l: float) -> Dictionary: return {"rod": maxi(1, ceili(l / 5.0))}

# ---- building
func place(kind: String, at: Transform3D, free := false) -> Machine:
	var K: Dictionary = KINDS[kind]; if not free: pay(K.cost)
	var m := Machine.new(); m.kind = kind; m.node = Node3D.new(); add_child(m.node); m.node.global_transform = at; Shapes.build(kind, m.node, world, m)
	m.lamp = _mi(m.node, world.shared("lamp", func(): return ball(.13)), _lamps.off); m.lamp.position = Vector3(K.size.x * .5 - .25, 1.75, K.size.z * .5 - .1); m.lamp.visible = kind != "forge" and kind != "storage"
	var b := StaticBody3D.new(); b.set_meta("made_of", "metal" if kind != "storage" else "wood"); b.set_meta("machine", m); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(K.size.x, K.size.y * .8 + 2, K.size.z); c.shape = s; c.position.y = K.size.y * .4 - 1; b.add_child(c); m.node.add_child(b)
	if kind == "miner": for d in deposits: if d.pos.distance_to(Vector3(at.origin.x, d.pos.y, at.origin.z)) < 1.5: m.deposit = d; d.used = m
	var e: Vector3 = (at.basis * Vector3(K.size.x, 0, K.size.z)).abs(); m.grass = clear_grass(Rect2(at.origin.x - e.x * .55, at.origin.z - e.z * .55, e.x * 1.1, e.z * 1.1)); machines.append(m); _wire(); return m
func ball(r: float) -> SphereMesh: var s := SphereMesh.new(); s.radius = r; s.height = r * 2; s.radial_segments = 14; s.rings = 7; return s
func port(m: Machine, out: bool) -> Vector3: return m.node.global_transform * Vector3(0, 1.0, KINDS[m.kind].size.z * (.5 if out else -.5))
func socket(m: Machine) -> Vector3: return m.node.global_transform * Vector3(0, KINDS[m.kind].size.y, 0)
func free_port(m: Machine, out: bool) -> bool: return KINDS[m.kind]["out" if out else "in"] > (m.belts_out if out else m.belts_in).size()
func belt_curve(p: Vector3, dp: Vector3, q: Vector3, dq: Vector3) -> Curve3D:
	var c := Curve3D.new(); c.bake_interval = .2; var h := clampf(p.distance_to(q) * .42, .6, 7.0); c.add_point(p, Vector3.ZERO, dp * h); c.add_point(q, dq * h, Vector3.ZERO); return c
func link_curve(a: Machine, b: Machine) -> Curve3D: return belt_curve(port(a, true), a.node.global_basis.z, port(b, false), -b.node.global_basis.z)
func add_belt(a: Machine, b: Machine, free := false) -> Belt:
	var e := Belt.new(); e.a = a; e.b = b; e.curve = link_curve(a, b); e.length = e.curve.get_baked_length(); if not free: pay(belt_cost(e.length))
	e.node = Node3D.new(); add_child(e.node); Shapes.belt(e.node, e.curve, world); var bd := StaticBody3D.new(); bd.set_meta("made_of", "metal"); bd.set_meta("belt", e); var c := CollisionShape3D.new(); c.shape = Shapes.ribbon(e.curve, .62, .10).create_trimesh_shape(); bd.add_child(c); e.node.add_child(bd)
	for i in int(e.length) + 1: var q := e.curve.sample_baked(i); if q.y - world.hgt(q.x, q.z) < 1.6: e.grass.append_array(clear_grass(Rect2(q.x - .55, q.z - .55, 1.1, 1.1)))
	a.belts_out.append(e); b.belts_in.append(e); belts.append(e); return e
func pipe_points(a: Machine, b: Machine) -> Array:
	var p := socket(a); var q := socket(b); var d := p.distance_to(q); var up := Vector3.UP * minf(1.4, d * .12); var pts := [p]; var n := maxi(2, int(d / 7.0)); for i in range(1, n): var u := float(i) / n; pts.append(p.lerp(q, u) + up * sin(PI * u) * 1.2)
	pts.append(q); return pts
func add_pipe(a: Machine, b: Machine, free := false) -> Pipe:
	var e := Pipe.new(); e.a = a; e.b = b; var n0: int = world.get_child_count(); e.line = world.pipe(pipe_points(a, b), world.mats, false, 12); e.node = Node3D.new(); add_child(e.node)
	for c in world.get_children().slice(n0): c.reparent(e.node)
	if not free: pay(pipe_cost(e.line.len))
	pipes.append(e); _wire(); return e
func linked(a: Machine, b: Machine) -> bool:
	for p: Pipe in pipes: if (p.a == a and p.b == b) or (p.a == b and p.b == a): return true
	return false
func remove_belt(e: Belt):
	refund(belt_cost(e.length)); for i in e.items: give(i[0], 1, false)
	e.a.belts_out.erase(e); e.b.belts_in.erase(e); belts.erase(e); _regrow(e.grass); e.node.queue_free()
func remove_pipe(e: Pipe):
	refund(pipe_cost(e.line.len)); world.player.lines.erase(e.line); if world.player._line == e.line and world.player.state == Player.S.RIDE: world.player._let_go(Vector3.UP * 3)
	pipes.erase(e); e.node.queue_free(); _wire()
func remove(m: Machine):
	for e in m.belts_in.duplicate() + m.belts_out.duplicate(): remove_belt(e)
	for p in pipes.duplicate(): if p.a == m or p.b == m: remove_pipe(p)
	refund(KINDS[m.kind].cost); for d in [m.store, m.out]: for k in d: give(k, d[k], false)
	if m.deposit: m.deposit.used = null
	machines.erase(m); _regrow(m.grass); m.node.queue_free(); _wire()

## Groups machines that are joined by pipes. Each group shares its spark.
func _wire():
	nets = []; for m: Machine in machines: m.net = null
	for m: Machine in machines:
		if m.net != null: continue
		var net := {"m": [], "made": 0.0, "used": 0.0, "share": 0.0}; var todo := [m]; m.net = net; nets.append(net)
		while not todo.is_empty():
			var x: Machine = todo.pop_back(); net.m.append(x)
			for p: Pipe in pipes: var o: Machine = p.b if p.a == x else (p.a if p.b == x else null); if o and o.net == null: o.net = net; todo.append(o)

# ---- running
func accepts(m: Machine, k: String) -> bool:
	if m.kind == "storage": return m.total(m.store) < 400
	if FUEL.has(m.kind): return k == FUEL[m.kind][0] and m.n(m.store, k) < FUEL[m.kind][2]
	if RECIPES.has(m.kind): var r: Array = RECIPES[m.kind][m.recipe]; return k == r[0] and m.n(m.store, k) < r[1] * 4 + 4
	return false
func _wants(m: Machine) -> bool:
	# has work to do, spark aside
	if m.kind == "miner": return not m.deposit.is_empty() and m.total(m.out) < 40
	if RECIPES.has(m.kind): var r: Array = RECIPES[m.kind][m.recipe]; return m.n(m.store, r[0]) >= r[1] and m.n(m.out, r[2]) + r[3] <= 40
	return false
func _physics_process(dt):
	for net in nets:
		net.used = 0.0; net.made = 0.0
		for m: Machine in net.m: if _wants(m): net.used -= KINDS[m.kind].spark
		for m: Machine in net.m:
			if not FUEL.has(m.kind): continue
			var f: Array = FUEL[m.kind]; var burn: bool = net.used > 0 or (m.kind == "engine" and m.heat > 0 and m.heat < 1 and net.m.size() > 1)
			if burn:
				if m.fuel <= 0 and m.n(m.store, f[0]) > 0: m.store[f[0]] -= 1; m.fuel = f[1]
				m.fuel = maxf(0, m.fuel - dt)
			var lit: bool = burn and m.fuel > 0; m.heat = move_toward(m.heat, 1.0 if lit else 0.0, dt / (.4 if m.kind == "burner" else (6.0 if lit else 9.0))); net.made += KINDS[m.kind].spark * m.heat
			m.state = "Running" if lit else ("Needs %s" % ITEMS[f[0]].to_lower() if m.n(m.store, f[0]) == 0 and m.fuel <= 0 else "Ready"); _light(m, "on" if lit else ("off" if m.state.begins_with("Needs") else "wait")); m.rate = m.heat
		net.share = clampf(net.made / net.used, 0, 1) if net.used > 0 else 0.0
	for m: Machine in machines:
		if m.kind == "miner" or RECIPES.has(m.kind): _work(m, dt)
		for e: Belt in m.belts_out: _load(m, e)
	for e: Belt in belts: _run_belt(e, dt)
	if saving: _save_t += dt; if _save_t > 20: save()
func _work(m: Machine, dt):
	var wants := _wants(m); var s: float = m.net.share if wants else 0.0; m.rate = s
	if not wants: m.state = "Full" if m.total(m.out) >= 38 else ("Not on a deposit" if m.kind == "miner" else "Needs %s" % ITEMS[RECIPES[m.kind][m.recipe][0]].to_lower())
	elif s <= .01: m.state = "No spark"
	else: m.state = "Running" if s > .98 else "Low spark, %d%% speed" % int(s * 100)
	_light(m, "on" if s > .98 else ("wait" if s > .01 or (not wants and m.state != "Not on a deposit") else "off")); if s <= .01: return
	m.t += dt * s; var need: float = 1.0 if m.kind == "miner" else RECIPES[m.kind][m.recipe][4]
	if m.t >= need:
		m.t -= need
		if m.kind == "miner": m.out[m.deposit.kind] = m.n(m.out, m.deposit.kind) + 1
		else: var r: Array = RECIPES[m.kind][m.recipe]; m.store[r[0]] -= r[1]; m.out[r[2]] = m.n(m.out, r[2]) + r[3]
		if m.kind == "workshop" and world.player.global_position.distance_to(m.node.global_position) < 40: world.sfx.at("clang", socket(m), .35, .6); world.fx.chips(m.node.global_transform * Vector3(0, 1.3, .3), Vector3.UP, world.fx.spark, 4, 3.0, Vector3(.3, .9, .3))
func _light(m: Machine, s: String): if m.lamp.material_override != _lamps[s]: m.lamp.material_override = _lamps[s]
func _load(m: Machine, e: Belt):
	# put the next item on a belt when there is room
	if not e.items.is_empty() and e.items[-1][1] < GAP: return
	var d: Dictionary = m.store if m.kind == "storage" else m.out
	for k in d: if d[k] > 0: d[k] -= 1; e.items.append([k, 0.0]); return
func _run_belt(e: Belt, dt):
	var lim := e.length
	for i in e.items.size(): var it: Array = e.items[i]; it[1] = minf(it[1] + BELT_SPEED * dt, maxf(it[1], lim)); lim = it[1] - GAP
	if not e.items.is_empty() and e.items[0][1] >= e.length - .001 and accepts(e.b, e.items[0][0]): var k: String = e.items[0][0]; e.b.store[k] = e.b.n(e.b.store, k) + 1; e.items.remove_at(0)

func _process(dt):
	var n := {}; for k in _mm: n[k] = 0
	for e: Belt in belts:
		for it in e.items:
			var c: int = n[it[0]]; if c >= 500: continue
			var p := e.curve.sample_baked(it[1]); var q := e.curve.sample_baked(minf(it[1] + .15, e.length)); var o := e.curve.sample_baked(maxf(it[1] - .15, 0)); var d := q - o; var b := Basis.looking_at(d) if d.length() > .01 else Basis()
			var lift := .13
			match it[0]:
				"ore", "coal": b = b.scaled(Vector3.ONE * .24); lift = .22
				"wood", "rod": b = b * Basis(Vector3.BACK, PI / 2); lift = .16 if it[0] == "wood" else .11
				"ingot": b = b * Basis(Vector3.UP, PI / 2); lift = .14
				"plate": lift = .09
			_mm[it[0]].set_instance_transform(c, Transform3D(b, p + Vector3.UP * lift)); n[it[0]] = c + 1
	for k in _mm: _mm[k].visible_instance_count = n[k]
	for m: Machine in machines: for f in m.moving: f.call(dt, m)

# ---- using a machine by hand (F), and a line of text about it
func use(m: Machine):
	match m.kind:
		"burner", "engine":
			var k: String = FUEL[m.kind][0]; var c: int = mini(bag.get(k, 0), FUEL[m.kind][2] - m.n(m.store, k))
			if c > 0: bag[k] -= c; m.store[k] = m.n(m.store, k) + c; world.hud.feed("-%d %s" % [c, ITEMS[k].to_lower()]); world.sfx.play("wood", .5)
			else: world.hud.feed("You have no %s" % ITEMS[k].to_lower() if bag.get(k, 0) == 0 else "Already full")
		"forge": upgrade()
		_:
			var got := false
			for d in ([m.store] if m.kind == "storage" else [m.out]): for k in d: if d[k] > 0: give(k, d[k]); d[k] = 0; got = true
			if RECIPES.has(m.kind): var k: String = RECIPES[m.kind][m.recipe][0]; var c: int = mini(bag.get(k, 0), 12 - m.n(m.store, k)); if c > 0: bag[k] -= c; m.store[k] = m.n(m.store, k) + c; world.hud.feed("-%d %s" % [c, ITEMS[k].to_lower()]); got = true
			world.sfx.play("magin" if got else "empty", .4)
func next_recipe(m: Machine): if RECIPES.has(m.kind) and RECIPES[m.kind].size() > 1: m.recipe = (m.recipe + 1) % RECIPES[m.kind].size(); m.t = 0; world.sfx.play("magin", .4)
func upgrade() -> bool:
	if sword > SWORD.size() - 1: world.hud.feed("Your sword is fully upgraded"); return false
	if not has(SWORD[sword]): world.hud.feed("Not enough parts"); world.sfx.play("empty", .5); return false
	pay(SWORD[sword]); sword += 1; world.hud.toast("Sword level %d\n%s" % [sword, SWORD_TEXT[sword - 1]]); world.sfx.play("clang", .6, .8); world.sfx.play("clear", .5); return true
func cost_text(c: Dictionary) -> String:
	var a := []; for k in c: a.append(count(c[k], k))
	return ", ".join(a)
func count(n: int, k: String) -> String: return "%d %s%s" % [n, ITEMS[k].to_lower(), "s" if n != 1 and k in ["plate", "rod", "ingot"] else ""]
func _first(kind: String) -> Machine:
	for m: Machine in machines: if m.kind == kind: return m
	return null
## What to do next, until the first sword upgrade.
func next_step() -> String:
	if sword > 1: return ""
	var mi := _first("miner"); var bu := _first("burner"); if bu == null: bu = _first("engine")
	if mi == null: return "Press B and place a Miner on the orange iron deposit"
	if bu == null: return "Place a Burner near the Miner"
	if bu.total(bu.store) == 0 and bu.fuel <= 0: return "Look at the %s and press F to add %s" % [KINDS[bu.kind].name, ITEMS[FUEL[bu.kind][0]].to_lower()] if bag.get(FUEL[bu.kind][0], 0) > 0 else ("Hit trees with your sword to get wood" if bu.kind == "burner" else "The engine needs coal")
	if mi.net != bu.net: return "Join the %s to the Miner with a Spark pipe" % KINDS[bu.kind].name
	var last := mi
	for k in ["smelter", "workshop"]:
		var m := _first(k); if m == null: return "Place a %s" % KINDS[k].name
		if m.belts_in.is_empty(): return "Run a Belt from the %s to the %s" % [KINDS[last.kind].name, KINDS[k].name]
		if m.net != bu.net: return "The %s needs spark too. Run a Spark pipe to it" % KINDS[k].name
		last = m
	if _first("forge") == null: return "Place a Forge. It turns parts into sword upgrades"
	if not has(SWORD[1]): return "Collect %s. Press F on the Workshop to take them, G to change what it makes" % cost_text(SWORD[1])
	return "Press F at the Forge to upgrade your sword"
func about(m: Machine) -> Array:
	# title, lines
	var K: Dictionary = KINDS[m.kind]; var a := []; var held := []
	for d in [m.store, m.out]: for k in d: if d[k] > 0: held.append(count(d[k], k))
	if m.kind == "forge":
		if sword >= SWORD.size(): return ["Forge", ["Your sword is fully upgraded"]]
		return ["Forge", ["Next: sword level %d" % (sword + 1), SWORD_TEXT[sword], "Costs " + cost_text(SWORD[sword]), "F  Upgrade"]]
	if m.state != "": a.append(m.state)
	if RECIPES.has(m.kind): var r: Array = RECIPES[m.kind][m.recipe]; a.append("%s into %s" % [count(r[1], r[0]), count(r[3], r[2])])
	if m.net and m.kind != "storage": a.append("Spark: %d made, %d needed" % [roundi(m.net.made), roundi(m.net.used)])
	a.append("Holds " + (", ".join(held) if held else "nothing")); a.append({"burner": "F  Add wood", "engine": "F  Add coal"}.get(m.kind, "F  Take items" if m.kind in ["miner", "storage"] else "F  Swap items")); if m.kind == "workshop": a.append("G  Change recipe")
	return [K.name, a]

# ---- saving
func save():
	_save_t = 0; var d := {"v": 1, "bag": bag, "sword": sword, "m": [], "b": [], "p": []}
	for m: Machine in machines: var o: Vector3 = m.node.global_position; d.m.append({"k": m.kind, "x": o.x, "y": o.y, "z": o.z, "r": m.node.global_rotation.y, "store": m.store, "out": m.out, "rec": m.recipe, "heat": m.heat, "fuel": m.fuel})
	for e: Belt in belts: d.b.append([machines.find(e.a), machines.find(e.b), e.items])
	for e: Pipe in pipes: d.p.append([machines.find(e.a), machines.find(e.b)])
	var tmp := SAVE + ".tmp"; var f := FileAccess.open(tmp, FileAccess.WRITE); if f == null: return
	f.store_string(JSON.stringify(d)); f.close(); DirAccess.rename_absolute(tmp, SAVE) # never leaves a half-written save
func load_save() -> bool:
	if not FileAccess.file_exists(SAVE): return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE)); if not d is Dictionary or not d.has("m"): return false
	var ints := func(q) -> Dictionary:
		var o := {}
		for k in q: if ITEMS.has(k): o[k] = int(q[k])
		return o
	bag = ints.call(d.bag); sword = clampi(int(d.sword), 1, SWORD.size())
	for q in d.m: if KINDS.has(q.k): var m := place(q.k, Transform3D(Basis(Vector3.UP, q.r), Vector3(q.x, q.y, q.z)), true); m.store = ints.call(q.store); m.out = ints.call(q.out); m.recipe = int(q.rec); m.heat = q.heat; m.fuel = q.fuel
	for q in d.b: var e := add_belt(machines[int(q[0])], machines[int(q[1])], true); for i in q[2]: e.items.append([i[0], float(i[1])])
	for q in d.p: add_pipe(machines[int(q[0])], machines[int(q[1])], true)
	return true
func wipe(): for m in machines.duplicate(): remove(m)
func _notification(w): if w == NOTIFICATION_WM_CLOSE_REQUEST and saving: save()
