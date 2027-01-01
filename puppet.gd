class_name Puppet extends Node3D
## The body you see, for you and for every other player. There is no animation player: each frame is worked out from 13 still poses
## (poses.gd) and from how the mass in hero.gd is moving. Always in this order, so nothing trails a frame behind:
##   1 legs roll on a wheel   2 hips: bounce, lean, flips   3 back and head   4 feet on the ground   5 arms   6 gun springs, hands on the gun   7 softness
## Turn the numbers below to taste.

const WALK_AT := 1.5            # speeds at which it is all walk, and all run
const RUN_AT := 4.5
const STRIDES := Vector4(1.35, 3.5, 4.2, 1.7) # metres to one turn of the wheel: walking, running, sprinting, crouching
const GRAVITY := 22.0
const LEAN := .005              # radians for each m/s2
const LEAN_DASH := .012
const LEAN_MOST := .26
const WALL_LEAN := .30          # away from a wall you run along
const FLIP := .58               # seconds
const ROLL := .52
const ROLL_FROM := 11.5         # falling this fast and moving, you roll out of it
const STEP := .20               # a foot moves when it is this far from where it should stand
const SOFT := {"upperarm_l": .5, "lowerarm_l": .7, "hand_l": .6, "lowerarm_r": .12}
# where the gun's sight sits, seen from the eyes: right, up, forward. And how the gun is turned: up, left, rolled left
const READY := [Vector3(.10, -.135, .30), Vector3.ZERO]
const AIM := [Vector3(0, 0, .20), Vector3.ZERO]
const RUNNING := [Vector3(.07, -.20, .36), Vector3(-.12, .70, .22)]
const LOADING := [Vector3(.07, -.15, .24), Vector3(.28, .10, .30)]
const AT_WALL := [Vector3(.08, -.22, .14), Vector3(.95, .15, 0)]
const AWAY := [Vector3(.10, -.75, .20), Vector3(-.9, .2, 0)]

# what to show, filled in by avatar.gd every frame
var speed := Vector3.ZERO       # velocity in the world
var leg := Hero.TALL
var ground := true
var push := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var eye := 1.62
var state := 0
var dead := false
var gun_on := false
var aim := 0.0
var sprint := false
var load_t := -1.0              # moment of the reload, or less than 0
var swing := ["", 0.0]          # sword move and its moment
var far := 20.0                 # distance to what you look at
var inside := false             # seen through your own eyes
var heavy := 1.0                # weight of the gun, 1 is usual
var away := 0.0                 # 1 while changing weapons
var wall := Vector3.ZERO

var P: Poses
var sk: Skeleton3D
var gun: Node3D
var hold: Hold
var mag: Node3D
var wheel := 0.0
var feet := {"l": Foot.new(), "r": Foot.new()}
var _model: Node3D
var _pivot: Node3D
var _G: Array[Transform3D] = []
var _q: Array[Quaternion] = []
var _id := {}
var _len := {}
var _air := 0.0
var _turn := 0.0
var _way := 0.0
var _back := false
var _eye_at := Vector3.ZERO      # your eyes, seen from the body. Inside your own head the body stands back a little, so you never look into your chest
var _lean := Spring.new(14, .9)
var _gp := Spring.new(17, .75)
var _gr := Spring.new(15, .62)
var _soft := {}
var _was := {}
var _spin := 9.0
var _spin_t := FLIP
var _axis := Vector3.RIGHT
var _roll := false
var _fell := 0.0
var _since := 0.0               # in the air for this long
var _before := Vector3.ZERO
var _was_yaw := 0.0
var _was_pitch := 0.0
var _swing_w := 0.0
var _last_swing := ["", 0.0]
var _dead_t := 0.0
var _drop := 0.0
var _moving := 0.0
var _hq := Quaternion.IDENTITY
var _pace := 0.0                # your speed as the body shows it: it takes a moment to settle
var _wall_w := 0.0
var _fingers := ""
var _curve := PackedFloat32Array()

class Foot:
	var at := Vector3.INF          # in the world
	var off := Vector3.ZERO        # melts away after every change, so nothing snaps
	var held := false
	var done := false              # has let go, and must swing forward before it can land again
	var spot := Vector3.ZERO
	var spot_yaw := 0.0
	var step := 1.0
	var begun := 0.0               # a step can start part way, to be over sooner
	var from := Vector3.ZERO
	var rise := 0.0                # the ground here, against the ground under the body

