class_name Hold extends SkeletonModifier3D
## Locks the hands to the gun. The animation still moves the arms, but the gun decides where the hands are: each one sits on the hold point
## of the part it grips, with the fingers bent to that part's shape, so nothing slips through while you run, shoot or reload.
var gun: Node3D
var on := false                 # is the gun in hand
var grip := 0.0                 # follows on, smoothly
var left := 1.0                 # how much the other hand holds on too
var left_at := {}               # {at, bend}: where it goes instead of its hold, while it changes the magazine
var loose := 1.0                # how much of the animation's own turning the gun follows. 0 keeps it dead level and still
var look_at_ := Vector3.INF     # in the skeleton's space: the point the barrel lines up with
var free := .02                 # how far a shoulder may lean in to reach
var right_hold := {}
var left_hold := {}
var mag_hold := {}
var lv := Transform3D()
var _rest := Vector3.ZERO       # from the trigger hand to the gun in the calm aiming pose
var _ids := {}
var _len := []

func setup(sk: Skeleton3D, g: Node3D, look: int):
	gun = g; lv = Gear.level(sk, g); _rest = Gear.fk(sk, "Pistol_Aim_Neutral", 0.0)[sk.find_bone("hand_r")].basis.orthonormalized() * lv.origin; right_hold = Gear.hold_of(g, sk, "right", look); left_hold = Gear.hold_of(g, sk, "left", look); mag_hold = Gear.hold_of(g, sk, "magazine", look)
	for s in ["r", "l"]: _ids[s] = [sk.find_bone("upperarm_" + s), sk.find_bone("lowerarm_" + s), sk.find_bone("hand_" + s)]
	var o := func(i: int) -> Vector3: return sk.get_bone_global_rest(_ids.r[i]).origin
	_len = [o.call(0).distance_to(o.call(1)), o.call(1).distance_to(o.call(2))]
	var b := BoneAttachment3D.new(); b.bone_name = "hand_r"; sk.add_child(b); b.add_child(g); g.transform = (right_hold.at as Transform3D).affine_inverse(); sk.add_child(self)

func _process_modification_with_delta(dt: float):
	grip = move_toward(grip, 1.0 if on else 0.0, dt * 8); var sk := get_skeleton(); if sk == null or grip <= 0: return
	var H := sk.get_bone_global_pose(_ids.r[2]); var G := H * lv; G.basis = G.basis.orthonormalized()
	if loose < 1.0: # the steady gun: same place, always lined up with the point you look at. It turns around its sight, so the sight stays put too
		var ahead := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)); var e: Vector3 = gun.get_meta("eye"); var m: Vector3 = gun.get_meta("muzzle"); var s := H.origin + _rest + ahead * e; var b := ahead
		if look_at_.is_finite(): for i in 2: b = Basis.looking_at(look_at_ - (s + b * (Vector3(m.x, m.y, 0) - Vector3(e.x, e.y, 0))), Vector3.UP)
		G = Transform3D(Basis(b.get_rotation_quaternion().slerp(G.basis.get_rotation_quaternion(), loose)), (s - b * e).lerp(G.origin, loose))
	var w := smoothstep(0, 1, grip); _bring(sk, "r", G * (right_hold.at as Transform3D), right_hold.bend, w)
	var L: Dictionary = left_hold if left_at.is_empty() else left_at; if left > .001 and not L.is_empty(): _bring(sk, "l", G * (L.at as Transform3D), L.bend, smoothstep(0, 1, left) * w)

func _bring(sk: Skeleton3D, s: String, to: Transform3D, bend: Dictionary, w: float):
	var id: Array = _ids[s]; var U := sk.get_bone_global_pose(id[0]); var F := sk.get_bone_global_pose(id[1]); var H := sk.get_bone_global_pose(id[2]); to.basis = to.basis.orthonormalized()
	if w < 1: to = H.orthonormalized().interpolate_with(to, w)
	var a := U.origin; var d := to.origin - a; var far: float = (_len[0] + _len[1]) * .99; if d.length() > far: a += d.normalized() * minf(d.length() - far, free); d = to.origin - a
	if d.length() > far: d = d.normalized() * far
	var L := maxf(d.length(), .05); var x := d / L; var e := F.origin - U.origin; e = (e - x * e.dot(x)); e = e.normalized() if e.length() > .001 else Vector3.DOWN; var c := clampf((_len[0] * _len[0] + L * L - _len[1] * _len[1]) / (2 * _len[0] * L), -1, 1); var el: Vector3 = a + (x * c + e * sqrt(1 - c * c)) * _len[0]
	var u := Transform3D(Basis(Quaternion((F.origin - U.origin).normalized(), (el - a).normalized())) * U.basis, a); var f := Transform3D(Basis(Quaternion((H.origin - F.origin).normalized(), (a + d - el).normalized())) * F.basis, el)
	sk.set_bone_global_pose(id[0], u); sk.set_bone_global_pose(id[1], f); sk.set_bone_global_pose(id[2], Transform3D(to.basis, a + d))
	for b in bend: sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(bend[b], w))
