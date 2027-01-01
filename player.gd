class_name Player extends CharacterBody3D
## First-person movement. Every number worth tuning is in this block.

const WALK := 6.0
const SPRINT := 9.5
const CROUCH := 3.0
const GRAVITY := 22.0
const JUMP := 8.0
const DOUBLE_TAP := 0.30        # seconds allowed between taps
const BUFFER := 0.13            # early jump/dash presses still count
const COYOTE := 0.12            # late jumps off a ledge still count
const STAMINA_MAX := 3.0
const STAMINA_REGEN := 0.45     # bars per second (steam rig: slow and steady)
const DASH_SPEED := 18.0
const DASH_TIME := 0.22
const DASH_JUMP := Vector2(17.0, 7.5)   # forward, up
const DOWN_DASH := 28.0
const WALL_JUMP := Vector2(8.5, 9.5)    # away from the wall, up
const WALL_SLIDE := 4.0
const SLIDE_MIN := 6.8
const SLIDE_MAX := 26.0
const SLIDE_FRICTION := 2.4
const MANTLE_REACH := 2.6
const MANTLE_GLIDE := 13.0
const RIDE_WITH := 22.0         # with the flow
const RIDE_AGAINST := 13.0
const GRAB_RANGE := 3.4
const CLIMB := 6.5
const HP_MAX := 100.0
const HEAL_WAIT := 5.0          # seconds without being hit before health comes back
const HEAL := 14.0              # health per second

enum S { NORMAL, DASH, SLIDE, MANTLE, RIDE, CLIMB }

signal moved(name: String)
signal was_hurt(from: Vector3)
signal struck(blow: Vector3)    # for the body: which way it knocks you, longer is harder. Up is how high it landed
signal died

var state := S.NORMAL
var stamina := STAMINA_MAX
var sprinting := false
var hp := HP_MAX
var dead := false
var zoom := 1.0
var lunge_t := 0.0
var _safe := 0.0                # cannot be hurt while this is above zero
var _hurt_at := -99.0
var lines: Array = []           # filled in by the world: {curve, len, rope}
var sens := 0.0022
var base_fov := 90.0
var cam_fx := true

var cam: Camera3D
var head: Node3D
var _shape: CapsuleShape3D
var _col: CollisionShape3D
var _clock := 0.0
var _last_fwd := -9.0
var _last_crouch := -9.0
var _jump_buf := 0.0
var _dash_buf := 0.0
var _coyote := 0.0
var _dash_t := 0.0
var _dash_dir := Vector3.ZERO
var _dash_air := false
var _air_dash := 1
var _air_jump := 1
var _wall_jumps := 0
var _slide_boost_at := -9.0
var _m_from: Vector3
var _m_to: Vector3
var _m_t := 0.0
var _m_speed := 0.0
var _line: Dictionary
var _s := 0.0
var _ride_dir := 1.0
var _ride_v := 0.0
var _grab_at := -9.0
var _was_floor := true
var _fall := 0.0
var _dip := 0.0
var _tilt := 0.0
var _bob := 0.0
var _eye := 1.62
var _dip_v := 0.0
var heft := 1.0                 # what you carry slows you down, see weapons.gd
var _eye_v := 0.0
var _cam_at := Vector3(0, 1.62, 0)
var _cam_v := Vector3.ZERO
var face := Vector3.INF         # where your own body's eyes are, from its feet. Set by avatar.gd
func rotation_basis() -> Basis: return Basis(Vector3.UP, rotation.y)
var _step := 0.0
var _snd := {}

func _ready():
	_shape = CapsuleShape3D.new(); _shape.radius = .38; _shape.height = 1.8
	_col = CollisionShape3D.new(); _col.shape = _shape; _col.position.y = .9; add_child(_col)
	head = Node3D.new(); add_child(head); cam = Camera3D.new(); cam.near = .06; cam.far = 600; head.add_child(cam); cam.current = true
	collision_layer = 4; collision_mask = 1; floor_max_angle = deg_to_rad(48); floor_snap_length = .5; floor_stop_on_slope = true; max_slides = 6
	for k in ["jump", "dash", "land", "step", "grab"]: _snd[k] = _noise(k)
	_snd.wind = _wind()

