class_name Shot extends Node3D
## Arrows, bolts, thrown hatchets and hexes. Hit any of them with the sword to send it back.
var world
var what := 0                   # see Arsenal.SHOTS
var from                        # who sent it
var vel := Vector3.ZERO
var friendly := false
var rid := -1
var mine := true                # only the player who batted it decides what it hits
var _t := 0.0
var _stuck := 0.0
var _m: MeshInstance3D
func _ready():
	add_to_group("shot"); _m = MeshInstance3D.new(); add_child(_m); var n: String = Arsenal.SHOTS[what].mesh
	if n != "": _m.mesh = Arsenal.mesh(n); _m.material_override = world.mats.weapon
	else: var s := SphereMesh.new(); s.radius = .20; s.height = .40; s.radial_segments = 16; s.rings = 8; _m.mesh = s; _m.material_override = world.mats.hex; var l := OmniLight3D.new(); l.light_color = Color(1, .25, .55); l.light_energy = 2.2; l.omni_range = 5; add_child(l)
func bat(f: Vector3):
	friendly = true; mine = true; _t = 0; vel = f * 32; if is_instance_valid(from) and not from.dead: vel = (from.centre() - global_position).normalized() * 32 + Vector3.UP * .8
	world.sfx.at("clang", global_position, .9, .9); world.net.tell_bat(self)
func _physics_process(dt):
	_t += dt; var K: Dictionary = Arsenal.SHOTS[what]
	if _stuck > 0: _stuck -= dt; if _stuck <= 0: queue_free()
	if _stuck > 0: return
	var a := global_position; if friendly: vel.y -= 2.0 * dt
	else: vel.y -= K.fall * dt
	if what == 3 and not friendly: # hexes bend towards you, but slower than you can turn
		var w: Vector3 = world.nearest_player(a).global_position + Vector3.UP * 1.1 - a; if w.length() > 1.5 and _t < 3.2: vel = vel.normalized().slerp(w.normalized(), clampf(1.5 * dt, 0, 1)).normalized() * K.speed
	var b: Vector3 = a + vel * dt; var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)); global_position = b
	if what == 2: _m.basis = Basis(Vector3.UP, atan2(-vel.x, -vel.z)) * Basis(Vector3.RIGHT, -_t * 17) * Basis(Vector3.UP, PI / 2)
	elif what < 2 and vel.length() > .1: _m.basis = Kit.X(Vector3.ZERO, vel).basis
	if friendly:
		for g in get_tree().get_nodes_in_group("enemy"): if not g.dead and Geometry3D.get_closest_point_to_segment(g.centre(), a, b).distance_to(g.centre()) < 1.0:
			if not mine: _break(); return
			g.hit(70, vel.normalized() * 11 + Vector3.UP * 3, true); world.hud.mark(true); _break(); return
	else:
		var q: Vector3 = world.player.global_position; for y in [.45, 1.1, 1.6]: if not world.player.dead and Geometry3D.get_closest_point_to_segment(q + Vector3.UP * y, a, b).distance_to(q + Vector3.UP * y) < (.50 if what == 3 else .38): world.player.hurt(K.dmg, a - vel.normalized() * 3); _break(); return
	if not h.is_empty():
		if what < 3: _stuck = 4.0; remove_from_group("shot"); global_position = h.position - vel.normalized() * (.30 if what < 2 else .12); world.sfx.at("thock", h.position, .5)
		else: _break()
	elif _t > (5.0 if what == 3 else 4.0): _break()
func _break():
	if what == 3: world.fx.puff(global_position, 5, .6, 2.5); world.sfx.at("pop", global_position, .6, .8)
	else: world.fx.chips(global_position, Vector3.UP, world.mats.wood, 5, 4); world.sfx.at("thock", global_position, .6)
	queue_free()
