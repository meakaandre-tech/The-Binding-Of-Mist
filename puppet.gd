class_name Puppet extends Node3D
## The body you see, for you and for every other player. There is no animation player: each frame is worked out from a few still poses
## (poses.gd) and from how the mass in hero.gd is moving. Always in this order, so nothing trails a frame behind:
##   1 legs roll on a wheel   2 hips: bounce, lean   3 back and head   4 feet on the ground   5 arms   6 gun springs, hands on the gun   7 softness
## Turn the numbers below to taste.

const WALK_AT := 1.5            # speeds at which it is all walk, and all run
const RUN_AT := 4.5
const STRIDES := Vector4(1.35, 3.5, 4.2, 1.7) # metres to one turn of the wheel: walking, running, sprinting, crouching
const GRAVITY := 22.0
const LEAN := .005              # radians for each m/s2
const LEAN_DASH := .012
const LEAN_MOST := .26
const WALL_LEAN := .30          # away from a wall you run along
# being hit. All of it is for show: it never moves your aim or you
const HIT := 7.0                # how hard the chest is thrown, for an ordinary hit
const HIT_HEAD := 9.0
const HIT_MOST := .55           # radians
const STUMBLE := 1.15           # hits harder than this make the knees give and throw the whole body
const HIT_SEEN := .35           # how much of it is left through your own eyes
const STEP := .20               # a foot moves when it is this far from where it should stand
const SOFT := {"upperarm_l": .5, "lowerarm_l": .7, "hand_l": .6, "lowerarm_r": .12}
# where the gun's sight sits, seen from the eyes: right, up, forward. And how the gun is turned: up, left, rolled left
const READY := [Vector3(.10, -.135, .30), Vector3.ZERO]
const AIM := [Vector3(0, 0, .20), Vector3.ZERO]
# sprinting, it lies across the chest, muzzle down to the left: the hand and the angle are the soldier pack's "WeaponHold_AssaultRifle01".
# Here the place is the trigger hand's, because the gun turns around that
const RUNNING := [Vector3(.13, -.46, .10), Vector3(-.27, 1.36, .10)]
const RUNNING_SEEN := [Vector3(.20, -.26, .34), Vector3(-.20, 1.20, .10)] # through your own eyes, higher and further out so you can see it
const ARMS_OUT := Vector2(.07, .24) # a gun without a stock is held this much further out: ready, and aiming
const CHEEK := Vector3(.085, -.035, .03) # aiming with a stock, seen from outside: it goes past your cheek to your shoulder, and not through your neck
const SIDEWAYS := .25         # how far the chest turns behind a gun with a stock, in radians. Much more, and the left arm has no room
const DRAWN := Vector2(.05, .03) # and aiming it, the shoulders are drawn back this far: right, left
const SHRUG := .03             # aiming, the shoulders come up this much
const CHEEK_TILT := .26         # and your head leans over it
const LOADING := [Vector3(.17, -.13, .36), Vector3(.10, .95, -.12)] # its left side up and towards you, where the cells go in
const AT_WALL := [Vector3(.08, -.22, .14), Vector3(.95, .15, 0)]
const AWAY := [Vector3(.10, -.75, .20), Vector3(-.9, .2, 0)]
const AWAY_SEEN := [Vector3(.19, .02, -.06), Vector3(2.1, .35, 0)] # from outside: up over the shoulder, onto your back. The trigger hand's place again
const AT_HIP := Vector3(.16, .06, .17) # where the hand puts the sword away, from the hips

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
var load_from := 0              # the first place to fill, how many cells go in, and how many are full now
var load_n := 0
var full := 0.0
var swing := ["", 0.0]          # sword move and its moment
var far := 20.0                 # distance to what you look at
var inside := false             # seen through your own eyes
var heavy := 1.0                # weight of the gun, 1 is usual
var swap := 0.0                 # the same as a clock, from 1 to 0: first the old one goes, then the new one comes
var away := 0.0                 # 1 while changing weapons
var wall := Vector3.ZERO
var racked := Transform3D()     # where the weapon you are taking hangs: the gun on your back, the sword at your hip, seen from the skeleton

var P: Poses
var sk: Skeleton3D
var gun: Node3D
var sword: Node3D
var hold: Hold
var seats: Array = []           # where its cells sit
var wheel := 0.0
var feet := {"l": Foot.new(), "r": Foot.new()}
var _model: Node3D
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
var _chest := Spring.new(13, .65) # how far a hit has bent you: round which axis, in the body's own space
var _nod := Spring.new(17, .60) # the same for the head, which is lighter
var _knees := Spring.new(10, .80)
var _blow := Vector3.BACK       # the way the last hit knocked you, seen from the skeleton
var _gp := Spring.new(17, .75)
var _gr := Spring.new(15, .62)
var _soft := {}
var _was := {}
var _fell := 0.0
var _since := 0.0               # in the air for this long
var _was_yaw := 0.0
var _was_pitch := 0.0
var _swing_w := 0.0
var _last_swing := ["", 0.0]
var _dead_t := 0.0
var _drop := 0.0
var _moving := 0.0
var _slip := {}                 # shoulders rolled forward to reach
var _slid := 0.0                # 1 when lying down in a slide
var _armed := 0.0               # 1 with a gun in hand, 0 with a sword
var _had := false               # the gun was in your hands a frame ago
var _carry := 0.0               # 1 when the gun is carried across the chest
var _backing := 0.0             # 1 when walking backwards
var _death := ""
var _hq := Quaternion.IDENTITY
var _pace := 0.0                # your speed as the body shows it: it takes a moment to settle
var _wall_w := 0.0
var _fingers := ""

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

func setup(model: Node3D, s: Skeleton3D, lib: AnimationLibrary, g: Node3D, h: Hold, blade: Node3D):
	_model = model; sk = s; gun = g; sword = blade; _in_palm = sword.transform; hold = h; P = Poses.new(s, lib); seats = gun.get_meta("seats", [])
	model.get_parent().remove_child(model) if model.get_parent() else null; add_child(model); model.rotation.y = PI
	for b in sk.get_bone_count(): _id[sk.get_bone_name(b)] = b; _G.append(Transform3D())
	for x in ["l", "r"]:
		for c in [["thigh_", "calf_", "foot_"], ["upperarm_", "lowerarm_", "hand_"]]: _len[c[0] + x] = [P.at[_id[c[1] + x]].length(), P.at[_id[c[2] + x]].length()]
	for n in SOFT: _soft[_id[n]] = Spring.new(20, .45)

static func rx(a: float) -> Basis: return Basis(Vector3.RIGHT, a)
static func ry(a: float) -> Basis: return Basis(Vector3.UP, a)
static func ease_(rate: float, dt: float) -> float: return 1 - exp(-rate * dt)

func _blend(a: Array[Quaternion], b: Array[Quaternion], w: float) -> Array[Quaternion]:
	if w <= .002: return a
	if w >= .998: return b
	var o := a.duplicate(); for i in P.bones: o[i] = a[i].slerp(b[i], w)
	return o
## Where the wheel has got to between its poses. Cubic: speed never jumps, even at a pose.
func _cycle(set_: Array, u: float) -> Dictionary:
	var n := set_.size(); var i := int(u * n) % n; var t := u * n - floorf(u * n); var a: Dictionary = set_[(i + n - 1) % n]; var b: Dictionary = set_[i]; var c: Dictionary = set_[(i + 1) % n]; var d: Dictionary = set_[(i + 2) % n]
	var o: Array[Quaternion] = (b.q as Array[Quaternion]).duplicate(); for k in P.bones: o[k] = (b.q[k] as Quaternion).spherical_cubic_interpolate(c.q[k], a.q[k], d.q[k], t)
	return {"q": o, "hips": (b.hips as Vector3).cubic_interpolate(c.hips, a.hips, d.hips, t)}
func _gait(way: String, run: float) -> Dictionary: var fast: Array = P.all["run" + way]; return _cycle(fast, wheel) if run > .99 else _mix(_cycle(P.all["walk" + way], wheel), _cycle(fast, wheel), run)
func _mix(a: Dictionary, b: Dictionary, w: float) -> Dictionary: return {"q": _blend(a.q, b.q, w), "hips": (a.hips as Vector3).lerp(b.hips, clampf(w, 0, 1))}

