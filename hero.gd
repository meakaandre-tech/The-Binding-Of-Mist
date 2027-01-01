class_name Hero extends Player
## The new player. Everything that moves it is a force or an impulse on one mass, after David Rosen's talk:
##   the bumper   a capsule from the knees up. It bumps into walls and never touches the ground
##   the lifter   a ball under it on a spring: your legs. It carries the mass over steps and slopes, squashes when you land and
##                is what you crouch with. The animation reads this same spring, so a landing needs no animation of its own
## The body you see (puppet.gd) only watches. It can never slow you down or push you.
## Start the game with "-- old" for the old player.

const OLD := "old"
const TALL := .95               # height of the hips, and of the mass, when standing
const CROUCHED := .55
const SLIDING := .42
const TUCKED := .62             # legs pulled up in the air while crouching or climbing
const SHORTEST := .30           # legs can't fold further than this
const LEGS := 22.0              # stiffness of the legs: how fast they push you back up
const LEGS_DAMP := .9           # below 1 they give a little bounce
const GIVE := Vector2(12.0, .62)  # stiffness and damping right after a hard landing: the knees give, then push you back up
const HOLD_DOWN := 70.0         # how hard the feet hold on to ground that drops away, so stairs and hills don't launch you
const SNAP := .38               # how far down the feet can still reach it
const BALL := .30               # size of the lifter
const KNEES := .50              # the bumper starts this far below the hips: anything lower is stepped over
const STEEP := .64              # ground steeper than this (50 degrees) is a wall

const GRIP := 62.0              # the most your feet can push along the ground, m/s2
const GRIP_FAST := 26.0         # when going faster than you can run: they skid
const STEER := 24.0             # push in the air
const WALL_GRIP := 130.0        # friction against a wall you press into
const MASS := 75.0

var leg := TALL                 # hips above the ground, or above the feet in the air
var on_ground := false
var normal := Vector3.UP        # of the ground
var push := Vector3.ZERO        # acceleration along the ground in the last tick, for the lean
var soft_pos := Vector3.ZERO    # where you are between two ticks: what the eye and the body follow
var _was_pos := Vector3.ZERO
var _was_leg := TALL
var _off_t := 0.0               # just jumped: the legs let go of the ground
var _ground_y := 0.0
var _ball := SphereShape3D.new()
var _hit_wall := Vector3.ZERO
var _give := 0.0                # how much the knees are giving after a landing, 1 to 0
var _rising := 0.0              # how fast the ground comes up under you, on stairs too
var _duck := 0.0

func grounded() -> bool: return on_ground
func low() -> bool: return leg < .80
func eyes() -> Vector3: return soft_pos + Vector3.UP * _eye
func _set_h(_h: float): pass    # the legs decide how tall you are
func soft_leg() -> float: return lerpf(_was_leg, leg, Engine.get_physics_interpolation_fraction())

func _ready():
	super(); _ball.radius = BALL; motion_mode = CharacterBody3D.MOTION_MODE_FLOATING; _fit()

func teleport(p: Vector3, yaw := 0.0):
	super(p, yaw); leg = TALL; _was_leg = leg; on_ground = false; _was_pos = p; soft_pos = p; _off_t = 0; push = Vector3.ZERO; _fit()

func _physics_process(dt):
	_clock += dt; _safe -= dt; lunge_t -= dt; _off_t -= dt; _jump_buf -= dt; _dash_buf -= dt; _coyote -= dt
	_was_pos = global_position; _was_leg = leg; var before := velocity
	if dead: _find_ground(); _integrate(dt, Vector3.ZERO, 0, 14, CROUCHED); _feel(dt, Vector2.ZERO); return
	if _clock - _hurt_at > HEAL_WAIT: hp = minf(HP_MAX, hp + HEAL * dt)
	if state != S.DASH: stamina = minf(STAMINA_MAX, stamina + STAMINA_REGEN * dt)
	var iv := Inp.vec(); var wish := global_basis * Vector3(iv.x, 0, iv.y); wish.y = 0; wish = wish.normalized() * minf(1.0, iv.length())
	_keys()
	match state:
		S.NORMAL: _run(dt, wish)
		S.DASH: _burst(dt, wish)
		S.SLIDE: _skid(dt, wish)
		S.MANTLE: _pull_up(dt)
		S.RIDE: leg = move_toward(leg, TALL, dt * 3); _ride(dt)
		S.CLIMB: leg = move_toward(leg, TALL, dt * 3); _climb(dt)
	if state in [S.RIDE, S.CLIMB]: on_ground = false
	push = (velocity - before) / dt; push.y = 0; _feel(dt, iv)