func _unhandled_input(e):
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(-e.relative.x * sens * zoom, -e.relative.y * sens * zoom)

func look(yaw: float, pitch: float):
	rotation.y += yaw; head.rotation.x = clampf(head.rotation.x + pitch, -1.5, 1.5)

func spend(n: float) -> bool:
	if stamina + .001 < n: moved.emit("No stamina"); return false
	stamina -= n; return true

func say(s: String, snd := "", pitch := 1.0):
	moved.emit(s)
	if snd != "": _snd[snd].pitch_scale = pitch * randf_range(.93, 1.07); _snd[snd].play()

func grounded() -> bool: return is_on_floor()
func low() -> bool: return _shape.height < 1.5
func eyes() -> Vector3: return global_position + Vector3.UP * _eye
func hspeed() -> float: return Vector2(velocity.x, velocity.z).length()

func teleport(p: Vector3, yaw := 0.0):
	global_position = p; velocity = Vector3.ZERO; rotation.y = yaw; head.rotation.x = 0; _set_h(1.8)
	state = S.NORMAL; stamina = STAMINA_MAX; sprinting = false; hp = HP_MAX; dead = false; _safe = .5

func end_sprint():
	## a sprint attack spends the sprint: double-tap again for the next one
	sprinting = false; _last_fwd = -9.0; var v := Vector3(velocity.x, 0, velocity.z).limit_length(WALK); velocity.x = v.x; velocity.z = v.z

func hurt(dmg: float, from: Vector3, push := 1.0):
	if dead or _safe > 0 or state == S.DASH: return # a dash goes straight through attacks
	hp -= dmg; _hurt_at = _clock; _safe = .35; was_hurt.emit(from); _snd.land.volume_db = -3; _snd.land.play()
	var d := global_position - from; var high := -d.y; d.y = 0; d = d.normalized()
	struck.emit(d * clampf(push * .6 + dmg * .025, .4, 2.0) + Vector3.UP * (minf(high, 1.7) if high > .3 else 1.25)) # whoever swings at you stands on the ground, and hits your chest
	if state in [S.RIDE, S.CLIMB]: _let_go(Vector3.ZERO)
	if state != S.MANTLE: velocity += d * 5.5 * push + Vector3.UP * (2.5 * minf(push, 2.0) if is_on_floor() else 1.0)
	if hp <= 0: hp = 0; dead = true; sprinting = false; died.emit()

func _physics_process(dt):
	_clock += dt; _safe -= dt; lunge_t -= dt
	if dead: velocity.x = move_toward(velocity.x, 0, 14 * dt); velocity.z = move_toward(velocity.z, 0, 14 * dt); velocity.y -= GRAVITY * dt; move_and_slide(); _eye = lerpf(_eye, .35, 1 - exp(-5 * dt)); head.position.y = _eye; head.rotation.z = lerpf(head.rotation.z, .5, 1 - exp(-4 * dt)); return
	if _clock - _hurt_at > HEAL_WAIT: hp = minf(HP_MAX, hp + HEAL * dt)
	_jump_buf -= dt; _dash_buf -= dt; _coyote -= dt
	if state != S.DASH: stamina = minf(STAMINA_MAX, stamina + STAMINA_REGEN * dt)
	var iv := Inp.vec()
	var wish := (global_basis * Vector3(iv.x, 0, iv.y)); wish.y = 0; wish = wish.normalized() * minf(1.0, iv.length())
	# double-tap forward, then keep holding: slides, jumps and tricks never cancel it
	if Inp.tap("fwd"):
		if _clock - _last_fwd < DOUBLE_TAP and not sprinting: sprinting = true; say("Sprint")
		_last_fwd = _clock
	if not Inp.held("fwd"): sprinting = false
	if Inp.tap("jump"): _jump_buf = BUFFER
	if Inp.tap("dash"): _dash_buf = BUFFER
	if Inp.tap("crouch"):
		if state == S.NORMAL and not is_on_floor() and _clock - _last_crouch < DOUBLE_TAP and spend(.5):
			velocity = Vector3(velocity.x * .6, -DOWN_DASH, velocity.z * .6); say("Down dash", "dash", .7)
		_last_crouch = _clock
	if Inp.tap("grab"):
		if state in [S.RIDE, S.CLIMB]: _let_go(Vector3.ZERO)
		else: _try_grab()
	match state:
		S.NORMAL: _normal(dt, wish)
		S.DASH: _dash(dt)
		S.SLIDE: _slide(dt, wish)
		S.MANTLE: _mantle(dt)
		S.RIDE: _ride(dt)
		S.CLIMB: _climb(dt)
	_feel(dt, iv)