static func stride(sp: float, crouch: float) -> float:
	var s := remap(clampf(sp, WALK_AT, 6.0), WALK_AT, 6.0, STRIDES.x, STRIDES.y); if sp > 6: s = remap(minf(sp, 9.5), 6.0, 9.5, STRIDES.y, STRIDES.z)
	return lerpf(s, STRIDES.w, crouch)

## A shot: the gun jumps back and up, and a little to one side.
func shot(force: float):
	_squeeze = SQUEEZE; _pull = maxf(_pull, .6)
	_gp.vel += Vector3(0, .25, -2.1) * force / sqrt(heavy) * (1 - .35 * aim); _gr.vel += Vector3(randf_range(3.2, 4.4), randf_range(-1.1, 1.1), randf_range(-1.2, 1.2)) * force / sqrt(heavy) * (1 - .55 * aim)
func bump(p: Vector3, r := Vector3.ZERO): _gp.vel += p; _gr.vel += r

## A hit. blow: see "struck" in player.gd. High hits snap the head, low ones take the legs, and every one twists you a little.
func struck(blow: Vector3):
	var flat := Vector3(blow.x, 0, blow.z).limit_length(2.0); var force := flat.length(); if force < .01 or not blow.is_finite(): return
	var d := ry(-yaw) * flat; d = Vector3(-d.x, 0, -d.z); _blow = d; if dead: return
	var over := Vector3.UP.cross(d); var high := smoothstep(.9, 1.5, blow.y); var low := 1 - smoothstep(.4, .9, blow.y)
	_chest.vel += (over + Vector3.UP * randf_range(-.6, .6) * force) * HIT * (1 - .6 * low); _nod.vel += (over - Vector3.UP * randf_range(-.5, .5) * force) * HIT_HEAD * lerpf(.5, 1.1, high)
	var much := maxf(0, force - STUMBLE) + low * .5; _knees.vel.x += much * 3.2; _lean.vel += flat / force * much * 4.5
	bump(Vector3(-d.x * .5, -.5, d.z * .6) * force, Vector3(randf_range(-1.5, .5), randf_range(-1.2, 1.2), randf_range(-1.8, 1.8)) * force)
	for b in _soft: _soft[b].vel += over * 5.0

func update(dt: float):
	dt = clampf(dt, .0001, .1); rotation = Vector3(0, yaw, 0); position = Vector3.ZERO; var flat := Vector3(speed.x, 0, speed.z); var sp := flat.length(); var local := ry(-yaw) * flat; var v := Vector3(-local.x, 0, -local.z) # the skeleton looks the other way
	_slip.clear(); _events(dt); _reaching(dt); _armed = move_toward(_armed, 1.0 if gun_on else 0.0, dt * 6); _carry = lerpf(_carry, 1.0 if sprint and gun_on and load_t < 0 and away <= .02 else 0.0, ease_(11, dt)); var on_wall := wall != Vector3.ZERO and not ground and sp > 3; _wall_w = move_toward(_wall_w, 1.0 if on_wall else 0.0, dt * 6)
	var sliding := state == Player.S.SLIDE; _air = move_toward(_air, 0.0 if ground or on_wall else 1.0, dt * (9.0 if ground else 7.0)); var crouch := clampf((Hero.TALL - leg) / .40, 0, 1); _moving = lerpf(_moving, clampf(sp / 1.3, 0, 1), ease_(12, dt))
	_slid = move_toward(_slid, 1.0 if sliding else 0.0, dt * (6.5 if sliding else 4.5)); var lie := smoothstep(0, 1, _slid)
	var seen := HIT_SEEN if inside else 1.0; var thrown := _bent(_chest.step(Vector3.ZERO, dt) * seen); var nodding := _bent(_nod.step(Vector3.ZERO, dt) * (0.0 if inside else 1.0)); var give := clampf(_knees.step(Vector3.ZERO, dt).x, -.02, .22) * seen * (1 - _air) * (1 - lie)
	# 1 ---- the wheel: rolls with the ground, backwards when you walk backwards
	var to := atan2(v.x, v.z) if sp > .4 else 0.0; _back = absf(to) > (1.5 if _back else 1.95) if sp > .4 else _back; if _back and sp > .4: to = wrapf(to + PI, -PI, PI)
	if sliding: _back = false; to = atan2(v.x, v.z) # feet first, whichever way you look
	_way = lerp_angle(_way, to, ease_(13, dt)); _turn = wrapf(lerp_angle(_turn, _way, ease_(9, dt)), -PI, PI) if sliding else lerpf(_turn, clampf(_way * .55, -.85, .85), ease_(13, dt)); if ground or on_wall: wheel = fposmod(wheel + (-1.0 if _back else 1.0) * sp * dt / stride(sp, crouch), 1.0)
	_pace = lerpf(_pace, sp, ease_(11, dt)); var run := smoothstep(WALK_AT, RUN_AT, _pace); _backing = move_toward(_backing, 1.0 if _back else 0.0, dt * 7); var going := _gait("", run) if _backing < 1 else _gait("_back", run); if _backing > 0 and _backing < 1: going = _mix(going, _gait("_back", run), _backing)
	if crouch > .01: going = _mix(going, _cycle(P.all.crawl, wheel), crouch)
	var pose := _mix(_mix(_mix(P.all.stand, P.all.stand_gun, _armed), P.all.crouch, crouch), going, _moving)
	if _air > 0: pose = _mix(pose, _mix(P.all.rise, P.all.fall, smoothstep(3.0, -5.0, speed.y)), _air * _air * (3 - 2 * _air))
	if lie > 0: pose = _mix(pose, P.all.slide, lie)
	_q = pose.q.duplicate(); _hq = _hq.slerp(_q[_id.pelvis], ease_(13, dt)).normalized(); _q[_id.pelvis] = _hq # the back is heavy: it never snaps
	# 2 ---- the hips: on the legs, bouncing as gravity allows, leaning into every push
	var half := .5 * stride(sp, crouch) / maxf(sp, .5); var hop := GRAVITY * pow(half * .5, 2) / 8 # height of a hop that lasts half a step: twice as quick is a quarter as high
	var beat := cos(wheel * 2 * TAU); var bounce := (-beat * minf(hop, .06) * .5 * run + beat * .016 * (1 - run)) * _moving * (1 - _air) * (1 - crouch * .6)
	var dash := state == Player.S.DASH; var want := push * (LEAN_DASH if dash else LEAN) * (.35 if _air > .5 and not dash else 1.0) if not sliding and not dead else Vector3.ZERO
	if on_wall: want += wall * WALL_LEAN
	if want.length() > .0001: want *= LEAN_MOST * tanh(want.length() / LEAN_MOST) / want.length()
	var tilt := _lean.step(want, dt) * (.35 if inside else 1.0); var t := ry(-yaw) * tilt; t = Vector3(-t.x, 0, -t.z); var lean := Basis(Vector3.UP.cross(t).normalized(), t.length()) if t.length() > .0005 else Basis()
	var hips: int = _id.pelvis; var high := leg - lerpf(.035, .055, run) * _moving * (1 - _air) + bounce - _drop - give
	if lie > 0: lean = Basis(lean.get_rotation_quaternion().slerp(_slope(), lie)); high = lerpf(high, (P.all.slide.hips as Vector3).y + .08 + _below, lie)
	_G[0] = Transform3D(Basis(_q[0]), P.at[0]); _G[hips] = Transform3D(lean * ry(_turn * (1 - _air)) * _G[0].basis * Basis(_q[hips]), Vector3(0, high, -.045)); _q[hips] = (_G[0].basis.inverse() * _G[hips].basis).get_rotation_quaternion()
	if dead: _die(dt); return
	_dead_t = 0; _death = ""
	# 3 ---- the back unwinds what the hips turned, bends with your look, and the head looks where you look
	var hands := "gun" if gun_on else "sword"; for n in ["spine_02", "spine_03", "neck_01"]: _q[_id[n]] = (_q[_id[n]] as Quaternion).slerp((P.all.sword.q[_id[n]] as Quaternion).slerp(_gun_pose(n), _armed), lerpf(.85, .30, lie)) # upright, whatever the legs do
	var wind := clampf(_turn, -.9, .9); var straight := lean.get_rotation_quaternion().inverse().slerp(Quaternion.IDENTITY, lerpf(.55 if not gun_on else .15, 1, lie)) # the chest gives back most of the lean
	var bend := -pitch * (.25 if inside else 1.0); var side_on := 0.0 if not gun_on or dead or away > .02 or sprint or load_t >= 0 or not (gun.get_meta("at") as Dictionary).has("Stock") else SIDEWAYS; _side_on = lerpf(_side_on, side_on, ease_(11, dt)) # a stock goes against the shoulder, so that one goes back: with a square chest there is no room left for the arm behind the gun
	_back_bone("spine_01", _part(thrown, .25) * ry(-wind * .35 * (1 - _air) - _side_on * .25) * rx(bend * .12)); _back_bone("spine_02", _part(thrown, .35) * ry(-wind * .35 * (1 - _air) - _side_on * .35) * rx(bend * .20) * Basis(straight)); _back_bone("spine_03", _part(thrown, .40) * ry(-wind * .30 * (1 - _air) - _side_on * .40) * rx(bend * .22)); _back_bone("neck_01", rx(-pitch * .18))
	_back_bone("Head", Basis()); var look := Basis(nodding) * rx(-pitch * .92) * Basis(Vector3.BACK, CHEEK_TILT * _cheek()) * Basis(sk.get_bone_global_rest(_id.Head).basis.get_rotation_quaternion()); var H: int = _id.Head; _G[H].basis = Basis(_G[H].basis.get_rotation_quaternion().slerp(look.get_rotation_quaternion(), .9)); _q[H] = (_G[P.up[H]].basis.inverse() * _G[H].basis).get_rotation_quaternion()
	# the gun and the arms go wherever the head goes. Through your own eyes it is the other way round: your head has to be where the camera is, so the body moves
	var brow: Vector3 = _G[H].origin + rx(-pitch) * Vector3(0, .09, .09)
	if inside: var clear_ := .07 + .26 * smoothstep(.1, 1.1, -pitch); var up_ := clampf(eye - brow.y, 0, .45) * lie; position = ry(yaw) * Vector3(brow.x, 0, brow.z + clear_) + Vector3.UP * up_; brow = Vector3(brow.x, eye - up_, brow.z + clear_)
	_eye_at = brow
	# 4 ---- the feet
	_feet(dt, pose, lean, t, sp, lie)
	# 5 ---- the arms, and 6 the gun
	if hands == "sword": _sword(dt)
	else: _swing_w = 0; _gun(dt, sp)
	if hands == "sword": _had = false
	for n in LEFT: # a change of weapon takes the left arm along too, from wherever it was
		if _fetch > 0 and _left_from.has(n): _q[_id[n]] = (_left_from[n] as Quaternion).slerp(_q[_id[n]], 1 - smoothstep(0, 1, _fetch)); _bone(_id[n])
		_left_was[n] = _q[_id[n]]
	# 7 ---- softness: an arm that hangs free trails behind and swings
	for b in _soft:
		var s: Spring = _soft[b]; var q: Quaternion = _q[b]
		if gun_on or _swing_w > .05 or not _was.has(b): s.at = Vector3.ZERO; s.vel = Vector3.ZERO
		if _was.has(b) and not gun_on and _swing_w <= .05: var d: Quaternion = _was[b] * q.inverse(); d = -d if d.w < 0 else d; s.at = (s.at + Vector3(d.x, d.y, d.z) * 2 * SOFT[sk.get_bone_name(b)]).limit_length(.9)
		_was[b] = q; var o := s.step(Vector3.ZERO, dt); if o.length() > .001: _q[b] = Quaternion(o.normalized(), o.length()) * q
	for b in P.bones: sk.set_bone_pose_rotation(b, _q[b])
	for n in ["upperarm_l", "upperarm_r"]: sk.set_bone_pose_position(_id[n], P.at[_id[n]] + (_slip.get(_id[n], Vector3.ZERO) as Vector3))
	sk.set_bone_pose_position(hips, _G[0].affine_inverse() * _G[hips].origin); _grip(hands)

