class_name Builder extends Node3D
## Build mode: B to open, number keys or scroll to choose, left click to place, R to turn, X to remove. Also F and G on machines.
const SLOTS := ["miner", "belt", "smelter", "workshop", "storage", "burner", "engine", "pipe", "forge"]
const NAMES := {"belt": "Belt", "pipe": "Spark pipe"}
const DOES := {"belt": "Click one machine, then another. Carries 60 a minute.", "pipe": "Click one machine, then another. Carries spark, and you can ride it."}
const RANGE := 14.0
var world
var fac: Factory
var player: Player
var on := false
var slot := 0
var turn := 0
var start: Factory.Machine       # first machine picked for a belt or pipe
var hint := ""                  # why it can't go here, or what to do next
var good := false
var looking: Factory.Machine     # machine under the crosshair
var _ghost: Node3D
var _ghost_kind := ""
var _line: MeshInstance3D
var _ok: StandardMaterial3D
var _bad: StandardMaterial3D
var _at := Transform3D()
var _swap_t := 0.0

func setup():
	for q in [[true, Color(.25, 1, .85, .42)], [false, Color(1, .25, .25, .42)]]:
		var m := StandardMaterial3D.new(); m.albedo_color = q[1]; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.emission_enabled = true; m.emission = Color(q[1], 1) * .5; m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if q[0]: _ok = m
		else: _bad = m
	_line = MeshInstance3D.new(); _line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_line)

func _ray(r := RANGE) -> Dictionary:
	var o: Vector3 = player.cam.global_position; var h := {}
	for nudge in [0.0, .002, -.003]: # a ray exactly along the seam between two ground triangles can slip through, so try again beside it
		h = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + (-player.cam.global_basis.z + player.cam.global_basis.x * nudge + player.cam.global_basis.y * nudge) * r, 1))
		if not h.is_empty(): return h
	return h
func kind() -> String: return SLOTS[slot]
func set_on(v: bool):
	if v and world.net.mode != Net.OFF: world.hud.toast("No building online"); return
	on = v; start = null; _clear(); world.sfx.play("magout" if v else "cloth", .35)
func pick(i: int): slot = posmod(i, SLOTS.size()); start = null; _clear(); world.sfx.play("hit", .12, .6)
func _clear():
	if _ghost: _ghost.queue_free(); _ghost = null
	_ghost_kind = ""; _line.mesh = null

func _physics_process(_dt):
	if player.dead:
		if on: set_on(false)
		return
	if Input.is_action_just_pressed("build"): set_on(not on)
	var h := _ray(); looking = h.collider.get_meta("machine") if not h.is_empty() and h.collider.has_meta("machine") else null
	if looking and not on and player.cam.global_position.distance_to(h.position) > 6.0: looking = null
	if looking and Input.is_action_just_pressed("use"): fac.use(looking)
	if looking and Input.is_action_just_pressed("recipe"): fac.next_recipe(looking)
	if not on: return
	for i in 9: if Input.is_action_just_pressed("slot%d" % (i + 1)): pick(i)
	if Input.is_action_just_pressed("slot_next"): pick(slot + 1)
	if Input.is_action_just_pressed("slot_prev"): pick(slot - 1)
	if Input.is_action_just_pressed("reload"): turn = (turn + 1) % 8
	if Input.is_action_just_pressed("aim"):
		if start: start = null; _clear()
		else: set_on(false); return
	if Input.is_action_just_pressed("remove"): _remove(h)
	if kind() in NAMES: _link(h)
	else: _building(h)

func _remove(h: Dictionary):
	if h.is_empty(): return
	var m = h.collider.get_meta("machine") if h.collider.has_meta("machine") else null; var e = h.collider.get_meta("belt") if h.collider.has_meta("belt") else null
	if m: fac.remove(m)
	elif e: fac.remove_belt(e)
	else: # pipes have no body, so take the nearest one to where you are looking
		var best = null; var bd := 1.6
		for p: Factory.Pipe in fac.pipes: var q: Vector3 = p.line.curve.get_closest_point(h.position); if q.distance_to(h.position) < bd: bd = q.distance_to(h.position); best = p
		if best == null: hint = "Nothing to remove there"; return
		fac.remove_pipe(best)
	start = null; world.sfx.play("clang", .4, .7); world.fx.puff(h.position, 8, 1.4, 3)

## Where a building would go, and whether it fits.
func spot(k: String, p: Vector3, yaw: float) -> Array: # [transform, problem]
	var S: Vector3 = Factory.KINDS[k].size
	if k == "miner":
		for d in fac.deposits: if Vector2(d.pos.x - p.x, d.pos.z - p.z).length() < 4.0: p = d.pos
	else: p.x = snappedf(p.x, .5); p.z = snappedf(p.z, .5)
	var b := Basis(Vector3.UP, yaw); var hi := -INF; var lo := INF
	for x in [-.5, 0.0, .5]: for z in [-.5, 0.0, .5]: var q := p + b * Vector3(x * S.x, 0, z * S.z); var y: float = world.hgt(q.x, q.z); hi = maxf(hi, y); lo = minf(lo, y)
	p.y = hi + .02; var at := Transform3D(b, p)
	if k == "miner":
		var d0 = null
		for d in fac.deposits: if Vector2(d.pos.x - p.x, d.pos.z - p.z).length() < .1: d0 = d
		if d0 == null: return [at, "Needs an iron or coal deposit"]
		if d0.used: return [at, "This deposit already has a miner"]
	if hi - lo > 2.2: return [at, "Too steep"]
	var me: Vector3 = at.affine_inverse() * player.global_position; if absf(me.x) < S.x * .5 + .5 and absf(me.z) < S.z * .5 + .5 and me.y < S.y + .2 and me.y > -4: return [at, "You are in the way"]
	var s := BoxShape3D.new(); s.size = Vector3(S.x - .1, S.y - 1.0, S.z - .1); var q := PhysicsShapeQueryParameters3D.new(); q.shape = s; q.transform = at * Transform3D(Basis(), Vector3(0, S.y * .5 + .35, 0)); q.collision_mask = 1 | 4
	for r in get_world_3d().direct_space_state.intersect_shape(q, 8):
		if r.collider == player: return [at, "You are in the way"]
		if r.collider.get_meta("made_of", "") != "ground": return [at, "Something is in the way"]
	return [at, ""]