func _keys():
	if Inp.tap("fwd"): # double-tap forward, then keep holding: slides, jumps and tricks never cancel it
		if _clock - _last_fwd < DOUBLE_TAP and not sprinting: sprinting = true; say("Sprint")
		_last_fwd = _clock
	if not Inp.held("fwd"): sprinting = false
	if Inp.tap("jump"): _jump_buf = BUFFER
	if Inp.tap("dash"): _dash_buf = BUFFER
	if Inp.tap("crouch"):
		if state == S.NORMAL and not on_ground and _clock - _last_crouch < DOUBLE_TAP and spend(.5): _kick(Vector3(-velocity.x * .4, -DOWN_DASH - velocity.y, -velocity.z * .4)); say("Down dash", "dash", .7)
		_last_crouch = _clock
	if Inp.tap("grab"):
		if state in [S.RIDE, S.CLIMB]: _let_go(Vector3.ZERO)
		else: _try_grab()

# ---- the physics ----
## A sudden change of speed, as from a blow, a jump or a dash.
func _kick(by: Vector3): velocity += by; if velocity.y > 1.0: _off_t = .12; on_ground = false

## Feels for the ground with the lifter, straight down from the hips.
func _find_ground():
	var sp := get_world_3d().direct_space_state; var hips := global_position + Vector3.UP * leg; var reach := leg + (SNAP if on_ground else .03); var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _ball; q.transform.origin = hips; q.motion = Vector3.DOWN * (reach - BALL); q.collision_mask = collision_mask; q.exclude = [get_rid()]
	var f := sp.cast_motion(q); var was := on_ground; on_ground = false; if f[1] >= 1.0 or _off_t > 0: return
	q.transform.origin = hips + q.motion * f[1]; q.motion = Vector3.ZERO; q.margin = .01; var hit := sp.get_rest_info(q); var n: Vector3 = hit.get("normal", Vector3.UP)
	if n.y < STEEP: # the edge of a step feels slanted to a ball: ask the surface itself
		var at: Vector3 = hit.get("point", hips); var r := _ray(sp, at + Vector3(-n.x, 0, -n.z).normalized() * .04 + Vector3.UP * .1, at + Vector3(-n.x, 0, -n.z).normalized() * .04 + Vector3.DOWN * .15)
		if r.is_empty() or r.normal.y < STEEP: return
		n = r.normal
	normal = n; var y := hips.y + (BALL - reach) * f[1] - BALL
	if was: _rising = lerpf(_rising, clampf((y - _ground_y) * Engine.physics_ticks_per_second, -7, 7), .12)
	else: _rising = -(n.x * velocity.x + n.z * velocity.z) / n.y; _give = clampf((_rising - velocity.y - 3.0) / 9.0, 0, 1)
	on_ground = true; _ground_y = y

## One tick: adds up the forces, moves the mass and lets it bump into things.
## along: what you want your speed along the ground to be. grip: the most the feet can push towards it. rest: how long the legs want to be
func _integrate(dt: float, along: Vector3, grip: float, drag: float, rest: float, weight := 1.0):
	var a := Vector3.DOWN * GRAVITY * weight
	if on_ground:
		var k := lerpf(LEGS, GIVE.x, _give); var d := lerpf(LEGS_DAMP, GIVE.y, _give); _give = maxf(0, _give - dt / .45)
		a.y += clampf(GRAVITY * weight + k * k * (rest - leg) - 2 * d * k * (velocity.y - _rising), -HOLD_DOWN, 900)
	var flat := Vector3(velocity.x, 0, velocity.z)
	if grip > 0: a += (along - flat).limit_length(grip * dt) / dt
	if drag > 0: a -= flat.limit_length(drag * dt) / dt
	velocity += a * dt; _travel(velocity * dt, dt)
	# legs: on the ground they span the gap, in the air they go where you hold them
	if on_ground:
		var hips := global_position.y + leg; leg = clampf(hips - _ground_y, SHORTEST, TALL + SNAP); global_position.y = hips - leg
		if hips - _ground_y < SHORTEST: global_position.y = _ground_y; velocity.y = maxf(velocity.y, 0)
	else: var was := leg; leg = move_toward(leg, rest, 3.5 * dt); global_position.y += was - leg
	_fit()

func _travel(by: Vector3, dt: float):
	_hit_wall = Vector3.ZERO
	for i in 5:
		var c := move_and_collide(by, false, .002); if c == null: return
		var n := c.get_normal(); by = c.get_remainder().slide(n); var into := velocity.dot(n); var what := c.get_collider()
		if what is RigidBody3D and into < 0: # both get what they are due: momentum is shared
			var m: float = what.mass; var j := -into * MASS * m / (MASS + m); what.apply_impulse(-n * j, c.get_position() - what.global_position); velocity += n * j / MASS
		elif into < 0: velocity -= n * into
		if absf(n.y) < .3: _hit_wall = n