## Things that happen at a moment: landing jolts the gun.
func _events(dt: float):
	if not ground:
		_since += dt; _fell = minf(_fell, speed.y)
	else:
		if _since > .12:
			bump(Vector3(0, clampf(_fell * .09, -2.2, 0), 0), Vector3(clampf(_fell * .22, -4, 0), 0, 0))
		_since = 0; _fell = 0

static func _bent(v: Vector3) -> Quaternion: var a := v.length(); return Quaternion(v / a, HIT_MOST * tanh(a / HIT_MOST)) if a > .0005 else Quaternion.IDENTITY
static func _part(q: Quaternion, share: float) -> Basis: return Basis(Quaternion.IDENTITY.slerp(q, share))
func _bone(b: int): _G[b] = _G[P.up[b]] * Transform3D(Basis(_q[b]), P.at[b] + (_slip.get(b, Vector3.ZERO) as Vector3))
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

## Where this hand goes and which way its elbow points, so that the wrist bends as little as it can. loose: 1 when nothing has to be fired
func _settle(x: String, G: Transform3D, at: Transform3D, pole: Vector3, loose: float, dt: float) -> Array:
	if x == "r": loose *= 1 - _on # not while the finger is on the trigger
	var post: Array = gun.get_meta("handle" if x == "r" or not gun.has_meta("foregrip") else "foregrip"); var far_ := lerpf((SLIDE.x if not gun.has_meta("foregrip") else ROUND) if x == "l" else SNUG, SLIDE.y, smoothstep(0, 1, loose)); if x == "l": far_ *= 1 - smoothstep(0, .25, _load_w)
	var o := _G[_id["upperarm_" + x]].origin; var l0: float = _len["upperarm_" + x][0]; var l1: float = _len["upperarm_" + x][1]; var h := _id["hand_" + x] as int; var inv := sk.get_bone_global_rest(h).basis.orthonormalized().inverse(); var s := 1.0 if x == "l" else -1.0; var shared := x == "l" and not gun.has_meta("foregrip") # both hands on one handle turn together
	var put := func(v: Vector2) -> Transform3D: var b := Basis(post[0], v.x); return G * Transform3D(b, (post[1] as Vector3) - b * (post[1] as Vector3)) * at
	var point := func(v: Vector2, to: Transform3D) -> Vector3: return pole.rotated((to.origin - o).normalized(), v.y * s)
	var cost := func(v: Vector2) -> float:
		var to: Transform3D = put.call(v); var d := to.origin - o; var L := clampf(d.length(), absf(l0 - l1) + .02, (l0 + l1) * .999); var w := d.normalized(); var p: Vector3 = point.call(v, to); var e := (p - w * p.dot(w)).normalized(); var c := clampf((l0 * l0 + L * L - l1 * l1) / (2 * l0 * L), -1, 1)
		var f := (w * L - (w * c + e * sqrt(1 - c * c)) * l0).normalized(); var H := to.basis.orthonormalized() * inv; var bend := atan2(f.dot(H * Vector3.UP), f.dot(H * Vector3(s, 0, 0))); var side := asin(clampf(-f.dot(H * Vector3.BACK), -1, 1))
		return bend * bend + 4.0 * side * side + .10 * v.x * v.x + .05 * v.y * v.y + 1.5 * pow(maxf(0, -e.x * s), 2) + 1.2 * pow(maxf(0, e.y - .15), 2)
	var a: Vector2 = _slide[x]; if shared: a.x = (_slide.r as Vector2).x * (1 - smoothstep(0, .25, _load_w))
	if x == "l" and dt > 0: _loose = lerpf(_loose, smoothstep(LOOSEN.x, LOOSEN.y, cost.call(a) - cost.call(a - Vector2(GIVE.x, 0))) if shared else 0.0, ease_(25, dt)) # the gun is swinging round: the hand on top gives a little, and closes again after
	if shared: a.x -= GIVE.x * _loose * (1 - smoothstep(0, .25, _load_w))
	if dt > 0:
		var low := -.35 if x == "r" else -1.45; var high := ELBOW
		if x == "l" and _load_go <= 0 and load_t < 0 and away <= .02: low = .5 if shared else HANGS.x; high = lerpf(1.05, 1.3, _loose) if shared else HANGS.y # holding on: never across the body
		var gx: float = 0.0 if shared else cost.call(a + Vector2(.04, 0)) - cost.call(a - Vector2(.04, 0)); var gy: float = cost.call(a + Vector2(0, .04)) - cost.call(a - Vector2(0, .04)); var g := Vector2(gx, gy) / .08
		a -= (g * EASY * (1 + 2 * _load_go) * minf(dt, .03)).limit_length(.16)
		a = Vector2(a.x if shared else clampf(a.x, -far_ if x == "l" else -lerpf(far_, minf(far_, .02), _on), far_ if x == "l" else .02), clampf(a.y, low, high))
	if x == "l" and dt > 0: # loading, the elbow swings out with the hand, and back to where it was before
		var back := (load_t - Guns.CELL_START - Guns.CELL_EACH * load_n) / Guns.CELL_END if load_t >= 0 else -1.0
		if _load_go <= 0: _elbow = a.y; _elbow_back = 0
		elif load_t >= 0 and load_t < Guns.CELL_START: a.y = lerpf(_elbow, ELBOW_OUT, smoothstep(.15, 1, load_t / Guns.CELL_START)); _elbow_from = a.y; _elbow_back = 0
		elif load_t >= 0 and back < 0: _elbow_from = a.y; _elbow_back = 0
		else: _elbow_back = maxf(_elbow_back, smoothstep(0, .7, back)) if load_t >= 0 else move_toward(_elbow_back, 1, dt / .16); a.y = lerpf(_elbow_from, _elbow, _elbow_back)
	_slide[x] = a; var to: Transform3D = put.call(a)
	if shared: to.origin += to.basis.orthonormalized() * inv * Vector3.UP * GIVE.y * _loose
	return [to, point.call(a, to)]