func setup(model: Node3D, s: Skeleton3D, lib: AnimationLibrary, g: Node3D, h: Hold):
	_model = model; sk = s; gun = g; hold = h; P = Poses.new(s, lib); mag = gun.find_child("Magazine", true, false)
	_pivot = Node3D.new(); add_child(_pivot); model.get_parent().remove_child(model) if model.get_parent() else null; _pivot.add_child(model); model.rotation.y = PI
	for b in sk.get_bone_count(): _id[sk.get_bone_name(b)] = b; _G.append(Transform3D())
	for x in ["l", "r"]:
		for c in [["thigh_", "calf_", "foot_"], ["upperarm_", "lowerarm_", "hand_"]]: _len[c[0] + x] = [P.at[_id[c[1] + x]].length(), P.at[_id[c[2] + x]].length()]
	for n in SOFT: _soft[_id[n]] = Spring.new(20, .45)
	# spinning: tucked up small you turn fast, spread out you turn slowly. Added up once, so that one flip is exactly one turn
	var sum := 0.0; _curve.append(0); for i in 32: sum += 1.0 / (1.0 - .6 * _tucked((i + .5) / 32)); _curve.append(sum)
	for i in 33: _curve[i] /= sum

static func _tucked(u: float) -> float: return smoothstep(.04, .30, u) * (1 - smoothstep(.66, .97, u))
static func rx(a: float) -> Basis: return Basis(Vector3.RIGHT, a)
static func ry(a: float) -> Basis: return Basis(Vector3.UP, a)
static func ease_(rate: float, dt: float) -> float: return 1 - exp(-rate * dt)

func _blend(a: Array[Quaternion], b: Array[Quaternion], w: float) -> Array[Quaternion]:
	if w <= .002: return a
	if w >= .998: return b
	var o := a.duplicate(); for i in P.bones: o[i] = a[i].slerp(b[i], w)
	return o
## Where the wheel has got to between four poses. Cubic: speed never jumps, even at a pose.
func _cycle(set_: Array, u: float) -> Dictionary:
	var i := int(u * 4) % 4; var t := u * 4 - floorf(u * 4); var a: Dictionary = set_[(i + 3) % 4]; var b: Dictionary = set_[i]; var c: Dictionary = set_[(i + 1) % 4]; var d: Dictionary = set_[(i + 2) % 4]
	var o: Array[Quaternion] = (b.q as Array[Quaternion]).duplicate(); for k in P.bones: o[k] = (b.q[k] as Quaternion).spherical_cubic_interpolate(c.q[k], a.q[k], d.q[k], t)
	return {"q": o, "hips": (b.hips as Vector3).cubic_interpolate(c.hips, a.hips, d.hips, t)}
func _mix(a: Dictionary, b: Dictionary, w: float) -> Dictionary: return {"q": _blend(a.q, b.q, w), "hips": (a.hips as Vector3).lerp(b.hips, clampf(w, 0, 1))}

static func stride(sp: float, crouch: float) -> float:
	var s := remap(clampf(sp, WALK_AT, 6.0), WALK_AT, 6.0, STRIDES.x, STRIDES.y); if sp > 6: s = remap(minf(sp, 9.5), 6.0, 9.5, STRIDES.y, STRIDES.z)
	return lerpf(s, STRIDES.w, crouch)

## A shot: the gun jumps back and up, and a little to one side.
func shot(force: float):
	_gp.vel += Vector3(0, .25, -2.1) * force / sqrt(heavy) * (1 - .35 * aim); _gr.vel += Vector3(randf_range(3.2, 4.4), randf_range(-1.1, 1.1), randf_range(-1.2, 1.2)) * force / sqrt(heavy) * (1 - .55 * aim)
func bump(p: Vector3, r := Vector3.ZERO): _gp.vel += p; _gr.vel += r

