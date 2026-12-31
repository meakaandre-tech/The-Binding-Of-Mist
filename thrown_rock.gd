class_name ThrownRock extends Node3D
## A lobbed rock. Hit it with the sword to send it back.
const GRAV := 16.0
var world
var owner_goblin
var vel := Vector3.ZERO
var friendly := false
var rid := -1
var mine := true                # only the player who batted it decides what it hits
var _t := 0.0
func _ready():
	add_to_group("rock"); var m := MeshInstance3D.new(); m.mesh = world.shared("rock", func(): return world._rock(77, 10, 40.0, .85, 8)); m.material_override = world.mats.rock; m.scale = Vector3.ONE * .20; add_child(m)
func bat(f: Vector3):
	friendly = true; mine = true; _t = 0; vel = f * 30; if is_instance_valid(owner_goblin) and not owner_goblin.dead: vel = (owner_goblin.centre() - global_position).normalized() * 30 + Vector3.UP * 1.5
	world.sfx.at("clang", global_position, .9, .8); world.net.tell_bat(self)
func _physics_process(dt):
	_t += dt; var a := global_position; vel.y -= (GRAV if not friendly else 4.0) * dt; var b: Vector3 = a + vel * dt; rotate_x(8 * dt); rotate_y(5 * dt)
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)); global_position = b
	if friendly:
		for g in get_tree().get_nodes_in_group("enemy"): if not g.dead and g.centre().distance_to(b) < 1.0:
			if not mine: _break(); return
			g.hit(70, vel.normalized() * 11 + Vector3.UP * 3, true); world.hud.mark(true); _break(); return
	elif world.player.global_position.distance_to(b - Vector3.UP * .9) < .85: world.player.hurt(14, a - vel.normalized() * 3); _break(); return
	if not h.is_empty() or _t > 6: _break()
func _break(): world.fx.chips(global_position, Vector3.UP, world.mats.rock, 8, 4); world.sfx.at("thud", global_position, .6, 1.3); queue_free()