func _building(h: Dictionary):
	var k := kind(); var K: Dictionary = Factory.KINDS[k]; good = false; _line.mesh = null
	if _ghost_kind != k: _clear(); _ghost_kind = k; _ghost = Node3D.new(); add_child(_ghost); Shapes.build(k, _ghost, world)
	_ghost.visible = not h.is_empty(); if h.is_empty(): hint = "Look at the ground"; return
	var yaw: float = snappedf(player.rotation.y, PI / 4) + turn * PI / 4; var s := spot(k, h.position, yaw); _at = s[0]; hint = s[1]; if hint == "" and not fac.has(K.cost): hint = "Not enough parts"
	good = hint == ""; _ghost.global_transform = _at; _paint(_ghost, _ok if good else _bad)
	if Input.is_action_just_pressed("attack"):
		if good: fac.place(k, _at); world.sfx.play("clang", .5, .55); world.sfx.play("thud", .6, .7); world.fx.ring(_at.origin + Vector3.UP * .2, 14)
		else: world.sfx.play("empty", .5)
func _paint(n: Node, m: Material):
	for c in n.get_children():
		if c is MeshInstance3D: c.material_override = m; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_paint(c, m)

## "" if a belt or pipe can join these two, otherwise the reason.
func link_problem(a: Factory.Machine, b: Factory.Machine) -> String:
	if a == b: return "Pick a different machine"
	if kind() == "belt":
		if not fac.free_port(a, true): return "%s has no free exit" % Factory.KINDS[a.kind].name
		if not fac.free_port(b, false): return "%s has no free entrance" % Factory.KINDS[b.kind].name
		var c := fac.link_curve(a, b); if c.get_baked_length() > Factory.BELT_MAX: return "Too far for one belt"
		if fac.port(a, true).distance_to(fac.port(b, false)) < 1.0: return "Too close together"
		return "" if fac.has(Factory.belt_cost(c.get_baked_length())) else "Not enough plates"
	if fac.linked(a, b): return "Already joined"
	for m in [a, b]: if m.kind in ["storage", "forge"]: return "%s doesn't use spark" % Factory.KINDS[m.kind].name
	var d := fac.socket(a).distance_to(fac.socket(b)); if d > Factory.PIPE_MAX: return "Too far for one pipe"
	return "" if fac.has(Factory.pipe_cost(d)) else "Not enough rods"
func _link(h: Dictionary):
	var belt := kind() == "belt"; good = false; if _ghost: _clear()
	var click := Input.is_action_just_pressed("attack"); var m := looking
	if start != null and not fac.machines.has(start): start = null
	if start == null:
		_line.mesh = null; hint = ("Click the machine the belt leaves" if belt else "Click the first machine")
		if m:
			if belt and not fac.free_port(m, true): hint = "%s has no free exit" % Factory.KINDS[m.kind].name
			elif not belt and m.kind in ["storage", "forge"]: hint = "%s doesn't use spark" % Factory.KINDS[m.kind].name
			else: good = true; if click: start = m; world.sfx.play("magin", .4)
		if click and not good: world.sfx.play("empty", .4)
		return
	hint = "Now click the machine it goes to"; var c: Curve3D
	if m and m != start:
		var why := link_problem(start, m); good = why == ""; if why != "": hint = why
		if belt: c = fac.link_curve(start, m)
		if click:
			if good:
				if belt: fac.add_belt(start, m)
				else: fac.add_pipe(start, m)
				world.sfx.play("magin", .6); start = null; _line.mesh = null; return
			world.sfx.play("empty", .4)
	var to: Vector3 = h.position + Vector3.UP if not h.is_empty() else player.cam.global_position - player.cam.global_basis.z * 8
	if belt:
		if c == null: var f: Vector3 = to - fac.port(start, true); f.y = 0; c = fac.belt_curve(fac.port(start, true), start.node.global_basis.z, to, -(f.normalized() if f.length() > .1 else Vector3.FORWARD))
		_line.mesh = Shapes.ribbon(c, .55, .06)
	else:
		var e := fac.socket(m) if m and m != start else to; var s := fac.socket(start); if s.distance_to(e) > .5: _line.mesh = Kit.tube([s, s.lerp(e, .5) + Vector3.UP * minf(1.4, s.distance_to(e) * .12), e], .2, 8)
	_line.material_override = _ok if good or not m else _bad