func update(dt: float):
	dt = clampf(dt, .0001, .1); rotation = Vector3(0, yaw, 0); _eye_at = Vector3(0, eye, .07 + .26 * smoothstep(.1, 1.1, -pitch) if inside else 0.0); position = ry(yaw) * Vector3(0, 0, _eye_at.z); var flat := Vector3(speed.x, 0, speed.z); var sp := flat.length(); var local := ry(-yaw) * flat; var v := Vector3(-local.x, 0, -local.z) # the skeleton looks the other way
	_events(dt, flat, sp); var on_wall := wall != Vector3.ZERO and not ground and sp > 3; _wall_w = move_toward(_wall_w, 1.0 if on_wall else 0.0, dt * 6)
	var sliding := state == Player.S.SLIDE; _air = move_toward(_air, 0.0 if ground or on_wall else 1.0, dt * (9.0 if ground else 7.0)); var crouch := clampf((Hero.TALL - leg) / .40, 0, 1); _moving = lerpf(_moving, clampf(sp / 1.3, 0, 1), ease_(12, dt))
	# 1 ---- the wheel: rolls with the ground, backwards when you walk backwards
	var to := atan2(v.x, v.z) if sp > .4 else 0.0; _back = absf(to) > (1.5 if _back else 1.95) if sp > .4 else _back; if _back and sp > .4: to = wrapf(to + PI, -PI, PI)
	_way = lerp_angle(_way, to, ease_(13, dt)); _turn = lerpf(_turn, clampf(_way * .55, -.85, .85), ease_(13, dt)); if ground or on_wall: wheel = fposmod(wheel + (-1.0 if _back else 1.0) * sp * dt / stride(sp, crouch), 1.0)
	_pace = lerpf(_pace, sp, ease_(11, dt)); var run := smoothstep(WALK_AT, RUN_AT, _pace); var going: Dictionary = _cycle(P.all.run, wheel) if run > .99 else _mix(_cycle(P.all.walk, wheel), _cycle(P.all.run, wheel), run)
	if crouch > .01: going = _mix(going, _cycle(P.all.crawl, wheel), crouch)
	var pose := _mix(_mix(P.all.stand, P.all.crouch, crouch), going, _moving)
	if _air > 0: pose = _mix(pose, _mix(P.all.rise, P.all.fall, smoothstep(3.0, -5.0, speed.y)), _air * _air * (3 - 2 * _air))
	if sliding: pose = _mix(pose, P.all.slide, 1.0)
	var u := _spin / _spin_t; var tuck := 0.0 if u >= 1 else smoothstep(0, .14, u) * (1 - smoothstep(.80, 1.0, u)) if _roll else _tucked(u) # a roll stays small until it is all the way round
	if tuck > 0: pose = _mix(pose, P.all.tuck if not _roll else _mix(P.all.roll, P.all.roll_side, absf(_axis.z)), tuck)
	_q = pose.q.duplicate(); _hq = _hq.slerp(_q[_id.pelvis], ease_(40 if tuck > 0 else 13, dt)).normalized(); _q[_id.pelvis] = _hq # the back is heavy: it never snaps
	# 2 ---- the hips: on the legs, bouncing as gravity allows, leaning into every push
	var half := .5 * stride(sp, crouch) / maxf(sp, .5); var hop := GRAVITY * pow(half * .5, 2) / 8 # height of a hop that lasts half a step: twice as quick is a quarter as high
	var beat := cos(wheel * 2 * TAU); var bounce := (-beat * minf(hop, .06) * .5 * run + beat * .016 * (1 - run)) * _moving * (1 - _air) * (1 - crouch * .6)
	var dash := state == Player.S.DASH; var want := push * (LEAN_DASH if dash else LEAN) * (.35 if _air > .5 and not dash else 1.0) if not sliding and not dead else Vector3.ZERO
	if on_wall: want += wall * WALL_LEAN
	if want.length() > .0001: want *= LEAN_MOST * tanh(want.length() / LEAN_MOST) / want.length()
	var tilt := _lean.step(want, dt) * (.35 if inside else 1.0); var t := ry(-yaw) * tilt; t = Vector3(-t.x, 0, -t.z); var lean := Basis(Vector3.UP.cross(t).normalized(), t.length()) if t.length() > .0005 else Basis()
	var hips: int = _id.pelvis; var high := leg - .035 * _moving * (1 - _air) + bounce - _drop; if sliding: high = .16
	var spin := 0.0
	if u < 1 and not inside:
		var z := minf(u / (.80 if _roll else 1.0), 1.0) # out of a roll you are upright before you open up
		spin = (lerpf(_curve[mini(int(z * 32), 32)], _curve[mini(int(z * 32) + 1, 32)], z * 32 - floorf(z * 32)) - .03 * sin(PI * minf(z / .25, 1))) * TAU # a small wind-up first
	var hub := lerpf(leg, .37, tuck) if _roll else leg; _pivot.basis = Basis(_axis, spin); _pivot.position = Vector3(0, hub, 0); _model.position = Vector3(0, -hub, 0); if _roll: high = lerpf(high, .25, tuck) # the middle of the ball he makes, just off the ground
	if _roll and u < 1: _pivot.position.y -= .15 * smoothstep(.34, .50, u) * (1 - smoothstep(.70, .84, u)) # flat on his back he is thinner
	_G[0] = Transform3D(Basis(_q[0]), P.at[0]); _G[hips] = Transform3D(lean * ry(_turn * (1 - _air)) * _G[0].basis * Basis(_q[hips]), Vector3(0, high, -.045)); _q[hips] = (_G[0].basis.inverse() * _G[hips].basis).get_rotation_quaternion()
	if dead: _die(dt); return
	_dead_t = 0
	# 3 ---- the back unwinds what the hips turned, bends with your look, and the head looks where you look
	var hands := "gun" if gun_on else "sword"; for n in ["spine_02", "spine_03", "neck_01"]: _q[_id[n]] = (_q[_id[n]] as Quaternion).slerp(P.all.sword.q[_id[n]], .85 * (1 - tuck)) # upright, whatever the legs do
	var straight := lean.get_rotation_quaternion().inverse().slerp(Quaternion.IDENTITY, .55 if not gun_on else .15) # the chest gives back most of the lean
	var bend := -pitch * (.25 if inside else 1.0); _back_bone("spine_01", ry(-_turn * .35 * (1 - _air)) * rx(bend * .12)); _back_bone("spine_02", ry(-_turn * .35 * (1 - _air)) * rx(bend * .20) * Basis(straight)); _back_bone("spine_03", ry(-_turn * .30 * (1 - _air)) * rx(bend * .22)); _back_bone("neck_01", rx(-pitch * .18))
	_back_bone("Head", Basis()); var look := rx(-pitch * .92) * Basis(sk.get_bone_global_rest(_id.Head).basis.get_rotation_quaternion()); var H: int = _id.Head; _G[H].basis = Basis(_G[H].basis.get_rotation_quaternion().slerp(look.get_rotation_quaternion(), .9 * (1 - tuck))); _q[H] = (_G[P.up[H]].basis.inverse() * _G[H].basis).get_rotation_quaternion()
	# 4 ---- the feet
	_feet(dt, pose, lean, t, sp, crouch, sliding, tuck)
	# 5 ---- the arms, and 6 the gun
	if hands == "sword": _sword(dt, tuck)
	else: _swing_w = 0; _gun(dt, sp, tuck)
	# 7 ---- softness: an arm that hangs free trails behind and swings
	for b in _soft:
		var s: Spring = _soft[b]; var q: Quaternion = _q[b]
		if gun_on or _swing_w > .05 or not _was.has(b): s.at = Vector3.ZERO; s.vel = Vector3.ZERO
		if _was.has(b) and not gun_on and _swing_w <= .05: var d: Quaternion = _was[b] * q.inverse(); d = -d if d.w < 0 else d; s.at = (s.at + Vector3(d.x, d.y, d.z) * 2 * SOFT[sk.get_bone_name(b)]).limit_length(.9)
		_was[b] = q; var o := s.step(Vector3.ZERO, dt); if o.length() > .001: _q[b] = Quaternion(o.normalized(), o.length()) * q
	for b in P.bones: sk.set_bone_pose_rotation(b, _q[b])
	sk.set_bone_pose_position(hips, _G[0].affine_inverse() * _G[hips].origin); _grip(hands)

