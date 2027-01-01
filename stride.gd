class_name Stride
## Standing and running upright. Running made from two still poses, the way David Rosen does it: one leg passing the other, and the legs reaching apart.
## Each is mirrored for the other foot, which gives four poses spread evenly round a wheel. The wheel rolls along the ground,
## so the legs go by how far you have moved and not by the clock.

const NAME := "Stride"
const STILL := "Stand_Loop"
const FROM := "Sprint_Loop"        # the poses are single frames borrowed from this animation:
const PASS := .11                  # left foot under the body, right leg swinging through
const REACH := .36                 # off the ground, legs furthest apart
## How high the hips are: in the two running poses, and standing. Straight legs put them at .96
const TALL := Vector2(.895, .945)
const STAND := .925
const FEET := Vector2(.72, .5)     # how far apart the feet are when standing, sideways and front to back, against the library's wide stance
const HUNCH := .25                # how much of the sprinter's bent back to keep. 0 holds the chest, and so the gun, as level as when standing
## Ground covered by one turn of the wheel (two steps), in metres, at a run and at a sprint
const RUN := Vector2(6.0, 3.5)     # speed, metres. 3.5 is where these poses grip the ground
const SPRINT := Vector2(9.5, 4.2)  # longer, or the legs would blur. The feet slip a little until they are planted in step 9

static func length(speed: float) -> float: return remap(clampf(speed, RUN.x, SPRINT.x), RUN.x, SPRINT.x, RUN.y, SPRINT.y)

## Puts the four poses into an animation one second long, one second being one turn. Cubic, so nothing changes speed suddenly.
static func build(sk: Skeleton3D, lib: AnimationLibrary) -> Animation:
	var src := lib.get_animation(FROM); var one := Gear.fk(sk, FROM, PASS * src.length); var two := Gear.fk(sk, FROM, REACH * src.length)
	var hips := sk.find_bone("pelvis"); var calm: Quaternion = Gear.fk(sk, "Idle_Loop", 0.0)[hips].basis.orthonormalized().get_rotation_quaternion()
	for k in [one, two]: _hips(sk, k, calm.slerp(k[hips].basis.orthonormalized().get_rotation_quaternion(), HUNCH))
	var down: Vector3 = one[sk.find_bone("foot_l")].origin; _raise(one, TALL.x - one[hips].origin.y); _raise(two, TALL.y - two[hips].origin.y); _leg(sk, one, "l", down)
	return _keys(sk, [one, two, _mirror(sk, one), _mirror(sk, two)], 1.0, src)

## Standing still: the library's idle, but on nearly straight legs with the feet closer together.
static func stand(sk: Skeleton3D, lib: AnimationLibrary) -> Animation:
	var src := lib.get_animation("Idle_Loop"); var all := []; var hips := sk.find_bone("pelvis"); var first := Gear.fk(sk, "Idle_Loop", 0.0)
	for i in 8:
		var k := Gear.fk(sk, "Idle_Loop", src.length * i / 8); _raise(k, STAND - first[hips].origin.y)
		for s in ["l", "r"]: var at: Vector3 = first[sk.find_bone("foot_" + s)].origin; var mid: float = k[hips].origin.z; at.z = mid + (at.z - mid) * FEET.y; at.x = k[hips].origin.x + (at.x - k[hips].origin.x) * FEET.x; at.y = .05; _leg(sk, k, s, at)
		all.append(k)
	return _keys(sk, all, src.length, src)