## A left arm with nothing to hold, running: bent at the elbow, and forward when the right leg is.
func _pumping() -> Transform3D:
	var o := _G[_id.upperarm_l].origin; var l: Array = _len.upperarm_l; var go := clampf((_G[_id.foot_r].origin.z - _G[_id.foot_l].origin.z) * 1.1, -.75, .75) - .10; var up_ := rx(-go) * Vector3(.20, -1, 0).normalized(); var fore := rx(-go - 1.45 - .25 * go) * Vector3(-.16, -1, 0).normalized()
	var palm := (Vector3(-1, -.15, 0) - fore * Vector3(-1, -.15, 0).dot(fore)).normalized(); return Transform3D(Basis(fore, -palm, fore.cross(-palm)) * sk.get_bone_global_rest(_id.hand_l).basis.orthonormalized(), o + up_ * l[0] + fore * l[1])

## The skin of a wrist can't take a whole turn: the forearm turns along.
func _share_twist(x: String):
	var j: int = _id["lowerarm_" + x]; var k: int = _id["hand_" + x]; var tw := clampf(deg_to_rad(wrist(x).z), -2.2, 2.2); _G[j].basis = (Basis((_G[k].origin - _G[j].origin).normalized(), tw * .6) * _G[j].basis).orthonormalized()
	_q[j] = (_G[P.up[j]].basis.inverse() * _G[j].basis).get_rotation_quaternion(); _q[k] = (_G[j].basis.inverse() * _G[k].basis).get_rotation_quaternion()

## How a wrist is bent, in degrees: towards the palm or back, sideways, and twisted against the forearm.
func wrist(x: String) -> Vector3:
	var h: int = _id["hand_" + x]; var f: int = _id["lowerarm_" + x]; var R := sk.get_bone_global_rest(h).basis.orthonormalized(); var s := 1.0 if x == "l" else -1.0; var H := _G[h].basis.orthonormalized() * R.inverse()
	var along := H * Vector3(s, 0, 0); var palm := H * Vector3.DOWN; var thumb := H * Vector3.BACK; var d := (_G[h].origin - _G[f].origin).normalized(); var F := _G[f].basis.orthonormalized() * sk.get_bone_global_rest(f).basis.orthonormalized().inverse(); var q := Quaternion(along, d) if along.dot(d) > -.999 else Quaternion.IDENTITY
	return Vector3(rad_to_deg(atan2(-d.dot(palm), d.dot(along))), rad_to_deg(asin(clampf(-d.dot(thumb), -1, 1))), rad_to_deg((F * Vector3.DOWN).signed_angle_to(q * palm, d)))

func _feet(dt: float, pose: Dictionary, lean: Basis, t: Vector3, sp: float, lie: float):
	var W := sk.global_transform; var hips: Transform3D = _G[_id.pelvis]; var still := sp < .35 and ground; var body := hips; var h0: Vector3 = pose.hips; var flat_hips := Transform3D(Basis(pose.q[_id.pelvis]), Vector3.ZERO); var need := 0.0; var free := maxf(_air, _wall_w)
	free = maxf(free, lie)
	var sp_ := get_world_3d().direct_space_state if is_inside_tree() else null
	for s in ["l", "r"]:
		var F: Foot = feet[s]; var th: int = _id["thigh_" + s]; var cf: int = _id["calf_" + s]; var ft: int = _id["foot_" + s]
		var root := _G[0]; _G[_id.pelvis] = Transform3D(root.basis * Basis(pose.q[_id.pelvis]), Vector3(0, h0.y, 0)); _bone(th); _bone(cf); _bone(ft); var f := _G[ft]; _G[_id.pelvis] = hips # where the pose itself has the foot
		var turn := lerp_angle(_turn, _way, .5) * (1 - _air); var on := Transform3D(ry(turn) * f.basis, ry(_turn) * Vector3(f.origin.x, 0, 0) + ry(_way) * Vector3(0, 0, f.origin.z - hips.origin.z * .0) + Vector3(0, f.origin.y, hips.origin.z)); on.origin -= Vector3(t.x, 0, t.z) * leg * .45
		var hang := hips * (Transform3D(root.basis * Basis(pose.q[_id.pelvis]), Vector3(0, h0.y, 0)).affine_inverse() * f)
		var to := Transform3D(on.basis.get_rotation_quaternion().slerp(hang.basis.get_rotation_quaternion(), free), on.origin.lerp(hang.origin, free)); var down := clampf(1 - (f.origin.y - .06) / .10, 0, 1) * (1 - free)
		if (free < .5 or ground and lie <= 0) and sp_:
			var w := W * to.origin; var base := W.origin.y; var q := PhysicsRayQueryParameters3D.create(Vector3(w.x, base + .55, w.z), Vector3(w.x, base - .60, w.z), 1); var hit := sp_.intersect_ray(q); var g: float = hit.position.y - base if not hit.is_empty() and hit.normal.y > .5 else 0.0
			F.rise = lerpf(F.rise, g, ease_(30, dt)); to.origin.y = maxf(to.origin.y + F.rise * (1 - free), F.rise + .05)
			if not hit.is_empty() and hit.normal.y > .5: var n: Vector3 = W.basis.inverse() * (hit.normal as Vector3); var fit := Quaternion(Vector3.UP, n.normalized()); to.basis = Basis(Quaternion.IDENTITY.slerp(fit, down)) * to.basis
		if lie > 0 and sp_: # lying down, each heel rests on whatever is under it
			var w := W * to.origin; var hit := sp_.intersect_ray(PhysicsRayQueryParameters3D.create(w + Vector3.UP * .7, w + Vector3.DOWN * .9, 1)); if not hit.is_empty(): to.origin.y = lerpf(to.origin.y, hit.position.y - W.origin.y + maxf(f.origin.y, .07), lie)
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
			var leg_: float = (_len["thigh_" + s][0] + _len["thigh_" + s][1]) * .985; var top := W * (hips * P.at[th]) # a leg at full stretch lets go of the ground: that is the push-off
			if Vector2(F.spot.x - w.x, F.spot.z - w.z).length() > .34 or top.distance_to(Vector3(F.spot.x, lerpf(F.spot.y, w.y, .5), F.spot.z)) > leg_: F.held = false; F.done = true; F.off = was - w
			else: goal = Vector3(F.spot.x, lerpf(F.spot.y, w.y, .5), F.spot.z)
		elif F.held: F.held = false; F.off = was - w
		if down < .3 or still: F.done = false
		F.off *= exp(-13 * dt); F.at = goal + F.off; to.origin = W.affine_inverse() * F.at; if F.held: to.basis = ry(clampf(-twist if F.step >= 1 else 0.0, -.8, .8)) * to.basis
		# never through the knee's reach: the hips come down instead
		_bone(th); var d := to.origin - _G[th].origin; var longest: float = (_len["thigh_" + s][0] + _len["thigh_" + s][1]) * .985; var side := Vector2(d.x, d.z).length()
		if F.held and side < longest: need = maxf(need, _G[th].origin.y - (to.origin.y + sqrt(longest * longest - side * side)))
		var knee := (lean * ry(lerpf(_turn, _way, .4) * (1 - _air)) * Vector3(.10 if s == "l" else -.10, .12, 1)); knee = knee.normalized().lerp(Vector3(0, 1, .2), lie)
		_reach("thigh_" + s, "calf_" + s, "foot_" + s, to, knee); _bone(_id["ball_" + s])
	_drop = clampf(lerpf(_drop, _drop + need, ease_(22, dt)) if need > 0 else lerpf(_drop, 0, ease_(7, dt)), 0, .22)