## Things that happen at a moment: taking off, flipping, landing, rolling.
func _events(dt: float, flat: Vector3, sp: float):
	var dv := speed - _before
	if not ground:
		_since += dt; _fell = minf(_fell, speed.y)
		if _since > .10 and dv.y > 3.0 and speed.y > 5.0 and Vector3(dv.x, 0, dv.z).length() < 5.0 and state == Player.S.NORMAL and wall == Vector3.ZERO: _start_spin(FLIP, flat, false)
	else:
		if _since > .12:
			bump(Vector3(0, clampf(_fell * .09, -2.2, 0), 0), Vector3(clampf(_fell * .22, -4, 0), 0, 0)); if _fell < -ROLL_FROM and sp > 4.0 and state == Player.S.NORMAL: _start_spin(ROLL, flat, true)
			elif _spin < _spin_t and not _roll: _spin = maxf(_spin, _spin_t * .8)
		_since = 0; _fell = 0
	_before = speed; _spin += dt
func _start_spin(time: float, flat: Vector3, roll_: bool):
	var l := ry(-yaw) * flat; var d := Vector3(l.x, 0, l.z).normalized() if l.length() > 1.0 else Vector3.FORWARD; _axis = Vector3.UP.cross(d).normalized(); _spin = 0; _spin_t = time; _roll = roll_

