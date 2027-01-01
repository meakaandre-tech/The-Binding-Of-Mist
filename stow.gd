class_name Stow extends Node3D
## The weapon you are not holding: the gun lies across your back, the sword hangs at your left hip and swings. And whatever you held when you died.

const BACK := Vector3(0, 1.22, -.172)            # the middle of your back, standing with your arms out. +X is your left, +Z is ahead
const DOWN := Vector3(.50, -.866, 0)             # the way the gun's muzzle points
const HIP := Vector3(.235, 1.0, .10)             # the sword's handle
const BLADE := Vector3(.10, -.60, -.79)
const LONG := 1.36                               # from the handle to the tip
const CLEAR := .06                               # the tip stays this far off the ground
const LIES := 8.0                                # seconds until something dropped is gone
const MOST := 12

var gun: Node3D
var sword: Node3D
var _sk: Skeleton3D
var _place: Transform3D
var _tip := Spring.new(11, .32)                  # the end of the sword, seen from the body
var _new := true

func setup(sk: Skeleton3D, g: Node3D, s: Node3D):
	_sk = sk; sk.add_child(self); gun = g.duplicate(); sword = s.duplicate(); add_child(gun); add_child(sword); gun.visible = false; sword.visible = false
	# the gun lies on its flattest side
	var b := box(gun); var out := Vector3(0, 0, -1); var z := -DOWN; var thin := b.size.x <= b.size.y; var x := -out if thin else z.cross(out).normalized() * -1; var B := Basis(x, z.cross(x), z)
	_place = Transform3D(B, BACK + out * (b.size.x if thin else b.size.y) * .5 - B * b.get_center())

## gun_held: what is in your hands. Called after the body has its pose.
func update(dt: float, gun_held: bool):
	gun.visible = not gun_held; sword.visible = gun_held
	if gun.visible: gun.transform = _moved("spine_03") * _place
	if not sword.visible: _new = true; return
	var P := _moved("pelvis"); var o := P * HIP; var left := Vector3(P.basis.x.x, 0, P.basis.x.z).normalized(); var to := (Basis(left, Vector3.UP, left.cross(Vector3.UP)) * BLADE).normalized() # it hangs by its weight, whichever way your hips tip
	if _new: _tip.at = to; _tip.vel = Vector3.ZERO; _new = false
	var d := _tip.step(to, dt).normalized()
	# the tip never goes into the ground
	var W := _sk.global_transform; var end := W * (o + d * LONG); var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(end + Vector3.UP * 1.0, end + Vector3.DOWN * .5, 1)); var low: float = (W.affine_inverse() * (h.position as Vector3)).y + CLEAR if not h.is_empty() else -INF
	if o.y + d.y * LONG < low: var y := clampf((low - o.y) / LONG, -.98, .6); var flat := Vector3(d.x, 0, d.z).normalized() * sqrt(1 - y * y); d = Vector3(flat.x, y, flat.z); _tip.at = d; _tip.vel.y = maxf(_tip.vel.y, 0)
	var side := left; side = (side - d * side.dot(d)).normalized(); sword.transform = Transform3D(Basis(d.cross(side), d, side), o)

## Where the weapon hangs that you are taking now.
func hangs(gun_: bool) -> Transform3D: return _moved("spine_03") * _place if gun_ else sword.transform
## How a bone has moved since you stood with your arms out.
func _moved(n: String) -> Transform3D: var b := _sk.find_bone(n); return (_sk.get_bone_global_pose(b) * _sk.get_bone_global_rest(b).affine_inverse()).orthonormalized()

static func box(n: Node3D) -> AABB:
	var o := AABB(); var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D(); var q: Node3D = m; while q != n: t = q.transform * t; q = q.get_parent()
		var b: AABB = t * m.get_aabb(); o = b if first else o.merge(b); first = false
	return o

## Lets go of it: from here on it is a thing that falls and bounces. Nobody trips over it, and it hits nothing but the land.
static func drop(world, held: Node3D, v: Vector3):
	var old: Array = world.get_tree().get_nodes_in_group("dropped"); if old.size() >= MOST: old[0].queue_free()
	var n: Node3D = held.duplicate(); var b := box(n); var r := RigidBody3D.new(); r.add_to_group("dropped"); r.collision_layer = 0; r.collision_mask = 1; r.mass = 3; r.continuous_cd = true; r.angular_damp = .6
	var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = b.size.max(Vector3.ONE * .04) * Vector3(.8, .9, 1) ; c.shape = s; c.position = b.get_center(); r.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM; r.center_of_mass = b.get_center()
	var stuff := PhysicsMaterial.new(); stuff.bounce = .25; stuff.friction = .8; r.physics_material_override = stuff; r.add_child(n); n.transform = Transform3D(); n.visible = true; r.add_child(c); world.add_child(r); r.global_transform = held.global_transform.orthonormalized()
	r.linear_velocity = Vector3(v.x, 0, v.z).limit_length(9) * .7 + Vector3(randf_range(-.8, .8), clampf(v.y, -9, .6) + .5, randf_range(-.8, .8)); r.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-3, 3), randf_range(-5, 5))
	r.contact_monitor = true; r.max_contacts_reported = 1; r.body_entered.connect(func(_b): if r.linear_velocity.length() > 1.0: world.sfx.at("clang", r.global_position, clampf(r.linear_velocity.length() * .07, .1, .45), .9))
	var t := r.create_tween(); t.tween_interval(LIES); t.tween_property(n, "scale", Vector3.ONE * .01, .25); t.tween_callback(r.queue_free)