## The bumper hangs from the hips and folds up as the legs do.
func _fit():
	var top := maxf(1.8 - (TALL - minf(leg, TALL)) * 1.4, .95); var low_ := clampf(leg - KNEES, .03, top - .80); var h := top - low_
	if absf(_shape.height - h) > .004: _shape.height = h
	_col.position.y = low_ + h * .5

func _roof() -> bool: # no room to stand up
	return leg < TALL - .1 and not _ray(get_world_3d().direct_space_state, global_position + Vector3.UP * .6, global_position + Vector3.UP * 1.85).is_empty()

# ---- ways of moving: each only chooses the forces ----
func _run(dt: float, wish: Vector3):
	_find_ground(); var crouch := Inp.held("crouch") or _roof(); var flat := Vector3(velocity.x, 0, velocity.z); var fast := (CROUCH if crouch and on_ground else SPRINT if sprinting else WALK) * heft
	if on_ground:
		_coyote = COYOTE; _refresh_air()
		if Inp.held("crouch") and (flat.length() > SLIDE_MIN or normal.y < .98 and flat.length() > 2.0): _start_slide(flat); return
	var wall := Vector3.ZERO if on_ground else _wall()
	if not on_ground and Inp.held("fwd") and velocity.y < 5.5 and _try_mantle(): return
	if _jump_buf > 0: _jump(wall, wish, flat); if velocity.y > 1.0 and _jump_buf == 0: _off_t = .12; on_ground = false; flat = Vector3(velocity.x, 0, velocity.z)
	if _dash_buf > 0: _start_dash(wish, on_ground); if state == S.DASH: velocity = _dash_dir * DASH_SPEED; return
	if on_ground:
		_integrate(dt, wish * fast, 0.0 if lunge_t > 0 else GRIP if flat.length() <= fast + .5 else GRIP_FAST, 0, CROUCHED if crouch else TALL)
	else: # steering in the air never costs you speed
		var keep := maxf(flat.length(), minf(fast, WALK + 1.0) if flat.length() < WALK else flat.length()); _integrate(dt, wish * keep, STEER if wish.length() > .1 else 0.0, 0, TUCKED if crouch else TALL)
		var now := Vector2(velocity.x, velocity.z).limit_length(keep); velocity.x = now.x; velocity.z = now.y
		if wall != Vector3.ZERO and velocity.y < -WALL_SLIDE and velocity.y > -DOWN_DASH * .8 and wish.dot(-wall) > .2: velocity.y = move_toward(velocity.y, -WALL_SLIDE, WALL_GRIP * dt); moved.emit("Wall slide")

func _burst(dt: float, wish: Vector3): # a dash: one hard shove, then nothing holds you back until it is over
	_dash_t += dt; _find_ground()
	if _jump_buf > 0 and not _dash_air:
		_jump_buf = 0
		if spend(1): velocity = Vector3.ZERO; _kick(_dash_dir * DASH_JUMP.x + Vector3.UP * DASH_JUMP.y); _coyote = 0; state = S.NORMAL; say("Dash jump", "jump", .8); _integrate(dt, wish, 0, 0, TALL); return
	if Inp.held("crouch") and on_ground and _dash_t > .06: _start_slide(_dash_dir * 14.5); moved.emit("Dash slide"); return
	if _dash_air: velocity.y = 0
	_integrate(dt, _dash_dir * DASH_SPEED, 900.0, 0, TALL - .08, 0.0 if _dash_air else 1.0)
	if _dash_t >= DASH_TIME: var out := _dash_dir * (13.0 if _dash_air else 10.5); velocity = Vector3(out.x, minf(velocity.y, 0) if _dash_air else velocity.y, out.z); state = S.NORMAL
	elif _dash_air and Inp.held("fwd"): _try_mantle()