func _bone(b: int): _G[b] = _G[P.up[b]] * Transform3D(Basis(_q[b]), P.at[b])
func _back_bone(n: String, extra: Basis):
	var b: int = _id[n]
	_bone(b); _G[b].basis = extra * _G[b].basis; _q[b] = (_G[P.up[b]].basis.inverse() * _G[b].basis).get_rotation_quaternion()

## Bends two bones so the third is at a place. pole: the way the elbow or knee points.
func _reach(a: String, b: String, c: String, to: Transform3D, pole: Vector3, stretch := .995) -> void:
	var i: int = _id[a]; var j: int = _id[b]; var k: int = _id[c]; _bone(i); _bone(j); _bone(k); var l: PackedFloat32Array = PackedFloat32Array(_len[a]); var o := _G[i].origin; var d := to.origin - o; var L := clampf(d.length(), absf(l[0] - l[1]) + .02, (l[0] + l[1]) * stretch); var x := d.normalized()
	var e := (pole - x * pole.dot(x)).normalized(); var cs := clampf((l[0] * l[0] + L * L - l[1] * l[1]) / (2 * l[0] * L), -1, 1); var mid := o + (x * cs + e * sqrt(1 - cs * cs)) * l[0]; var end := o + x * L
	# turn each bone the short way, then round itself until its own bend lines up
	var was_n := (_G[j].origin - o).cross(_G[k].origin - _G[j].origin); var q1 := Quaternion((_G[j].origin - o).normalized(), (mid - o).normalized()); var now_n := (mid - o).cross(end - mid); var b1 := Basis(q1) * _G[i].basis
	if was_n.length() > .002 and now_n.length() > .002: var ax := (mid - o).normalized(); var w := q1 * was_n; w = (w - ax * w.dot(ax)).normalized(); var ang := w.signed_angle_to((now_n - ax * now_n.dot(ax)).normalized(), ax); b1 = Basis(ax, ang) * b1
	_G[i].basis = b1.orthonormalized(); _q[i] = (_G[P.up[i]].basis.inverse() * _G[i].basis).get_rotation_quaternion(); _bone(j); var q2 := Quaternion((_G[j].basis * P.at[k]).normalized(), (end - _G[j].origin).normalized()); _G[j].basis = (Basis(q2) * _G[j].basis).orthonormalized(); _q[j] = (_G[i].basis.inverse() * _G[j].basis).get_rotation_quaternion()
	_bone(k); _G[k].basis = to.basis.orthonormalized(); _q[k] = (_G[j].basis.inverse() * _G[k].basis).get_rotation_quaternion()