func _refresh_air():
	_air_dash = 1; _air_jump = 1; _wall_jumps = 0

func _normal(dt, wish: Vector3):
	var floor_now := is_on_floor()
	var crouch := Inp.held("crouch")
	if floor_now:
		_coyote = COYOTE; _refresh_air()
	var hv := Vector3(velocity.x, 0, velocity.z)
	var target := (SPRINT if sprinting else WALK) * heft
	if crouch and floor_now: target = CROUCH
	if floor_now:
		var slope := acos(clampf(get_floor_normal().y, -1, 1))
		if crouch and (hv.length() > SLIDE_MIN or (slope > .2 and hv.length() > 2.0)): _start_slide(hv); return
		_set_h(1.25 if crouch or _blocked_above() else 1.8)
		if lunge_t <= 0: hv = hv.move_toward(wish * target, (62.0 if hv.length() <= target + .5 else 26.0) * dt)
	else:
		_set_h(1.25 if crouch or _blocked_above() else 1.8)
		# steering in the air never costs you speed
		if wish.length() > .1:
			var keep := maxf(hv.length(), minf(target, WALK + 1.0) if hv.length() < WALK else hv.length())
			hv = hv.move_toward(wish * keep, 24.0 * dt).limit_length(keep)
		velocity.y -= GRAVITY * dt
	velocity.x = hv.x; velocity.z = hv.z
	var wall := Vector3.ZERO if floor_now else _wall()
	if wall != Vector3.ZERO and velocity.y < -WALL_SLIDE and velocity.y > -DOWN_DASH * .8 and wish.dot(-wall) > .2:
		velocity.y = -WALL_SLIDE; moved.emit("Wall slide")
	if not floor_now and Inp.held("fwd") and velocity.y < 5.5 and _try_mantle(): return
	if _jump_buf > 0: _jump(wall, wish, hv)
	if _dash_buf > 0: _start_dash(wish, floor_now)
	if state == S.NORMAL: move_and_slide()

func _jump(wall: Vector3, wish: Vector3, hv: Vector3):
	if _coyote > 0:
		velocity.y = JUMP; _coyote = 0; _jump_buf = 0; say("Jump", "jump")
	elif wall != Vector3.ZERO:
		_jump_buf = 0
		if _wall_jumps == 0 or spend(.5):
			var along := hv - wall * hv.dot(wall)
			var out := wall * WALL_JUMP.x + along * .9
			velocity = Vector3(out.x, WALL_JUMP.y, out.z); _wall_jumps += 1; say("Wall jump", "jump", 1.25)
	elif _air_jump > 0:
		_jump_buf = 0
		if spend(1):
			_air_jump -= 1; velocity.y = JUMP
			if wish.length() > .1:
				var v := wish.normalized() * maxf(hv.length(), WALK); velocity.x = v.x; velocity.z = v.z
			say("Double jump", "jump", 1.45)

func _start_dash(wish: Vector3, on_floor: bool):
	if not on_floor and _air_dash <= 0: return
	_dash_buf = 0
	if not spend(1): return
	_dash_dir = (wish if wish.length() > .1 else -global_basis.z).normalized()
	_dash_air = not on_floor
	if _dash_air: _air_dash -= 1
	_dash_t = 0; state = S.DASH; say("Air dash" if _dash_air else "Dash", "dash", 1.2 if _dash_air else 1.0)

func _dash(dt):
	_dash_t += dt
	velocity = _dash_dir * DASH_SPEED; velocity.y = 0.0 if _dash_air else -3.0
	if _jump_buf > 0 and not _dash_air:
		_jump_buf = 0
		if spend(1):
			velocity = _dash_dir * DASH_JUMP.x; velocity.y = DASH_JUMP.y; _coyote = 0; state = S.NORMAL; say("Dash jump", "jump", .8); move_and_slide(); return
	if Inp.held("crouch") and is_on_floor() and _dash_t > .06:
		_start_slide(_dash_dir * 14.5); moved.emit("Dash slide"); return
	move_and_slide()
	if _dash_t >= DASH_TIME:
		var out := _dash_dir * (13.0 if _dash_air else 10.5); velocity = Vector3(out.x, minf(velocity.y, 0), out.z); state = S.NORMAL
	elif _dash_air and Inp.held("fwd"): _try_mantle()