func _skid(dt: float, wish: Vector3): # a slide: hardly any grip, so gravity does the work on a slope
	_find_ground(); if not on_ground: state = S.NORMAL; _run(dt, wish); return
	_coyote = COYOTE; _refresh_air(); var flat := Vector3(velocity.x, 0, velocity.z); var sp := flat.length()
	if _jump_buf > 0 and not _roof(): _jump_buf = 0; _coyote = 0; _kick(Vector3.UP * (JUMP - velocity.y)); state = S.NORMAL; say("Slide hop", "jump", .9); _integrate(dt, Vector3.ZERO, 0, 0, TALL); return
	if _dash_buf > 0 and not _roof(): _start_dash(wish, true); if state == S.DASH: velocity = _dash_dir * DASH_SPEED; return
	velocity += Vector3(normal.x, 0, normal.z) * normal.y * GRAVITY * 1.18 * dt
	if wish.length() > .1 and sp > .5: # leaning into a turn
		var f := flat.normalized(); if f.dot(wish.normalized()) > -.9: var t := f.slerp(wish.normalized(), minf(1, 1.9 * dt)).normalized() * sp; velocity.x += t.x - flat.x; velocity.z += t.z - flat.z
		else: velocity -= f * 12 * dt
	_integrate(dt, Vector3.ZERO, 0, SLIDE_FRICTION, SLIDING); var cap := Vector2(velocity.x, velocity.z).limit_length(SLIDE_MAX); velocity.x = cap.x; velocity.z = cap.y
	if hspeed() < 3.6 or not Inp.held("crouch") and not _roof(): state = S.NORMAL

func _pull_up(dt: float): # the arms haul you up to the ledge and over it
	_m_t += dt; on_ground = false; var to := _m_to - global_position; var ahead := Vector3(_m_to.x - _m_from.x, 0, _m_to.z - _m_from.z).normalized(); var left := to.dot(ahead)
	var want := Vector3.UP * clampf(to.y * 16 + 1.5, 1.5, 15) if to.y > .03 else ahead * maxf(_m_speed, 7.0) + Vector3.UP * to.y * 12
	if to.y < .35 and to.y > .03: want += ahead * 2.5
	_integrate(dt, Vector3.ZERO, 0, 0, TUCKED, 0.0); velocity = velocity.move_toward(want, 320 * dt)
	if left > .10 and _m_t < .75: return
	state = S.NORMAL; velocity = ahead * minf(_m_speed, SPRINT) + Vector3.DOWN
	if Inp.held("crouch"): velocity = ahead * MANTLE_GLIDE + Vector3.DOWN; _slide_boost_at = _clock; state = S.SLIDE; say("Mantle glide", "dash", .8)

func _start_slide(hv: Vector3):
	var up_ := velocity.y; super(hv); velocity.y = up_ # the legs look after up and down

# ---- your eyes and ears ----
func _feel(dt, iv: Vector2):
	var f := on_ground and state in [S.NORMAL, S.SLIDE]
	if f and not _was_floor and _fall > 3.0: _snd.land.volume_db = linear_to_db(clampf(_fall / 22.0, .15, 1.0)); _snd.land.play()
	if not f: _fall = -velocity.y
	_was_floor = f; var v := hspeed()
	if f and state == S.NORMAL and v > 1:
		_bob += v * dt * 1.15; _step += v * dt
		if _step > (2.9 if sprinting else 2.2): _step = 0; _snd.step.pitch_scale = randf_range(.8, 1.2); _snd.step.play()
	var want := -iv.x * .018 - (.05 if state == S.SLIDE else 0.0)
	if state == S.RIDE: want -= global_basis.x.dot(velocity) * .004
	if not on_ground and state == S.NORMAL: var w := _wall(); if w != Vector3.ZERO: want -= global_basis.x.dot(w) * .10
	_tilt = lerpf(_tilt, want if cam_fx else 0.0, 1 - exp(-10 * dt)); _snd.wind.volume_db = linear_to_db(clampf((velocity.length() - 7) / 22.0, .0001, .5))
	_duck = lerpf(_duck, (TALL - minf(leg, TALL)) * .35 if Inp.held("crouch") or state == S.SLIDE else 0.0, 1 - exp(-14 * dt)); _look()

func _process(dt):
	_look(); var sp := velocity.length()
	cam.fov = lerpf(cam.fov, base_fov * zoom + (clampf(sp - SPRINT, 0, 14) * 1.1 + (3.0 if sprinting else 0.0) if cam_fx else 0.0), 1 - exp(-8 * dt))

## Your eyes sit on top of the mass, so they ride on the legs: smooth over steps, down when you land.
func _look():
	var s := Engine.get_physics_interpolation_fraction() if not Engine.is_in_physics_frame() else 1.0; soft_pos = _was_pos.lerp(global_position, s) if _was_pos.distance_to(global_position) < 2 else global_position
	var l := lerpf(_was_leg, leg, s); _eye = l + .67 - _duck; if dead: _eye = lerpf(_eye, .35, minf(1, (_clock - _hurt_at) * 2))
	head.position = global_basis.inverse() * (soft_pos - global_position) + Vector3.UP * _eye; head.rotation.z = lerpf(head.rotation.z, .5, .05) if dead else _tilt