func _feet(dt: float, pose: Dictionary, lean: Basis, t: Vector3, sp: float, crouch: float, sliding: bool, tuck: float):
	var W := sk.global_transform; var hips: Transform3D = _G[_id.pelvis]; var still := sp < .35 and ground; var body := hips; var h0: Vector3 = pose.hips; var flat_hips := Transform3D(Basis(pose.q[_id.pelvis]), Vector3.ZERO); var need := 0.0; var free := maxf(_air, tuck); free = maxf(free, _wall_w)
	if sliding: free = 1
	var sp_ := get_world_3d().direct_space_state if is_inside_tree() else null
	for s in ["l", "r"]:
		var F: Foot = feet[s]; var th: int = _id["thigh_" + s]; var cf: int = _id["calf_" + s]; var ft: int = _id["foot_" + s]
		var root := _G[0]; _G[_id.pelvis] = Transform3D(root.basis * Basis(pose.q[_id.pelvis]), Vector3(0, h0.y, 0)); _bone(th); _bone(cf); _bone(ft); var f := _G[ft]; _G[_id.pelvis] = hips # where the pose itself has the foot
		var turn := lerp_angle(_turn, _way, .5) * (1 - _air); var on := Transform3D(ry(turn) * f.basis, ry(_turn) * Vector3(f.origin.x, 0, 0) + ry(_way) * Vector3(0, 0, f.origin.z - hips.origin.z * .0) + Vector3(0, f.origin.y, hips.origin.z)); on.origin -= Vector3(t.x, 0, t.z) * leg * .45
		var hang := hips * (Transform3D(root.basis * Basis(pose.q[_id.pelvis]), Vector3(0, h0.y, 0)).affine_inverse() * f)
		var to := Transform3D(on.basis.get_rotation_quaternion().slerp(hang.basis.get_rotation_quaternion(), free), on.origin.lerp(hang.origin, free)); var down := clampf(1 - (f.origin.y - .06) / .10, 0, 1) * (1 - free)
		if (free < .5 or ground and not sliding and tuck <= 0) and sp_:
			var w := W * to.origin; var base := W.origin.y; var q := PhysicsRayQueryParameters3D.create(Vector3(w.x, base + .55, w.z), Vector3(w.x, base - .60, w.z), 1); var hit := sp_.intersect_ray(q); var g: float = hit.position.y - base if not hit.is_empty() and hit.normal.y > .5 else 0.0
			F.rise = lerpf(F.rise, g, ease_(30, dt)); to.origin.y = maxf(to.origin.y + F.rise * (1 - free), F.rise + .05)
			if not hit.is_empty() and hit.normal.y > .5: var n: Vector3 = W.basis.inverse() * (hit.normal as Vector3); var fit := Quaternion(Vector3.UP, n.normalized()); to.basis = Basis(Quaternion.IDENTITY.slerp(fit, down)) * to.basis
		# planting: a foot that is down stays exactly where it landed until it lifts
		var w := W * to.origin; var goal := w; var was := F.at; if was.distance_to(w) > 1.6: was = w; F.held = false; F.off = Vector3.ZERO; F.step = 1
		var other: Foot = feet["r" if s == "l" else "l"]; var twist := wrapf(yaw - F.spot_yaw, -PI, PI)
		if still and free < .3:
			var floor_ := W.origin.y + F.rise + .06
			if not F.held: F.held = true; F.from = was; F.spot = w; F.spot_yaw = yaw; F.off = Vector3.ZERO; F.step = .5 if was.y < floor_ + .03 else .2; F.begun = F.step # coming to a stop: bring the foot in
			elif F.step >= 1 and other.step >= 1 and (F.spot.distance_to(Vector3(w.x, F.spot.y, w.z)) > STEP or absf(twist) > .75): F.step = 0; F.begun = 0; F.from = F.spot
			if F.step < 1:
				F.step = minf(1, F.step + dt / .22); var k := smoothstep(0, 1, (F.step - F.begun) / (1 - F.begun)); goal = F.from.lerp(Vector3(w.x, floor_, w.z), k) + Vector3.UP * .08 * sin(PI * F.step) * clampf(F.from.distance_to(w) * 4, 0, 1); F.spot_yaw = lerp_angle(F.spot_yaw, yaw, k)
				if F.step >= 1: F.spot = Vector3(w.x, floor_, w.z); F.spot_yaw = yaw
			else: goal = F.spot
		elif down > .65 and ground and free < .3 and not F.done:
			if not F.held: F.held = true; F.spot = was + F.off * 0; F.spot.y = w.y; F.spot_yaw = yaw; F.off = was - F.spot
			if Vector2(F.spot.x - w.x, F.spot.z - w.z).length() > .34: F.held = false; F.done = true; F.off = was - w
			else: goal = Vector3(F.spot.x, lerpf(F.spot.y, w.y, .5), F.spot.z)
		elif F.held: F.held = false; F.off = was - w
		if down < .3 or still: F.done = false
		F.off *= exp(-13 * dt); F.at = goal + F.off; to.origin = W.affine_inverse() * F.at; if F.held: to.basis = ry(clampf(-twist if F.step >= 1 else 0.0, -.8, .8)) * to.basis
		# never through the knee's reach: the hips come down instead
		_bone(th); var d := to.origin - _G[th].origin; var longest: float = (_len["thigh_" + s][0] + _len["thigh_" + s][1]) * .985; var side := Vector2(d.x, d.z).length()
		if F.held and side < longest: need = maxf(need, _G[th].origin.y - (to.origin.y + sqrt(longest * longest - side * side)))
		var knee := (lean * ry(lerpf(_turn, _way, .4) * (1 - _air)) * Vector3(.10 if s == "l" else -.10, .12, 1)); if sliding: knee = Vector3(0, 1, .2)
		_reach("thigh_" + s, "calf_" + s, "foot_" + s, to, knee); _bone(_id["ball_" + s])
	_drop = clampf(lerpf(_drop, _drop + need, ease_(22, dt)) if need > 0 else lerpf(_drop, 0, ease_(7, dt)), 0, .22)