func _start_slide(hv: Vector3):
	state = S.SLIDE; _set_h(1.0)
	if _clock - _slide_boost_at > 1.0: hv = hv.normalized() * minf(maxf(hv.length(), minf(hv.length() + 2.5, 13.0)), SLIDE_MAX)
	_slide_boost_at = _clock; velocity = Vector3(hv.x, -2, hv.z); say("Slide", "dash", .55)

func _slide(dt, wish: Vector3):
	var hv := Vector3(velocity.x, 0, velocity.z)
	if not is_on_floor():
		state = S.NORMAL; return
	_coyote = COYOTE; _refresh_air()
	var n := get_floor_normal()
	var down := Vector3.DOWN - n * Vector3.DOWN.dot(n)
	hv += Vector3(down.x, 0, down.z) * 26.0 * dt
	hv = hv.move_toward(Vector3.ZERO, SLIDE_FRICTION * dt)
	if wish.length() > .1 and hv.length() > .5:
		hv = hv.normalized().slerp(wish.normalized(), minf(1.0, 1.9 * dt)).normalized() * hv.length() if hv.normalized().dot(wish.normalized()) > -.9 else hv.move_toward(Vector3.ZERO, 12 * dt)
	hv = hv.limit_length(SLIDE_MAX)
	velocity = Vector3(hv.x, -2, hv.z)
	if _jump_buf > 0 and not _blocked_above():
		_jump_buf = 0; _coyote = 0; velocity.y = JUMP; state = S.NORMAL; say("Slide hop", "jump", .9); move_and_slide(); return
	if _dash_buf > 0 and not _blocked_above(): _start_dash(wish, true); if state == S.DASH: return
	move_and_slide()
	if hv.length() < 3.6 or (not Inp.held("crouch") and not _blocked_above()): state = S.NORMAL

func _try_mantle() -> bool:
	var f := -global_basis.z; f.y = 0; f = f.normalized()
	var p := global_position
	var sp := get_world_3d().direct_space_state
	var top := _ray(sp, p + f * .85 + Vector3.UP * MANTLE_REACH, p + f * .85 + Vector3.UP * .55)
	if top.is_empty() or top.normal.y < .75: return false
	var y: float = top.position.y
	if _ray(sp, Vector3(p.x, y - .12, p.z), Vector3(p.x, y - .12, p.z) + f * 1.0).is_empty(): return false
	if not _ray(sp, p + Vector3.UP * .9, Vector3(p.x, y + 1.0, p.z)).is_empty(): return false
	var to: Vector3 = top.position + Vector3.UP * .04
	var q := PhysicsShapeQueryParameters3D.new(); var c := CapsuleShape3D.new(); c.radius = .34; c.height = 1.1; q.shape = c
	q.transform.origin = to + Vector3.UP * .72; q.exclude = [get_rid()]; q.collision_mask = 1
	if not sp.intersect_shape(q, 1).is_empty(): return false
	_m_from = p; _m_to = to; _m_t = 0; _m_speed = maxf(hspeed(), WALK); state = S.MANTLE; _refresh_air(); say("Mantle", "grab", .6); return true

func _mantle(dt):
	_m_t += dt / .26
	var a := minf(1.0, _m_t / .62); var b := clampf((_m_t - .38) / .62, 0, 1)
	global_position = Vector3(lerpf(_m_from.x, _m_to.x, b), lerpf(_m_from.y, _m_to.y, 1 - (1 - a) * (1 - a)), lerpf(_m_from.z, _m_to.z, b))
	if _m_t >= 1.0:
		var f := _m_to - _m_from; f.y = 0; f = f.normalized(); state = S.NORMAL; velocity = f * minf(_m_speed, SPRINT) + Vector3.DOWN
		if Inp.held("crouch"):
			velocity = f * MANTLE_GLIDE + Vector3.DOWN; _slide_boost_at = _clock; state = S.SLIDE; _set_h(1.0); say("Mantle glide", "dash", .8)
		move_and_slide()