static func _keys(sk: Skeleton3D, keys: Array, length_: float, src: Animation) -> Animation:
	var a := Animation.new(); a.length = length_; a.loop_mode = Animation.LOOP_LINEAR; var n := keys.size()
	for b in sk.get_bone_count():
		var path := NodePath("Skeleton3D:" + sk.get_bone_name(b)); if src.find_track(path, Animation.TYPE_ROTATION_3D) < 0: continue
		var r := a.add_track(Animation.TYPE_ROTATION_3D); a.track_set_path(r, path); a.track_set_interpolation_type(r, Animation.INTERPOLATION_CUBIC); var up := sk.get_bone_parent(b); var last := Quaternion.IDENTITY
		for i in n:
			var q: Quaternion = ((keys[i][up].basis.orthonormalized().inverse() if up >= 0 else Basis()) * keys[i][b].basis.orthonormalized()).get_rotation_quaternion(); if i > 0 and q.dot(last) < 0: q = -q
			last = q; a.rotation_track_insert_key(r, length_ * i / n, q)
		if sk.get_bone_name(b) != "pelvis": continue
		var p := a.add_track(Animation.TYPE_POSITION_3D); a.track_set_path(p, path); a.track_set_interpolation_type(p, Animation.INTERPOLATION_CUBIC)
		for i in n: a.position_track_insert_key(p, length_ * i / n, keys[i][up].affine_inverse() * keys[i][b].origin if up >= 0 else keys[i][b].origin)
	return a

# ---- changing a pose. P holds where every bone is, in the skeleton's own space ----
static func _raise(P: Array, by: float): for b in range(1, P.size()): P[b].origin.y += by
static func _shift(sk: Skeleton3D, P: Array, top: int, by: Vector3): # a bone and all that hangs off it
	for b in range(top, P.size()):
		var q := b; while q > top: q = sk.get_bone_parent(q)
		if q == top: P[b].origin += by
## Turns the hips. The back goes with them, the legs still point where they did.
static func _hips(sk: Skeleton3D, P: Array, to: Quaternion):
	var h := sk.find_bone("pelvis"); var turn: Basis = Basis(to) * P[h].basis.orthonormalized().inverse(); P[h].basis = Basis(to)
	for s in ["l", "r"]: var t := sk.find_bone("thigh_" + s); _shift(sk, P, t, turn * (P[t].origin - P[h].origin) - (P[t].origin - P[h].origin))
## Bends a leg so the foot is at a certain place. The knee keeps pointing the way it did.
static func _leg(sk: Skeleton3D, P: Array, s: String, to: Vector3):
	var t := sk.find_bone("thigh_" + s); var c := sk.find_bone("calf_" + s); var f := sk.find_bone("foot_" + s); var a: Vector3 = P[t].origin; var knee: Vector3 = P[c].origin; var foot: Vector3 = P[f].origin
	var l1 := a.distance_to(knee); var l2 := knee.distance_to(foot); var d := to - a; var L := minf(d.length(), (l1 + l2) * .998); d = d.normalized() * L
	var x := d / L; var e := knee - a; e = (e - x * e.dot(x)).normalized(); var k := clampf((l1 * l1 + L * L - l2 * l2) / (2 * l1 * L), -1, 1); var at := a + (x * k + e * sqrt(1 - k * k)) * l1
	P[t].basis = Basis(Quaternion((knee - a).normalized(), (at - a).normalized())) * P[t].basis; P[c] = Transform3D(Basis(Quaternion((foot - knee).normalized(), (a + d - at).normalized())) * P[c].basis, at); _shift(sk, P, f, a + d - foot)

## The same pose seen in a mirror: what the left side did, the right side does.
static func _mirror(sk: Skeleton3D, P: Array) -> Array:
	var o := P.duplicate()
	for b in P.size():
		var n := sk.get_bone_name(b); var m := sk.find_bone(n.trim_suffix("_l") + "_r" if n.ends_with("_l") else n.trim_suffix("_r") + "_l" if n.ends_with("_r") else n)
		var turn: Quaternion = (P[b].basis.orthonormalized() * sk.get_bone_global_rest(b).basis.orthonormalized().inverse()).get_rotation_quaternion()
		o[m] = Transform3D(Basis(Quaternion(turn.x, -turn.y, -turn.z, turn.w)) * sk.get_bone_global_rest(m).basis.orthonormalized(), P[b].origin * Vector3(-1, 1, 1))
	return o