func _arm(s: String): for n in ["clavicle_", "upperarm_", "lowerarm_", "hand_"]: _bone(_id[n + s])

func _sword(dt: float, tuck: float):
	var hold_: Array[Quaternion] = P.all.sword.q; var loose := _moving * (1 - _air) * .75
	for n in ["clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]: var b: int = _id[n]; _q[b] = hold_[b].slerp(_q[b], loose * .22)
	for n in ["clavicle_l", "upperarm_l", "lowerarm_l", "hand_l"]: var b: int = _id[n]; _q[b] = hold_[b].slerp(_q[b], maxf(loose, maxf(_air * .6, tuck)))
	# swings come from the library: how someone cuts is a performance, not physics
	if swing[0] != "": _last_swing = swing.duplicate()
	_swing_w = move_toward(_swing_w, 1.0 if swing[0] != "" else 0.0, dt * (14.0 if swing[0] != "" else 4.5)); if _swing_w <= 0: return
	var part := ["spine_02", "spine_03", "clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"].map(func(n): return _id[n]); var c: Array[Quaternion] = P.clip(_last_swing[0], _last_swing[1], part).q; var w := smoothstep(0, 1, _swing_w); for b in part: _q[b] = (_q[b] as Quaternion).slerp(c[b], w)

func _gun(dt: float, sp: float, tuck: float):
	# where it should be: a few places, and springs between them
	var mode := READY; if away > .02: mode = AWAY
	elif load_t >= 0: mode = LOADING
	elif sprint: mode = RUNNING
	var near := _near_wall(); var a := aim * aim * (3 - 2 * aim); var at := (mode[0] as Vector3).lerp(AIM[0], a if mode == READY else 0.0).lerp(AT_WALL[0], near); var turn := (mode[1] as Vector3).lerp(AT_WALL[1], near)
	# weight: it lags when you turn, and rocks with your steps. Nearly nothing while aiming
	var k := 1 - .85 * a; var dy := wrapf(yaw - _was_yaw, -PI, PI) / dt; var dp := (pitch - _was_pitch) / dt; _was_yaw = yaw; _was_pitch = pitch; turn += Vector3(clampf(-dp * .022, -.14, .14), clampf(-dy * .022, -.16, .16), clampf(dy * .012, -.1, .1)) * k * sqrt(heavy); at.x += clampf(dy * .0045, -.035, .035) * k
	var beat := wheel * TAU; var w := clampf(sp / 9.5, 0, 1) * (1 - _air) * k; at += Vector3(cos(beat) * .011, -absf(sin(beat)) * .014, 0) * w; turn += Vector3(0, 0, cos(beat) * .02) * w; at.y += clampf(-speed.y * .002, -.02, .035) * _air * k
	var speed_ := clampf(17.0 / sqrt(heavy), 10, 24); _gp.speed = speed_; _gr.speed = speed_ * .9; _gp.step(at, dt); _gr.step(turn, dt)
	var R := rx(-pitch); var ahead := Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3(0, 0, -1)); var eyes := _eye_at; var e: Vector3 = gun.get_meta("eye"); var m: Vector3 = gun.get_meta("muzzle"); var s := eyes + R * Vector3(-_gp.at.x, _gp.at.y, _gp.at.z); var b := R * ahead
	if far > 1: b = Basis.looking_at(eyes + R * Vector3(0, 0, far) - (s + b * (Vector3(m.x, m.y, 0) - Vector3(e.x, e.y, 0))), Vector3.UP if absf(pitch) < 1.4 else Vector3.BACK)
	b = b * Basis.from_euler(Vector3(_gr.at.x, _gr.at.y, _gr.at.z)); var G := Transform3D(b.orthonormalized(), s - b * e)
	# both hands must reach: if they can't, the gun comes closer, never the hands off the gun
	for n in ["clavicle_r", "clavicle_l"]: _q[_id[n]] = P.all.sword.q[_id[n]]; _bone(_id[n])
	var L: Dictionary = _left(); var holds := {"r": hold.right_hold, "l": L}
	for i in 3: for x in ["r", "l"]:
		if holds[x].is_empty(): continue
		_bone(_id["upperarm_" + x]); var o := _G[_id["upperarm_" + x]].origin; var d := G * (holds[x].at as Transform3D).origin - o; var most: float = (_len["upperarm_" + x][0] + _len["upperarm_" + x][1]) * .97; if d.length() > most and (x == "r" or load_t < 0): G.origin -= d.normalized() * (d.length() - most)
	for x in ["r", "l"]: if not holds[x].is_empty(): _reach("upperarm_" + x, "lowerarm_" + x, "hand_" + x, G * (holds[x].at as Transform3D), R * Vector3(-.55 if x == "r" else .45, -1, -.25), .999)

