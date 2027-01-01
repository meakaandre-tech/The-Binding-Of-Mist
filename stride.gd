class_name Stride
## Running made from two still poses, the way David Rosen does it: one leg passing the other, and the legs reaching apart.
## Each is mirrored for the other foot, which gives four poses spread evenly round a wheel. The wheel rolls along the ground,
## so the legs go by how far you have moved and not by the clock.

const NAME := "Stride"
const FROM := "Sprint_Loop"        # the poses are single frames borrowed from this animation:
const PASS := .11                  # left foot under the body, right leg swinging through
const REACH := .36                 # off the ground, legs furthest apart
const HUNCH := .25                # how much of the sprinter's bent back to keep. 0 holds the chest, and so the gun, as level as when standing
## Ground covered by one turn of the wheel (two steps), in metres, at a run and at a sprint
const RUN := Vector2(6.0, 3.4)     # speed, metres. 3.4 is where these poses grip the ground
const SPRINT := Vector2(9.5, 4.2)  # longer, or the legs would blur. The feet slip a little until they are planted in step 9

static func length(speed: float) -> float: return remap(clampf(speed, RUN.x, SPRINT.x), RUN.x, SPRINT.x, RUN.y, SPRINT.y)

## Puts the four poses into an animation one second long, one second being one turn. Cubic, so nothing changes speed suddenly.
static func build(sk: Skeleton3D, lib: AnimationLibrary) -> Animation:
	var src := lib.get_animation(FROM); var a := Animation.new(); a.length = 1.0; a.loop_mode = Animation.LOOP_LINEAR
	var one := Gear.fk(sk, FROM, PASS * src.length); var two := Gear.fk(sk, FROM, REACH * src.length); var keys := [one, two, _mirror(sk, one), _mirror(sk, two)]
	var hips := sk.find_bone("pelvis"); var calm: Quaternion = Gear.fk(sk, "Idle_Loop", 0.0)[hips].basis.orthonormalized().get_rotation_quaternion()
	for k in keys: k[hips].basis = Basis(calm.slerp(k[hips].basis.orthonormalized().get_rotation_quaternion(), HUNCH)) # the back follows the hips, the legs still point where they did
	for b in sk.get_bone_count():
		var path := NodePath("Skeleton3D:" + sk.get_bone_name(b)); if src.find_track(path, Animation.TYPE_ROTATION_3D) < 0: continue
		var r := a.add_track(Animation.TYPE_ROTATION_3D); a.track_set_path(r, path); a.track_set_interpolation_type(r, Animation.INTERPOLATION_CUBIC); var up := sk.get_bone_parent(b); var last := Quaternion.IDENTITY
		for i in 4:
			var q: Quaternion = ((keys[i][up].basis.orthonormalized().inverse() if up >= 0 else Basis()) * keys[i][b].basis.orthonormalized()).get_rotation_quaternion(); if i > 0 and q.dot(last) < 0: q = -q
			last = q; a.rotation_track_insert_key(r, i * .25, q)
		if sk.get_bone_name(b) != "pelvis": continue
		var p := a.add_track(Animation.TYPE_POSITION_3D); a.track_set_path(p, path); a.track_set_interpolation_type(p, Animation.INTERPOLATION_CUBIC)
		for i in 4: a.position_track_insert_key(p, i * .25, keys[i][up].affine_inverse() * keys[i][b].origin if up >= 0 else keys[i][b].origin)
	return a

## The same pose seen in a mirror: what the left side did, the right side does.
static func _mirror(sk: Skeleton3D, P: Array) -> Array:
	var o := P.duplicate()
	for b in P.size():
		var n := sk.get_bone_name(b); var m := sk.find_bone(n.trim_suffix("_l") + "_r" if n.ends_with("_l") else n.trim_suffix("_r") + "_l" if n.ends_with("_r") else n)
		var turn: Quaternion = (P[b].basis.orthonormalized() * sk.get_bone_global_rest(b).basis.orthonormalized().inverse()).get_rotation_quaternion()
		o[m] = Transform3D(Basis(Quaternion(turn.x, -turn.y, -turn.z, turn.w)) * sk.get_bone_global_rest(m).basis.orthonormalized(), P[b].origin * Vector3(-1, 1, 1))
	return o
