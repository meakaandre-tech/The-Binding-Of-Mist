class_name Payload extends Node3D
## The bigger things guns fire: rockets, grenades, sticky bombs, saw blades and arrows.
const SPEED := {"missile": 34.0, "grenade": 27.0, "sticky": 25.0, "saw": 44.0, "arrow": 78.0}
const FALL := {"missile": 0.0, "grenade": 15.0, "sticky": 15.0, "saw": 2.5, "arrow": 8.0}
const MOST_STUCK := 8            # the oldest one goes off when there are more
var world
var what := "missile"
var vel := Vector3.ZERO
var mine := true                 # only your own do damage. Everyone else's are just shown
var dmg := 100.0
var blast := 3.5
var far := 80.0
var fx := {}
var whose                        # the player who fired it
var stuck := false
var _on                          # the enemy a bomb hangs on
var _at := Vector3.ZERO          # and where on it
var _t := 0.0
var _gone := 0.0
var _bounced := 0
var _cut := []                   # who this blade has cut since it last bounced
var _m: Node3D
var _lamp: MeshInstance3D
var _done := false
static var _mats := {}

static func fire(w, k: String, from: Vector3, v: Vector3, by) -> Payload:
	var p := Payload.new(); p.world = w; p.what = k; p.vel = v; p.whose = by; w.add_child(p); p.global_position = from; return p
static func mat(k: String, c: Color, glow := false) -> StandardMaterial3D:
	if not _mats.has(k):
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = .45; m.metallic = .35 if not glow else 0.0
		if glow: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mats[k] = m
	return _mats[k]
func _ready():
	add_to_group("payload"); if DisplayServer.get_name() == "headless": return
	_m = Node3D.new(); add_child(_m); var steel := mat("steel", Color(.20, .22, .28)); var brass := mat("brass", Color(.86, .50, .24))
	match what: # all of them point along y
		"missile": _piece(Kit.cyl(.055, .34, .012, 12), steel); _piece(Kit.lathe([[.0, -.02], [.056, -.02], [.050, .05], [.028, .11], [.0, .14]], 12), brass, Vector3(0, .17, 0)); for i in 3: _piece(Kit.rbox(Vector3(.012, .11, .085), .004), brass, Vector3.ZERO).transform = Transform3D(Basis(Vector3.UP, TAU * i / 3), Vector3.ZERO) * Transform3D(Basis(), Vector3(0, -.13, .07))
		"grenade": _piece(Kit.cyl(.062, .14, .028, 12), steel); _piece(Kit.cyl(.067, .035, .008, 12), brass)
		"sticky":
			_piece(Kit.cyl(.085, .10, .035, 14), steel); _piece(Kit.cyl(.090, .026, .008, 14), brass); _lamp = _piece(Kit.cyl(.030, .03, .010, 10), mat("lamp", Color(2.4, .45, .30), true), Vector3(0, .055, 0))
			for i in 6: var a := TAU * i / 6; _piece(Kit.cyl(.012, .06, .005, 6), steel, Vector3(cos(a) * .085, -.03, sin(a) * .085))
		"arrow": _piece(Arsenal.mesh("Piercing_Arrow"), world.mats.weapon)
		"saw": _piece(world.shared("saw", _blade), steel); _piece(Kit.cyl(.045, .03, .008, 12), brass)
func _piece(m: Mesh, mt: Material, at := Vector3.ZERO) -> MeshInstance3D: var i := MeshInstance3D.new(); i.mesh = m; i.material_override = mt; i.position = at; _m.add_child(i); return i
static func _blade() -> Mesh:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 14
	for k in n:
		var a := TAU * k / n; var b := TAU * (k + 1) / n; var A := Vector3(cos(a), 0, sin(a)); var B := Vector3(cos(b), 0, sin(b)); var tip := A * .24
		for y in [.007, -.007]:
			for v in ([Vector3.ZERO, B * .18, A * .18, A * .18, B * .18, tip] if y > 0 else [Vector3.ZERO, A * .18, B * .18, A * .18, tip, B * .18]): s.set_normal(Vector3(0, signf(y), 0)); s.add_vertex(v + Vector3(0, y if v != tip else 0.0, 0))
	return s.commit()

func _physics_process(dt):
	_t += dt; if _done: return
	if stuck:
		if what == "arrow": if _t > 5: _end()
		if what == "arrow": return
		if _on != null:
			if is_instance_valid(_on) and not _on.dead: global_position = _on.global_position + Basis(Vector3.UP, _on._yaw) * _at
			else: _on = null; stuck = false; vel = Vector3.ZERO # it fell apart, so the bomb drops
		if _lamp: _lamp.visible = fmod(_t, .5) < .28
		if _t > 25: boom()
		return
	vel.y -= FALL[what] * dt
	if what == "missile": _steer(dt)
	var a := global_position; var b: Vector3 = a + vel * dt; var h := Bullet.meets(world, a, b, _cut); _gone += a.distance_to(b)
	if h.is_empty(): global_position = b
	elif h.has("enemy"): global_position = h.at; _touch(h.enemy, h.head)
	else: _wall(h.wall)
	if _done: return
	if what == "grenade" and _t > 2.0 or what == "missile" and _gone > far: boom(); return
	if what == "saw" and (_t > 3.5 or _gone > far) or _t > 30: _end(); return
	if _m and not stuck:
		if what == "arrow": _m.basis = Kit.X(Vector3.ZERO, vel).basis
		elif what == "missile":
			_m.basis = Kit.X(Vector3.ZERO, vel).basis
			if _gone > 3.0 and Engine.get_physics_frames() % 4 == 0: world.fx.flame(a - vel.normalized() * .3, -vel * .05, .45); world.fx.puff(a - vel.normalized() * .7, 1, .8, .4)
		elif what == "saw": _m.basis = Kit.X(Vector3.ZERO, vel.cross(Vector3.UP).cross(vel).normalized() if vel.cross(Vector3.UP).length() > .01 else Vector3.RIGHT).basis * Basis(Vector3.UP, _t * 40)
		else: _m.rotate_x(dt * 9); _m.rotate_z(dt * 5)