func _arm(s: String): for n in ["clavicle_", "upperarm_", "lowerarm_", "hand_"]: _bone(_id[n + s])

func _sword(dt: float):
	var hold_: Array[Quaternion] = P.all.sword.q; var loose := _moving * (1 - _air) * .75
	for n in ["clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]: var b: int = _id[n]; _q[b] = hold_[b].slerp(_q[b], loose * .22)
	for n in ["clavicle_l", "upperarm_l", "lowerarm_l", "hand_l"]: var b: int = _id[n]; _q[b] = hold_[b].slerp(_q[b], maxf(maxf(loose, _air * .6), _slid))
	if away > .02: # the hand goes to the hip, where the sword hangs
		_arm("r"); var h := _G[_id.hand_r]; var to := Transform3D(h.basis, _G[_id.pelvis].origin + Basis(_G[_id.pelvis].basis.get_rotation_quaternion() * sk.get_bone_global_rest(_id.pelvis).basis.get_rotation_quaternion().inverse()) * AT_HIP); _reach("upperarm_r", "lowerarm_r", "hand_r", h.orthonormalized().interpolate_with(to.orthonormalized(), smoothstep(0, 1, away)), Vector3(-1, -.6, .3))
	if _fetch > 0:
		_arm("r"); var there := _G[_id.hand_r].orthonormalized(); var w := smoothstep(0, .85, 1 - _fetch); var hung := racked.interpolate_with(there * _in_palm, smoothstep(.3, 1, 1 - _fetch)); _reach("upperarm_r", "lowerarm_r", "hand_r", _on_the_way(there, w), Vector3(-1, -.6, -.3)); sword.transform = _G[_id.hand_r].orthonormalized().affine_inverse() * hung
	else: sword.transform = _in_palm
	# swings come from the library: how someone cuts is a performance, not physics
	if swing[0] != "": _last_swing = swing.duplicate()
	_swing_w = move_toward(_swing_w, 1.0 if swing[0] != "" else 0.0, dt * (14.0 if swing[0] != "" else 4.5)); if _swing_w <= 0: return
	var part := ["spine_02", "spine_03", "clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"].map(func(n): return _id[n]); var c: Array[Quaternion] = P.clip(_last_swing[0], _last_swing[1], part).q; var w := smoothstep(0, 1, _swing_w); for b in part: _q[b] = (_q[b] as Quaternion).slerp(c[b], w)

## Changing weapons, seen from outside: the hand has to get from your hip to your back, or the other way. It swings round your side.
const LEFT := ["clavicle_l", "upperarm_l", "lowerarm_l", "hand_l"]
const FETCH := .20              # seconds. The weapon has changed by then, this is only how it looks
var _fetch := 0.0               # from 1 to 0 while it is on its way
var _fetched := false
var _fetch_from := Transform3D()
var _to := Transform3D()         # where the gun will be when the hand has it
var _left_from := {}             # the left arm before the change, and as it was last frame
var _left_was := {}
var _in_palm := Transform3D()    # how the sword lies in the hand
var _let := 0.0                 # 1 when the left hand has let go
func _reaching(dt: float):
	if gun_on != _fetched: _fetched = gun_on; _fetch_from = _G[_id.hand_r].orthonormalized(); _left_from = _left_was.duplicate(); _fetch = 1.0 if swap > 0 and not inside and not dead else 0.0
	else: _fetch = move_toward(_fetch, 0, dt / FETCH)
	if inside or dead or swing[0] != "": _fetch = 0
## Where shots leave from. It must not depend on how far the hand has got.
func gun_place() -> Transform3D: return sk.global_transform * _to if _fetch > 0 and gun_on else gun.global_transform
func _on_the_way(to: Transform3D, w: float) -> Transform3D: var x := _fetch_from.interpolate_with(to, w); x.origin += Vector3(-.16, 0, .04) * sin(PI * w); return x
func _gun_pose(n: String) -> Quaternion: return (P.all.gun.q[_id[n]] as Quaternion).slerp(P.all.carry.q[_id[n]], _carry)
func _gun(dt: float, sp: float):
	# where it should be: a few places, and springs between them
	var mode := READY; if away > .02: mode = AWAY if inside else AWAY_SEEN
	elif load_t >= 0: mode = LOADING
	elif sprint: mode = RUNNING_SEEN if inside else RUNNING
	var near := _near_wall(); _blocked = near; var a := aim * aim * (3 - 2 * aim); var at := (mode[0] as Vector3).lerp(AIM[0], a if mode == READY else 0.0).lerp(AT_WALL[0], near); var turn := (mode[1] as Vector3).lerp(AT_WALL[1], near)
	if mode == READY and not (gun.get_meta("at") as Dictionary).has("Stock"): at.z += lerpf(ARMS_OUT.x, ARMS_OUT.y, a) * (1 - near)
	if mode == RUNNING or mode == RUNNING_SEEN or mode == AWAY_SEEN: var r := Basis.from_euler(mode[1]) * ((gun.get_meta("eye") as Vector3) - (hold.right_hold.at as Transform3D).origin); at = ((mode[0] as Vector3) + Vector3(r.x, r.y, -r.z)).lerp(AT_WALL[0], near)
	if mode == READY: at += CHEEK * _cheek() * (1 - near)
	# weight: it lags when you turn, and rocks with your steps. Nearly nothing while aiming
	var k := 1 - .85 * a; var dy := wrapf(yaw - _was_yaw, -PI, PI) / dt; var dp := (pitch - _was_pitch) / dt; _was_yaw = yaw; _was_pitch = pitch; turn += Vector3(clampf(-dp * .022, -.14, .14), clampf(-dy * .022, -.16, .16), clampf(dy * .012, -.1, .1)) * k * sqrt(heavy); at.x += clampf(dy * .0045, -.035, .035) * k
	var beat := wheel * TAU; var w := clampf(sp / 9.5, 0, 1) * (1 - _air) * k; if Moves.have(): w = 0; var D := _stir(sp); at += D[0] * k; turn += D[1] * k
	at += Vector3(cos(beat) * .011, -absf(sin(beat)) * .014, 0) * w; turn += Vector3(0, 0, cos(beat) * .02) * w; at.y += clampf(-speed.y * .002, -.02, .035) * _air * k
	var speed_ := clampf(17.0 / sqrt(heavy), 10, 24); _gp.speed = speed_; _gr.speed = speed_ * .9
	if not _had: _had = true; _gp.at = at; _gr.at = turn; _gp.vel = Vector3.ZERO; _gr.vel = Vector3.ZERO # it comes from where it was put away
	_gp.step(at, dt); _gr.step(turn, dt)
	var R := rx(-pitch * (1.0 if inside else 1 - .75 * _carry)); var ahead := Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3(0, 0, -1)); var eyes := _eye_at; var e: Vector3 = gun.get_meta("eye"); var m: Vector3 = gun.get_meta("muzzle"); var s := eyes + R * Vector3(-_gp.at.x, _gp.at.y, _gp.at.z); var b := R * ahead
	if far > 1: b = Basis.looking_at(eyes + R * Vector3(0, 0, far) - (s + b * (Vector3(m.x, m.y, 0) - Vector3(e.x, e.y, 0))), R * Vector3.UP)
	b = b * Basis.from_euler(Vector3(_gr.at.x, _gr.at.y, _gr.at.z)); var G := Transform3D(b.orthonormalized(), s - b * e); var E := Transform3D(R, eyes); if Moves.have(): G = _play(G, E, near, dt)
	# both hands must reach: the shoulders roll forward a little, and if that isn't enough the gun comes closer. Never the hands off the gun
	var give := .22 if inside else .05; var off := 0.0 if inside else smoothstep(.0, .8, away); _let = maxf(off, move_toward(_let, off, dt / .25)); off = smoothstep(0, 1, _let) # putting it on your back takes one hand: the left lets go
	var alone := not gun.has_meta("foregrip"); var swings := smoothstep(.15, .9, _carry) if alone and not Moves.have() else 0.0; off = maxf(off, swings) # so does running with something this small
	for n in ["clavicle_r", "clavicle_l"]: _q[_id[n]] = _gun_pose(n); _bone(_id[n])
	var L: Dictionary = _cells(dt) if not Moves.have() else _left_move(G, E); _left_now = L; var holds := {"r": hold.right_hold, "l": L}
	for i in 3: for x in ["r", "l"]:
		if holds[x].is_empty(): continue
		_bone(_id["upperarm_" + x]); var o := _G[_id["upperarm_" + x]].origin; var d := G * (holds[x].at as Transform3D).origin - o; var most: float = (_len["upperarm_" + x][0] + _len["upperarm_" + x][1]) * .97 + give + (maxf(off, smoothstep(.1, .8, _load_w)) * 1.5 if x == "l" else 0.0); if d.length() > most: G.origin -= d.normalized() * (d.length() - most)
	for x in ["r", "l"]:
		if holds[x].is_empty(): continue
		var i: int = _id["upperarm_" + x]; var stock := (gun.get_meta("at") as Dictionary).has("Stock"); var up_ := Vector3.UP * (0.0 if stock and x == "l" else SHRUG * a)
		if stock: up_ -= _G[_id.spine_03].basis.orthonormalized() * Vector3(0, 0, (DRAWN.x if x == "r" else DRAWN.y) * a)
		var d := G * (holds[x].at as Transform3D).origin - _G[i].origin - up_; var far_ := d.length() - ((_len["upperarm_" + x][0] + _len["upperarm_" + x][1]) * .97 as float)
		_slip[i] = _G[P.up[i]].basis.inverse() * (up_ + d.normalized() * clampf(far_, 0, give + DRAWN.y * a))
		var pole := R * Vector3(-.55 if x == "r" else .45, -1, -.25); var easy := _settle(x, G, holds[x].at, pole, (maxf(maxf(_carry, away), .5 if load_t >= 0 else 0.0) if not Moves.have() else 0.0 if inside or x == "r" and alone else maxf(_carry, away)), dt); var to: Transform3D = easy[0]; pole = easy[1]
		if x == "r" and _fetch > 0: # the hand sets off first, and the gun leaves your back to meet it
			_to = G; var got := smoothstep(0, .85, 1 - _fetch); var hung := racked.interpolate_with(G, smoothstep(.3, 1, 1 - _fetch)); _reach("upperarm_r", "lowerarm_r", "hand_r", _on_the_way(to.orthonormalized(), got), pole, .999); _share_twist(x); gun.transform = _G[_id.hand_r].orthonormalized().affine_inverse() * hung; continue
		if x == "r": gun.transform = (G.affine_inverse() * to).affine_inverse().orthonormalized() # it hangs on this hand, so it has to turn back as much as the hand slides
		if x == "l" and off > 0:
			var free: Transform3D; var at_: Vector3
			if swings > 0: free = _pumping(); at_ = Vector3(.25, -.2, -1)
			else:
				for n in ["upperarm_l", "lowerarm_l", "hand_l"]: _q[_id[n]] = P.all.sword.q[_id[n]]; _bone(_id[n])
				free = _G[_id.hand_l]; at_ = _G[_id.lowerarm_l].origin - _G[_id.upperarm_l].origin
			pole = pole.normalized().lerp(at_.normalized(), off); to = to.orthonormalized().interpolate_with(free.orthonormalized(), off)
		_reach("upperarm_" + x, "lowerarm_" + x, "hand_" + x, to, pole, .999); _share_twist(x)