## The barrel would poke into something: pull the gun in and point it up. Measured from where the gun would be, so it can't flicker.
func _near_wall() -> float:
	if not is_inside_tree(): return 0
	var W := global_transform; var f := W.basis * (Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD); var o := W * Vector3(.08, eye - .08, 0); var long: float = .30 + absf((gun.get_meta("muzzle") as Vector3).z); var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + f * long, 1))
	return 0.0 if h.is_empty() else clampf((long - o.distance_to(h.position)) / .28, 0, 1)

## The left hand: on its place on the gun, or busy with the magazine. Small moves between hold points, on a curve.
const SEATED := .86
func _left() -> Dictionary:
	if mag == null or hold.left_hold.is_empty(): return hold.left_hold
	var seat: Vector3 = gun.get_meta("at").Magazine; var t := load_t; mag.visible = not (t > .40 and t < .44); mag.position = seat; mag.rotation = Vector3.ZERO
	if t < 0 or hold.mag_hold.is_empty(): return hold.left_hold
	var up: Vector3 = hold.mag_hold.slide; var pouch := -up * .36 + Vector3(-.10, -.04, .06); var out := pouch
	if t >= .44: out = pouch.lerp(-up * .17, smoothstep(.44, .68, t)) if t < .68 else -up * .17 * (1 - pow(clampf((t - .68) / (SEATED - .68), 0, 1), 1.6))
	if t > .07 and t <= .40: var d := t - .07; mag.position = seat - up * (.35 * d + 6.0 * d * d); mag.rotation.x = d * 1.5
	elif t >= .44: mag.position = seat + out
	if t >= SEATED and _loaded < SEATED: bump(Vector3(0, .9, 0), Vector3(1.8, 0, .6)) # pushed home: you feel it in the gun
	_loaded = t; var there: Transform3D = hold.mag_hold.at; there.origin += out; var here: Transform3D = hold.left_hold.at; var go := smoothstep(.04, .36, t) if t < SEATED else 1 - smoothstep(.96, 1.26, t); var mix := {}
	for b in hold.mag_hold.bend: mix[b] = (hold.left_hold.bend[b] as Quaternion).slerp(hold.mag_hold.bend[b], go)
	var x := here.orthonormalized().interpolate_with(there.orthonormalized(), go); x.origin += Vector3(-.05, -.05, 0) * sin(PI * go) * (1.0 if go < 1 else 0.0); return {"at": x, "bend": mix}
var _loaded := 0.0

func _grip(hands: String):
	if hands == "gun":
		for h in [hold.right_hold, _left() if load_t >= 0 else hold.left_hold]: if not h.is_empty(): for b in h.bend: sk.set_bone_pose_rotation(b, h.bend[b])
	elif _fingers != hands: var c := P.clip("Sword_Hold", 0.0); for b in sk.get_bone_count(): if b not in P.bones and not "leaf" in sk.get_bone_name(b): sk.set_bone_pose_rotation(b, c.q[b])
	_fingers = hands

func _die(dt: float):
	_dead_t += dt; var c := P.clip("Death01", _dead_t); for b in P.bones: sk.set_bone_pose_rotation(b, c.q[b])
	sk.set_bone_pose_position(_id.pelvis, _G[0].affine_inverse() * c.hips); _pivot.basis = Basis(); _pivot.position = Vector3.ZERO; _model.position = Vector3.ZERO