func nearest_line() -> Dictionary:
	var best := {}; var bd := GRAB_RANGE
	for l in lines:
		var s: float = l.curve.get_closest_offset(global_position + Vector3.UP * .9)
		var d: float = (l.curve.sample_baked(s) - global_position - Vector3.UP * .9).length()
		if d < bd: bd = d; best = {"l": l, "s": s}
	return best

func _tangent(l: Dictionary, s: float) -> Vector3:
	return (l.curve.sample_baked(minf(s + .3, l.len), true) - l.curve.sample_baked(maxf(s - .3, 0), true)).normalized()

func _try_grab():
	var n := nearest_line()
	if n.is_empty() or state == S.MANTLE: return
	_line = n.l; _s = n.s; _grab_at = _clock; _refresh_air(); _set_h(1.8)
	if _line.rope: state = S.CLIMB; velocity = Vector3.ZERO; say("Rope", "grab"); return
	var t := _tangent(_line, _s)
	_ride_dir = 1.0 if (-cam.global_basis.z).dot(t) >= 0 else -1.0
	if _s < 1.0: _ride_dir = 1.0
	elif _s > _line.len - 1.0: _ride_dir = -1.0
	_ride_v = maxf(8.0, velocity.dot(t * _ride_dir)); state = S.RIDE; say("Zipline", "grab", 1.3)

func _ride(dt):
	_ride_v = move_toward(_ride_v, RIDE_WITH if _ride_dir > 0 else RIDE_AGAINST, 14 * dt)
	_s += _ride_v * _ride_dir * dt
	var t := _tangent(_line, clampf(_s, 0, _line.len)) * _ride_dir
	velocity = t * _ride_v
	if _s <= 0 or _s >= _line.len: _let_go(Vector3.UP * 4.0); return
	var p: Vector3 = _line.curve.sample_baked(_s, true) + Vector3.DOWN * 2.05 # you hang below it
	global_position = global_position.lerp(p, 1 - exp(-22 * dt)) if _clock - _grab_at < .25 else p
	if _jump_buf > 0: _jump_buf = 0; _let_go(Vector3.UP * JUMP); say("Zipline jump", "jump")
	elif _dash_buf > 0: _let_go(Vector3.UP * 2); _start_dash(Vector3.ZERO, false)

func _climb(dt):
	var up := Inp.axis("back", "fwd")
	velocity = Vector3.ZERO; _s = clampf(_s + up * CLIMB * dt, 0, _line.len)
	var p: Vector3 = _line.curve.sample_baked(_s) + (Vector3.UP * _line.lift if _line.has("lift") else global_basis.z * .4 - Vector3.UP * .9)
	global_position = global_position.lerp(p, 1 - exp(-18 * dt))
	var f := -global_basis.z
	if _jump_buf > 0: _jump_buf = 0; _let_go(f * 6 + Vector3.UP * 7); say("Rope jump", "jump")
	elif _s >= _line.len - .05 and up > 0: _let_go(f * 5 + Vector3.UP * 7)

func _let_go(add: Vector3):
	state = S.NORMAL; velocity += add; _coyote = 0

func _ray(sp, a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.exclude = [get_rid()]; q.collision_mask = 1; return sp.intersect_ray(q)

func _wall() -> Vector3:
	var sp := get_world_3d().direct_space_state; var best := Vector3.ZERO; var bd := 9.0; var o := global_position + Vector3.UP * .9
	for i in 8:
		var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0); var h := _ray(sp, o, o + d * .85)
		if not h.is_empty() and absf(h.normal.y) < .3 and o.distance_to(h.position) < bd: bd = o.distance_to(h.position); best = Vector3(h.normal.x, 0, h.normal.z).normalized()
	return best

func _blocked_above() -> bool:
	if _shape.height > 1.7: return false
	return not _ray(get_world_3d().direct_space_state, global_position + Vector3.UP * .8, global_position + Vector3.UP * 1.85).is_empty()

func _set_h(h: float):
	if is_equal_approx(_shape.height, h): return
	_shape.height = h; _col.position.y = h * .5