## 1 when your cheek is on the stock. Through your own eyes the sight has to be right in front of you instead, and there is no neck to see.
func _cheek() -> float: return aim * aim * (3 - 2 * aim) if gun_on and not inside and load_t < 0 and away <= .02 and (gun.get_meta("at") as Dictionary).has("Stock") else 0.0
## The barrel would poke into something: pull the gun in and point it up. Measured from where the gun would be, so it can't flicker.
func _near_wall() -> float:
	if not is_inside_tree(): return 0
	var W := global_transform; var f := W.basis * (Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD); var o := W * Vector3(.08, eye - .08, 0); var long: float = .30 + absf((gun.get_meta("muzzle") as Vector3).z); var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + f * long, 1))
	return 0.0 if h.is_empty() else clampf((long - o.distance_to(h.position)) / .28, 0, 1)

# Wrists. A hand is not glued to the gun at one angle: it slides round the handle, and the elbow swings out, until the wrist is comfortable
const SLIDE := Vector2(.30, 1.35) # how far round the handle it may go, in radians: ready to shoot, and carrying the gun
const ROUND := .55              # and the left hand on a foregrip, which is the same all the way round
const HANGS := Vector2(0, .5)   # the elbow of that arm: straight down, and how far it may swing out
const SNUG := .10                # the same for the trigger hand, ready to shoot: any further and the fingers no longer fit what they hold
const LOOSEN := Vector2(.4, 1.0) # how much the left wrist has to gain before that hand loosens on a shared handle, and when it is all the way loose
const GIVE := Vector3(.30, .010, .18) # then it turns this far round the handle, in radians, lifts this much, in metres, and its fingers open by this share
const ELBOW := 1.45              # how far the elbow may swing out
const EASY := 8.0                # how quickly they settle
var _slide := {"r": Vector2.ZERO, "l": Vector2.ZERO} # round the handle, and the elbow
var _elbow := 0.0                # the left one, holding the gun
var _elbow_from := 0.0
var _elbow_back := 0.0
const ELBOW_OUT := 1.1          # where it is most comfortable with a cell in the hand
# The trigger finger rests on the trigger when you could shoot, pulls it with every shot, and lies along the gun the rest of the time
const SQUEEZE := .16             # a shot holds the trigger this long, so automatic fire keeps it back
var firing := false              # you are holding the button down and it shoots
var _on := 0.0
var _pull := 0.0
var _squeeze := 0.0
func _finger(dt: float):
	_squeeze -= dt; var want := gun_on and not dead and load_t < 0 and away <= .02 and _fetch <= 0 and not sprint and _blocked < .3
	_on = move_toward(_on, 1.0 if want else 0.0, dt / (.12 if want else .06)); _pull = move_toward(_pull, 1.0 if want and (firing or _squeeze > 0) else 0.0, dt / (.03 if firing or _squeeze > 0 else .09))
	var o := smoothstep(0, 1, _on); Gear.pull(gun, o, _pull * o); var R: Dictionary = hold.right_hold; if not R.has("on"): return
	var round_ := smoothstep(.35, .9, absf((_slide.r as Vector2).x)) # with the hand turned round the handle to run, the gun isn't beside the finger any more: it holds on like the next one
	for b in R.on:
		var n := sk.get_bone_name(b); var m := sk.find_bone(n.replace("index", "middle")); var like: Quaternion = Quaternion(sk.get_bone_rest(b).basis.orthonormalized()) * Quaternion(sk.get_bone_rest(m).basis.orthonormalized()).inverse() * (R.bend[m] as Quaternion)
		sk.set_bone_pose_rotation(b, (R.side[b] as Quaternion).slerp(like, round_).slerp(R.on[b], o).slerp(R.pull[b], _pull * o))