func _steer(dt: float): # a little help: it bends towards whoever is nearly straight ahead
	vel = vel.normalized() * minf(vel.length() + 60 * dt, 62); var f := vel.normalized(); var best := .92; var to := Vector3.ZERO
	for g in get_tree().get_nodes_in_group("enemy"): var d: Vector3 = g.centre() - global_position; if not g.dead and d.length() < 40 and d.normalized().dot(f) > best: best = d.normalized().dot(f); to = d.normalized()
	if to != Vector3.ZERO and _t > .08: vel = f.slerp(to, clampf(2.6 * dt, 0, 1)).normalized() * vel.length()
func _touch(g, head := false):
	match what:
		"missile", "grenade": boom(g)
		"sticky": stuck = true; _on = g; _t = 0; _at = Basis(Vector3.UP, g._yaw).inverse() * (global_position - g.global_position); world.sfx.at("thunk", global_position, .8)
		"arrow":
			_cut.append(g); if mine: world.weapons.land(g, dmg * world.weapons.worth(g, fx) * (Weapons.HEAD * (1 + fx.get("dead", 0.0)) if head else 1.0), vel.normalized() * 9 + Vector3.UP * 2, global_position, fx, true); world.hud.mark(head)
			world.fx.chips(global_position, -vel.normalized(), world.mats.bone, 7, 5); world.sfx.at("thock", global_position, .8); if _cut.size() > int(fx.get("lance", 0)): _end()
			else: global_position += vel.normalized() * .05
		"saw":
			_cut.append(g); global_position += vel.normalized() * .05; if mine: world.weapons.land(g, dmg * world.weapons.worth(g, fx), vel.normalized() * 5 + Vector3.UP, global_position, fx); world.hud.mark(false)
			world.fx.chips(global_position, Vector3.UP, world.mats.bone, 6, 5); world.sfx.at("saw", global_position, .7)
func _wall(h: Dictionary):
	global_position = h.position + h.normal * .07
	match what:
		"missile": boom()
		"grenade": vel = vel.bounce(h.normal) * .45; if vel.length() > 1.5: world.sfx.at("thunk", global_position, .5, 1.3)
		"sticky": stuck = true; _t = 0; world.sfx.at("thunk", global_position, .8); if _m: _m.basis = Kit.X(Vector3.ZERO, h.normal).basis
		"arrow":
			world.impact(h, 3, 3.0); if _bounced < int(fx.get("bounce", 0)): _bounced += 1; vel = vel.bounce(h.normal); _cut.clear()
			else: stuck = true; _t = 0; global_position = h.position - vel.normalized() * .25; remove_from_group("payload")
		"saw":
			_bounced += 1; world.impact(h, 3, 3.0); world.sfx.at("saw", global_position, .6, 1.2); _cut.clear(); if _bounced > 4 + int(fx.get("bounce", 0)) * 2: _end(); return
			vel = vel.bounce(h.normal)
## Blows up. on: who it touched, who always gets all of it.
func boom(on = null):
	if _done: return
	var at := global_position; world.fx.explode(at, blast); world.sfx.at("boom", at, 1.0, .95)
	if mine:
		var got := false
		for g in get_tree().get_nodes_in_group("enemy"):
			if g.dead: continue
			var d: Vector3 = g.centre() - at; var L := maxf(0, d.length() - .4); if L > blast or g != on and g != _on and not world.weapons._see(at + Vector3.UP * .1, g.centre()): continue
			var k := 1.0 if g == on or g == _on else lerpf(1.0, .45, L / blast); world.weapons.land(g, dmg * k * world.weapons.worth(g, fx), d.normalized() * 11 * k + Vector3.UP * 5, g.centre(), fx, true); got = true
		if got: world.hud.mark(true)
		var p: Player = world.player; var e: Vector3 = p.global_position + Vector3.UP * .9 - at; var near := e.length() # your own blast throws you but never hurts
		if near < blast + .6 and not p.dead and p.state not in [Player.S.RIDE, Player.S.CLIMB]: p.velocity += (e.normalized() + Vector3.UP * .35).normalized() * lerpf(15.5, 7.0, near / (blast + .6))
		world.weapons.shake(.030 * clampf(1 - near / 22, 0, 1))
	_end()
func _end(): _done = true; remove_from_group("payload"); queue_free()