# ---- feel: camera and sound ----
func _feel(dt, iv: Vector2):
	var f := is_on_floor() and state in [S.NORMAL, S.SLIDE]
	if f and not _was_floor and _fall > 3.0:
		_dip_v += minf(.34, _fall * .016) * 40.0; _snd.land.volume_db = linear_to_db(clampf(_fall / 22.0, .15, 1.0)); _snd.land.play()
	if not f: _fall = -velocity.y
	_was_floor = f
	var v := hspeed()
	if f and state == S.NORMAL and v > 1:
		_bob += v * dt * 1.15; _step += v * dt
		if _step > (2.9 if sprinting else 2.2): _step = 0; _snd.step.pitch_scale = randf_range(.8, 1.2); _snd.step.play()
	_dip_v += (-196.0 * _dip - 28.0 * _dip_v) * dt; _dip += _dip_v * dt # knees give, then push back up
	var eye := {1.8: 1.62, 1.25: 1.08, 1.0: .82}.get(snappedf(_shape.height, .05), 1.62) as float
	_eye_v += (484.0 * (eye - _eye) - 44.0 * _eye_v) * dt; _eye += _eye_v * dt # starts and stops softly
	var want := -iv.x * .018
	if state == S.SLIDE: want -= .05
	if state == S.RIDE: want -= global_basis.x.dot(velocity) * .004
	if not is_on_floor() and state == S.NORMAL:
		var w := _wall(); if w != Vector3.ZERO: want -= global_basis.x.dot(w) * .10
	_tilt = lerpf(_tilt, want if cam_fx else 0.0, 1 - exp(-10 * dt))
	var eyes := Vector3(0, _eye, 0)
	if face.is_finite() and cam_fx: var side := Vector2(face.x, face.z).limit_length(.26); eyes = Vector3(side.x, clampf(face.y, _eye - .22, _eye + .16), side.y) # locked to the face, but never through a wall
	_cam_v += (2500.0 * (eyes - _cam_at) - 100.0 * _cam_v) * dt; _cam_at += _cam_v * dt; if _cam_at.distance_to(eyes) > .6: _cam_at = eyes; _cam_v = Vector3.ZERO
	head.position = _cam_at - Vector3(0, _dip, 0); head.rotation.z = _tilt
	var sp := velocity.length()
	cam.fov = lerpf(cam.fov, base_fov * zoom + (clampf(sp - SPRINT, 0, 14) * 1.1 + (3.0 if sprinting else 0.0) if cam_fx else 0.0), 1 - exp(-8 * dt))
	_snd.wind.volume_db = linear_to_db(clampf((sp - 7) / 22.0, .0001, .5))

func _play(w: AudioStreamWAV, vol := 1.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); p.stream = w; p.volume_db = linear_to_db(vol); add_child(p); return p

func _noise(k: String) -> AudioStreamPlayer:
	var c: Array = {"jump": [.16, 500, 2.2, .22], "dash": [.30, 1700, 1.4, .30], "land": [.20, 170, 2.0, .8], "step": [.07, 380, 2.0, .16], "grab": [.12, 2600, 3.0, .28]}[k]
	var n := int(c[0] * 22050); var b := PackedByteArray(); b.resize(n * 2); var y := 0.0; var a := 1 - exp(-TAU * c[1] / 22050.0)
	for i in n:
		var t := float(i) / n; y += (randf_range(-1, 1) - y) * a
		b.encode_s16(i * 2, int(clampf(y * 3.2 * minf(1, t * 14) * pow(1 - t, c[2]), -1, 1) * 30000))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = 22050; w.data = b; return _play(w, c[3])

func _wind() -> AudioStreamPlayer:
	var n := 44100; var b := PackedByteArray(); b.resize(n * 2); var y := 0.0; var z := 0.0
	for i in n:
		y += (randf_range(-1, 1) - y) * .12; z += (y - z) * .2
		var e := minf(1.0, minf(i, n - i) / 3000.0)
		b.encode_s16(i * 2, int(clampf(z * 5.0 * e, -1, 1) * 30000))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = 22050; w.data = b; w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_end = n
	var p := _play(w, .0001); p.autoplay = true; p.play.call_deferred(); return p