var _blocked := 0.0              # by a wall in front
var _side_on := 0.0
var _left_now := {}              # what the left hand does this frame

## Loading by hand. The spent cells jump out, then the left hand takes one cell after another from your belt and pushes it into the side.
const BELT := Vector3(-.13, -.36, .16)   # where the cells come from, seen from the gun: left, down, back
const LINED_UP := Vector3(-.105, -.004, 0) # right in front of its hole
var _loose := 0.0                # 1 when the left hand lies loosely over the other one
var _load_w := 0.0               # 1 when the hand has left its hold
var _load_at := Vector3.ZERO     # where it is, as the place of the cell it holds
var _shown_full := -1.0
## The cells in the gun: how many glow, and the spent ones jumping out.
func _spent(t: float):
	if ceilf(full) != _shown_full or t >= 0: _shown_full = ceilf(full); Gear.cells(gun, _shown_full)
	for i in seats.size():
		var c: Node3D = gun.get_node("Cell%d" % i); c.transform = Transform3D(Basis(), seats[i]); c.visible = true
		if t < 0 or i < load_from or ceilf(full) > i and t > .05: continue
		var d := t - .05 - .03 * (i - load_from); c.visible = d < .30 # thrown out by a spring
		if d > 0: c.transform = Transform3D(Basis(Vector3(0, 0, 1), 7.0 * d) * Basis(Vector3(0, 1, 0), 3.0 * d * (i - load_from - 1)), seats[i] + Vector3(-1.5 * d, .9 * d - 7.0 * d * d, 0))

func _cells(dt: float) -> Dictionary:
	var t := load_t; var here: Dictionary = hold.left_hold; var H: Dictionary = hold.mag_hold; var new_: Node3D = gun.get_node("CellHand"); new_.visible = false; _load_w = move_toward(_load_w, 0, dt / .24); var flat := 0.0
	_spent(t)
	if t >= 0 and load_n > 0 and not H.is_empty():
		var S := Guns.CELL_START; var E := Guns.CELL_EACH; var k := clampi(int((t - S) / E), 0, load_n - 1); var u := (t - S - k * E) / E; u = u * .88 / Guns.CELL_IN if u < Guns.CELL_IN else .88 + (u - Guns.CELL_IN) * .12 / (1 - Guns.CELL_IN); var to: Vector3 = seats[mini(load_from + k, seats.size() - 1)]; var before: Vector3 = seats[mini(load_from + maxi(k - 1, 0), seats.size() - 1)]; var out := 0.0
		if t < S + .30 * E: _load_at = to + BELT; _load_w = maxf(_load_w, smoothstep(.03, S + .30 * E, t)) # from the foregrip to the belt
		elif u < .36: var v := smoothstep(0, .36, u); _load_at = before.lerp(to + BELT, v) + Vector3(-.10, 0, 0) * sin(PI * v) # back for the next one, clear of the gun
		elif u < .70: var v := smoothstep(.36, .70, u); _load_at = (to + BELT).lerp(to + LINED_UP, v) + Vector3(-.05, 0, .02) * sin(PI * v)
		else: var v := clampf((u - .70) / (.88 - .70), 0, 1); _load_at = (to + LINED_UP).lerp(to, v * v)
		if t >= S + .30 * E: _load_w = 1.0 if t < S + load_n * E else maxf(0, 1 - smoothstep(S + load_n * E, S + load_n * E + Guns.CELL_END, t))
		flat = smoothstep(.70, .80, u) if u < 1 else 1.0; if k > 0: flat = maxf(flat, 1 - smoothstep(.0, .18, u)) # the fingers open so the palm can push it home
		new_.visible = u > .33 and u < .88; new_.position = _load_at
		var home := k if u >= .88 else k - 1; if home > _home: bump(Vector3(.55, 0, 0), Vector3(0, -1.0, .9)) # you feel it in the gun
		_home = home
	else: _home = -1
	if _load_w <= 0 or here.is_empty() or H.is_empty(): return here
	var go := _load_w * _load_w * (3 - 2 * _load_w); var there: Transform3D = H.at; there.origin += _load_at; var x := (here.at as Transform3D).orthonormalized().interpolate_with(there.orthonormalized(), go); x.origin += Vector3(-.07, -.03, 0) * sin(PI * go); var mix := {}
	for b in H.bend: mix[b] = (here.bend[b] as Quaternion).slerp((H.bend[b] as Quaternion).slerp(Quaternion(sk.get_bone_rest(b).basis.orthonormalized()), flat), go)
	return {"at": x, "bend": mix}
var _home := -1

func _grip(hands: String):
	if hands == "gun":
		for h in [hold.right_hold, _left_now]: if not h.is_empty(): for b in h.bend: sk.set_bone_pose_rotation(b, h.bend[b])
		_finger(get_process_delta_time())

	elif _fingers != hands: var c := P.clip("Sword_Hold", 0.0); for b in sk.get_bone_count(): if b not in P.bones and not "leaf" in sk.get_bone_name(b): sk.set_bone_pose_rotation(b, c.q[b])
	_fingers = hands

func _die(dt: float):
	_dead_t += dt; if _death == "": _death = P.falls["on" if _blow.z > 0 else "back"].pick_random() # hit from behind you fall on your face
	var c := P.clip(_death, _dead_t); for b in P.bones: sk.set_bone_pose_rotation(b, c.q[b])
	sk.set_bone_pose_position(_id.pelvis, _G[0].affine_inverse() * c.hips);

# ---- moves of the hands, see moves.gd
const IN_STEP := .27             # where in a turn of the wheel the clips of walking and running begin
const STIR := .8                 # how much of their breathing and walking the gun gets while it's ready to shoot
const SIDE_ON := Vector2(.55, -.72) # he loads from below and turns the belly of his gun up. Ours loads from the left, so that side turns towards you: turned left, rolled back
const CLOSER := Vector3(-.05, -.03, .10)
var _clip := {}                  # the moment shown
const OPENS := .45             # by then the fingers of a hand that leaves are open. They are the last to close when it comes back
const LIMP := .22              # an open hand isn't flat: this much of the grip stays in the fingers
const CLEAR := .05             # and it goes this far off the gun first, in metres, back of the hand ahead
const PINCH := .029            # the fingers stay this far out of the hole, and the cell slides in the last bit by itself
var _free := 0.0                 # 1 when the left hand follows the clip, 0 when it holds the gun
var _load_go := 0.0
var _load_was := 0.0             # the last moment of loading, to come back from
static var _fits := {}
func _kind() -> String: return "Rifle" if gun.has_meta("foregrip") else "Pistol"
## Our gun in the place of his: pointing the same way, with the handle in the same hand.
func _fit(c: Transform3D, kind: String) -> Transform3D:
	if not _fits.has(kind): var I := Moves.at(kind + "Idle", 0, false); var B := Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3(0, 0, -1)); _fits[kind] = Transform3D(B, (I.gun as Transform3D).affine_inverse() * (I.hand_r as Transform3D).origin - B * (hold.right_hold.at as Transform3D).origin)
	return c * (_fits[kind] as Transform3D)
## Breathing and walking: how far the gun strays from where it is held. Place, then turn.
func _stir(sp: float) -> Array:
	var n := _kind(); var I: Transform3D = Moves.at(n + "Idle", 0, false).gun; var c: Transform3D = Moves.at(n + "Idle", fposmod(_clock, Moves.length(n + "Idle")), false).gun; var walk := clampf(sp / 5.0, 0, 1) * (1 - _air)
	if walk > 0: c = c.interpolate_with(Moves.at(n + "Walk", fposmod(wheel + IN_STEP, 1) * Moves.length(n + "Walk"), false).gun, walk)
	var d := c.origin - I.origin; var q := (I.basis.inverse() * c.basis).get_euler(); return [Vector3(-d.x, d.y, d.z) * STIR, Vector3(-q.x, q.y, -q.z) * STIR]
var _clock := 0.0
## Running, loading, and changing weapons: the whole gun goes where the clip has it. G: where it would be otherwise
func _play(G: Transform3D, E: Transform3D, near: float, dt: float) -> Transform3D:
	var n := _kind(); var c := Moves.at(n + "Idle", 0); _clock += dt; _free = 0; var go := 0.0
	var run := smoothstep(0, 1, _carry) * (1 - near) if inside or n == "Pistol" else 0.0 # a long gun looks better across your chest, from outside
	if run > .002: c = Moves.at(n + "Run", fposmod(wheel + IN_STEP, 1) * Moves.length(n + "Run")); G = G.interpolate_with(E * _fit(c.gun, n), run)
	_load_go = move_toward(_load_go, 1.0 if load_t >= 0 else 0.0, dt / .16); go = smoothstep(0, 1, _load_go)
	if load_t >= 0: _load_was = load_t
	if go > 0: c = _loading(_load_was); var up_: Transform3D = c.gun; up_ = Transform3D(Basis(Vector3.UP, SIDE_ON.x * go) * up_.basis * Basis(Vector3.BACK, SIDE_ON.y * go), up_.origin + CLOSER * go); G = G.interpolate_with(E * _fit(up_, "Shotgun"), go)
	if inside and swap > 0 and gun_on: # seen from outside it goes over your shoulder, onto your back
		if swap > .5: c = Moves.at(n + "Away", (1 - swap) * 2 * .52); G = G.interpolate_with(E * _fit(c.gun, n), smoothstep(0, .25, 1 - swap))
		else: c = Moves.at(n + "Draw", lerpf(.10, Moves.length(n + "Draw") * .9, 1 - swap * 2)); G = G.interpolate_with(E * _fit(c.gun, n), smoothstep(0, .25, swap))
		_free = _off_hold(c, n)
	_clip = c; return G.orthonormalized()
## 1 when his left hand has left the gun.
func _off_hold(c: Dictionary, kind: String) -> float: var I := Moves.at(kind + "Idle", 0, false); return smoothstep(.015, .09, ((c.gun as Transform3D).affine_inverse() * (c.hand_l as Transform3D).origin).distance_to((I.gun as Transform3D).affine_inverse() * (I.hand_l as Transform3D).origin))
## Loading, cell by cell: how he loads a shotgun. Gun up, one cell after another, and back the same way.
func _loading(t: float) -> Dictionary:
	var S := Guns.CELL_START; var E := Guns.CELL_EACH; var L := Moves.length("ShotgunReloadStart"); if t < S: return Moves.at("ShotgunReloadStart", t / S * L)
	if t < S + E * load_n: return Moves.at("ShotgunReloadShell", fposmod((t - S) / E, 1.0) * Moves.length("ShotgunReloadShell"))
	return Moves.at("ShotgunReloadStart", (1 - clampf((t - S - E * load_n) / Guns.CELL_END, 0, 1)) * L)
## The left hand: on its hold, or where the clip has it. Pushing a cell home, it goes by the hole in our gun instead.
func _left_move(G: Transform3D, E: Transform3D) -> Dictionary:
	var here: Dictionary = hold.left_hold; var c := _clip; var new_: Node3D = gun.get_node("CellHand"); new_.visible = false; _spent(load_t); var at := (G.affine_inverse() * E * (c.hand_l as Transform3D)).orthonormalized(); var t := _load_was; var S := Guns.CELL_START; var each := Guns.CELL_EACH; var k := -1; var pinch: Transform3D = (hold.mag_hold.at as Transform3D).orthonormalized(); var fold := 0.0; var held := 0.0 # a cell between his fingers: the way it goes into our gun
	if _load_go > 0:
		_free = 1.0; var u := (t - S) / each
		if u < 0: _free = smoothstep(.02, S * .95, t)
		elif u >= load_n: _free = 1 - smoothstep(0, .95, (t - S - each * load_n) / Guns.CELL_END)
		else:
			k = int(u); u -= k; var hole := Transform3D(Basis(), (seats[mini(load_from + k, seats.size() - 1)] as Vector3) + Vector3(-.11 * (1 - smoothstep(.36, Guns.CELL_IN, u)), 0, 0)); var w := smoothstep(.12, .40, u) * (1 - smoothstep(Guns.CELL_IN + .04, .90, u))
			var off_ := Transform3D(Basis(), Vector3(-PINCH * smoothstep(Guns.CELL_IN - .14, Guns.CELL_IN, u) - .05 * smoothstep(Guns.CELL_IN, Guns.CELL_IN + .12, u) * (1 - smoothstep(.85, 1, u)), 0, 0)); at = off_ * at.interpolate_with(hole * pinch, w); fold = smoothstep(.36, .50, u) * (1 - smoothstep(.78, .95, u)); held = smoothstep(.0, .10, u) * (1 - smoothstep(Guns.CELL_IN + .02, .85, u)); new_.visible = u > .04 and u < Guns.CELL_IN and load_t >= 0; new_.transform = off_.affine_inverse() * at * pinch.affine_inverse()
		_free = minf(_free, smoothstep(0, 1, _load_go))
		var home := k if k >= 0 and u >= Guns.CELL_IN else k - 1 if k >= 0 else -1; if home > _home and load_t >= 0: bump(Vector3(.4, 0, 0), Vector3(0, -.8, .7)) # you feel it in the gun
		_home = home
	_load_w = _free; var mix := {}; var open := smoothstep(0, OPENS, _free); var wait := OPENS * (.7 if gun.has_meta("foregrip") else .5); var go := smoothstep(wait, 1, _free) # fingers all the way round a foregrip need longer
	for b in here.bend: var n := sk.get_bone_name(b); var q: Quaternion = here.bend[b]; mix[b] = q.slerp((c.bend.get(n, q) as Quaternion).slerp(q, LIMP * (1 - held)).slerp(hold.mag_hold.bend.get(b, q), held), open) if _free > 0 else q.slerp(sk.get_bone_rest(b).basis.get_rotation_quaternion(), GIVE.z * _loose)
	if fold > 0: for i in ["1", "2", "3"]: var m := sk.find_bone("middle_0%s_l" % i); var n := sk.find_bone("ring_0%s_l" % i); mix[m] = (mix[m] as Quaternion).slerp(Quaternion(sk.get_bone_rest(m).basis.orthonormalized()) * Quaternion(sk.get_bone_rest(n).basis.orthonormalized()).inverse() * (mix[n] as Quaternion), fold) # the longest finger folds away, or it would hit the edge of the hole
	if _free >= 1: return {"at": at, "bend": mix}
	var from := (here.at as Transform3D).orthonormalized(); var x := from.interpolate_with(at, go); var palm := from.basis * sk.get_bone_global_rest(_id.hand_l).basis.orthonormalized().inverse() * Vector3.DOWN
	x.origin -= palm * CLEAR * sin(PI * sqrt(smoothstep(wait - .22, 1, _free))); return {"at": x, "bend": mix}
## The ground under you, so you lie along a hill and not through it.
func _slope() -> Quaternion:
	var o := global_position; var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3.UP * .6, o + Vector3.DOWN * .8, 1)); var n: Vector3 = sk.global_basis.orthonormalized().inverse() * (h.normal as Vector3) if not h.is_empty() and h.normal.y > .5 else Vector3.UP
	_below = lerpf(_below, clampf(h.position.y - o.y, -.5, .3) if not h.is_empty() else 0.0, .4); _lie = _lie.slerp(n, .15).normalized(); return Quaternion(Vector3.UP, _lie)
var _lie := Vector3.UP
var _below := 0.0               # the ground, against where the body is
