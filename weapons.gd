class_name Weapons extends Node3D
## Sword and rifle, held in view. Sits on the player's camera.

const LIGHT := 30.0
const HEAVY := 85.0
const SPRINT_HIT := 60.0        # first hit out of a sprint
const REACH := 3.5
const ARC := .35                # cosine of half the swing's width
const CHARGE := .45             # hold this long for a heavy
const LUNGE := 13.5
const SHOT := 34.0
const HEAD := 1.6
const RANGE := 44.0             # rounds are spent after this
const RATE := 8.0               # shots a second
const MAG := 20
const RELOAD := 1.5
const BASH := .55
const WINDUP := {"rail": .55, "bow": .65} # seconds to charge or draw
# How far rounds stray from where the barrel points, in degrees. The crosshair opens to exactly this
const SPREAD := {"still": .75, "aimed": .10, "moving": 1.1, "air": 1.3, "low": .7, "shot": .30, "most": 1.7, "settle": 5.0}

var world
var player: Player
var current := 0                # 0 sword, 1 rifle
var ammo := MAG
var bag := Bag.new()
var st := Guns.stats(Guns.first())  # the numbers of the gun in hand, see guns.gd
var _bash := 0.0                # a shove with the gun
var _bashed := false
var reload_t := 0.0
var load_from := 0              # guns loaded by hand: the first empty place, and how many cells are going in
var load_n := 0
var _fires := {}                # who is burning because of you: how much is still to come
var _fire_t := 0.0
var _steam := 0.0               # Full Steam: how far the gun has worked itself up
var _rush := 0.0                # Wild Hunt: seconds left
var _fx_t := 0.0
var _pour := 0.0
var _power := 1.0               # how far the bow was drawn
var charge_ := 0.0              # the railgun winding up, 0 to 1
var _beam_to := Vector3.INF     # where the laser ends right now
var arms: Arms
var _swing := {}                # the attack being played
var _st := 0.0
var _side := 1
var _hold := 0.0
var _held := false
var _wait := false              # wound up and still holding the button
var _burst_done := false
var _queued := 0.0
var _stop := 0.0                # hit pause
var _shot_t := 0.0
var _kick := 0.0
var _swap := 0.0
var _lunge_at := -9.0
var _clock := 0.0
var _sway := Vector2.ZERO
var _last_rot := Vector2.ZERO
var _shake := 0.0
var _flash: OmniLight3D
var aim := 0.0
var _muzzle: MeshInstance3D
var _off := Vector3.ZERO
var on_target := false
var bloom := 0.0                # grows with every shot and settles again
var shown := 0                  # the weapon you see. It changes while the hands are down, out of view
var _kick_v := 0.0
var _raise := 0.0               # how long the gun has been coming up
var _far := 20.0                # distance to what you look at: the barrel lines up with that point
var _trail := ImmediateMesh.new()
var _tp: Array = []             # recent sword positions: grip end, far end, age
var _ready_t := 9.0            # since the last shot or swing
var _view := Vector3.ZERO       # small camera push from swings and hits

# Everything up to WIND happens the moment you press. The moves are from the Universal Animation Library, wound to the timing of the fight:
# each pair in "map" is a moment in the swing and the moment of the animation shown then.
const WIND := .19
const SWINGS := {
	"light_r": {"clip": "Sword_Regular_A", "map": [[0, .0], [WIND, .17], [.245, .25], [.39, .43]], "after": "Sword_Regular_A_Rec", "hit": .245, "end": .39, "all": .80, "stop": .035},
	"light_l": {"clip": "Sword_Regular_B", "map": [[0, .0], [WIND, .15], [.245, .25], [.39, .50]], "after": "Sword_Regular_B_Rec", "hit": .245, "end": .39, "all": .80, "stop": .035},
	"sprint": {"clip": "Sword_Dash", "map": [[0, .06], [.13, .20], [.20, .30], [.36, .60], [.80, 1.5]], "hit": .20, "end": .50, "all": .80, "stop": .07},
	"heavy": {"clip": "Sword_Regular_C", "map": [[0, .45], [.12, .67], [.30, .95], [.74, 1.95]], "hit": .12, "end": .52, "all": .74, "stop": .08}}
const TRAIL := .115             # how long the smear behind the sword lasts
# where the arms sit in view: standing, swinging, holding the gun
const AT_SWORD := Vector3(0, 0, 0)
const AT_GUN := Vector3(0, 0, 0)

func _ready():
	arms = Arms.new(); add_child(arms); if OS.get_cmdline_user_args().is_empty(): bag.saving = true; bag.load_save()
	arms.setup(world, world.net.look() if world.net else 0, Guns.look(bag.gun())); _numbers(); ammo = st.mag; world.own.gear = Guns.look(bag.gun()); world.own.rebuild()
	_flash = OmniLight3D.new(); _flash.light_color = Color(.4, 1, .9); _flash.omni_range = 6; _flash.light_energy = 0; _flash.position = Vector3(.2, -.1, -1.2); add_child(_flash)
	# muzzle flash: a little star that lives for a few hundredths of a second
	var sm := SurfaceTool.new(); sm.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 7: var a := TAU * k / 7; var d := Vector3(cos(a), sin(a), 0); var e := Vector3(-sin(a), cos(a), 0) * .035; var L := .20 if k % 2 == 0 else .12; for v in [Vector3(0, 0, -.26 if k == 0 else 0.0), d * L, e, d * L, Vector3.ZERO, -e]: sm.add_vertex(v)
	_muzzle = MeshInstance3D.new(); _muzzle.mesh = sm.commit(); var mm := StandardMaterial3D.new(); mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mm.albedo_color = Color(2.6, 1.75, .70); mm.cull_mode = BaseMaterial3D.CULL_DISABLED; _muzzle.material_override = mm; _muzzle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_muzzle); _muzzle.visible = false
	var tr := MeshInstance3D.new(); tr.mesh = _trail; tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; tr.extra_cull_margin = 8; add_child(tr); var tm := StandardMaterial3D.new(); tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; tm.vertex_color_use_as_albedo = true; tm.albedo_color = Color(1.5, 1.5, 1.5); tm.cull_mode = BaseMaterial3D.CULL_DISABLED; tm.no_depth_test = true; tm.disable_fog = true; tm.render_priority = -1; tr.material_override = tm
	player.cam.near = .02 # so a gun stock right under your chin is not sliced off

## Wear what everyone else sees you wearing. Called again after joining a game.
func dress(): arms.setup(world, world.net.look(), Guns.look(bag.gun())); world.own.gear = Guns.look(bag.gun()); world.own.id = world.net.look(); world.own.rebuild()

## Take the gun that is chosen in the bag into your hands, with whatever has been changed on it.
func wear():
	var n := ammo; _numbers(); charge_ = 0; ammo = mini(n, st.mag); reload_t = 0; aim = 0; dress(); if ammo <= 0: ammo = 0
	world.net.tell_gear()
func _numbers(): st = Guns.stats(bag.gun())

func busy() -> bool: return not _swing.is_empty() and (_wait or _st < _swing.end)
func select(i: int):
	if i == current or busy(): return
	current = i; _swap = 1.0; reload_t = 0; _hold = 0; _held = false; _swing = {}; world.sfx.play("reload", .25, 1.3)

func _physics_process(dt):
	_clock += dt; _shot_t -= dt; _queued -= dt
	if player.dead: _held = false; _hold = 0; _queued = 0; if _wait: _wait = false; _swing = {}
	if player.dead: return
	if Inp.tap("weapon1"): select(0)
	if Inp.tap("weapon2"): select(1)
	if Inp.tap("swap"): select(1 - current)
	player.heft = clampf(1 - (st.weight - 3.2) * .03, .87, 1.05) if current == 1 else 1.0; _rush -= dt; if _rush > 0: player.heft *= 1 + st.fx.get("chase", 0.0) # heavy guns slow you down
	_burn(dt); _fx_t -= dt; _steam = move_toward(_steam, 1.0 if current == 1 and _ready_t < .25 and reload_t <= 0 and Inp.held("attack") else 0.0, dt * (.45 if Inp.held("attack") else 1.5))
	if current == 0: _melee(dt)
	else: _gun(dt)

func _melee(dt):
	aim = 0
	if Inp.tap("attack"): _held = true; _hold = 0; _queued = .30
	if _held:
		if Inp.held("attack"): _hold += dt
		else: _held = false
	if _queued > 0 and not busy() and _swap < .5: # the wind-up starts as soon as the button goes down
		_queued = 0
		if player.sprinting and player.hspeed() > 8.0: _begin("sprint")
		else: _side = -_side if not _swing.is_empty() and _swing.name.begins_with("light") else 1; _begin("light_r" if _side > 0 else "light_l")
	if _swing.is_empty(): return
	if _stop > 0: _stop -= dt; return
	var light: bool = _swing.name.begins_with("light")
	if light and _st >= WIND and not _burst_done:
		if _held: _wait = true; return # still holding: keep it back and charge
		if _wait and _hold >= charge(): _wait = false; _begin("heavy"); return
		_wait = false
	var was := _st; _st += dt
	var go: float = _swing.hit - .045
	if was < go and _st >= go: _burst_done = true; world.sfx.play("swing" if light else "heavy", .75); _view += Vector3(0, .010 * (1 if _swing.name != "light_l" else -1), 0) if not _swing.has("over") else Vector3(.012, 0, 0); if light: _step_in()
	if _st > .10 and _st < _swing.hit + .12: _bat_shots()
	if was < _swing.hit and _st >= _swing.hit: _strike()
	if _st >= _swing.all: _swing = {}

func _step_in(): # small step towards whoever you are aiming at
	var g := _best(4.6, .86)
	if g and player.grounded(): var d: Vector3 = g.global_position - player.global_position; d.y = 0; if d.length() > 1.9: player.velocity += d.normalized() * minf(6.0, d.length() * 1.9); player.lunge_t = .12

func _begin(n: String):
	_swing = SWINGS[n].duplicate(); _swing.name = n; _st = 0; _ready_t = 0; _burst_done = false; _wait = false; world.net.act(Net.SWING, Vector3(1 if n == "heavy" else 0, 0, 0)); world.own.swing(n == "heavy")
	var f := -player.global_basis.z
	if n == "heavy" and _clock - _lunge_at > .8: # the lunge also works as a movement trick, in the air too
		_lunge_at = _clock; var v := maxf(LUNGE, Vector3(player.velocity.x, 0, player.velocity.z).dot(f)); player.velocity = Vector3(f.x * v, maxf(player.velocity.y, 2.5), f.z * v); player.lunge_t = .20

func _best(reach: float, c: float) -> Node3D:
	var b: Node3D = null; var bs := c; var o: Vector3 = player.cam.global_position; var f: Vector3 = -player.cam.global_basis.z
	for g in get_tree().get_nodes_in_group("enemy"):
		if g.dead: continue
		var d: Vector3 = g.centre() - o; if d.length() < reach and d.normalized().dot(f) > bs: bs = d.normalized().dot(f); b = g
	return b

func _bat_shots(): # send arrows, axes and hexes back where they came from; any part of the swing will do
	var o: Vector3 = player.cam.global_position; var f: Vector3 = -player.cam.global_basis.z
	for r in get_tree().get_nodes_in_group("shot"):
		if r.friendly: continue
		var d: Vector3 = r.global_position - o; if d.length() < REACH + .4 and d.normalized().dot(f) > .2: r.bat(f); world.fx.burst(r.global_position, .9); world.hud.mark(true); _view += Vector3(-.014, 0, 0); player.say("Sent it back!")

func charge() -> float: return CHARGE
func _strike():
	var o: Vector3 = player.cam.global_position; var f: Vector3 = -player.cam.global_basis.z; var flat := Vector3(f.x, 0, f.z).normalized(); var n: String = _swing.name; var got := 0; var hit_now := []
	var dmg: float = {"heavy": HEAVY, "sprint": SPRINT_HIT}.get(n, LIGHT); var push: float = {"heavy": 13.0, "sprint": 15.0}.get(n, 7.0)
	for g in get_tree().get_nodes_in_group("enemy"):
		if g.dead: continue
		var d: Vector3 = g.centre() - o; var fl := Vector3(d.x, 0, d.z)
		if fl.length() > REACH or absf(d.y) > 2.3 or (fl.length() > .8 and fl.normalized().dot(flat) < (ARC if n != "heavy" else .72)): continue
		if not _see(o, g.centre()): continue
		g.hit(dmg, (fl.normalized() * .8 + flat * .4).normalized() * push + Vector3.UP * (3.5 if push > 10 else 1.5), push > 10); got += 1; hit_now.append(g); var at: Vector3 = g.centre() - fl.normalized() * .30 * g.size + Vector3.UP * .1; world.fx.burst(at, 1.0 if push < 10 else 1.6); world.sfx.at("zap", at, .9, 1.0 if push < 10 else .8); _flash.light_color = Color(.4, 1, .9); _flash.light_energy = 5.0
	if got > 0:
		_stop = _swing.stop; _shake = maxf(_shake, .010 if push < 10 else .026); _view += Vector3(-.012, 0, 0) * (1.0 if push < 10 else 2.0); world.hud.mark(push > 10)
	else:
		var h := _ray(o, o + f * REACH)
		if not h.is_empty(): world.impact(h)
		if not h.is_empty(): _stop = .05; _shake = maxf(_shake, .010)
	if n == "heavy" and got == 0 or n == "heavy" and player.grounded(): # slam the ground
		var a := o + flat * 2.0; var gr := _ray(a, a + Vector3.DOWN * 3.2)
		if not gr.is_empty(): world.fx.ring(gr.position, 11); world.sfx.at("thud", gr.position, .8, .6); _shake = maxf(_shake, .022)
	if n == "sprint": player.end_sprint()

func _ray(a: Vector3, b: Vector3) -> Dictionary: return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
func _see(a: Vector3, b: Vector3) -> bool: return _ray(a, b).is_empty()

func _gun(dt):
	if _bash > 0: # shove them with the gun
		_bash -= dt; if not _bashed and _bash < BASH - .14: _bashed = true; _shove()
		if _bash > .12: return
	elif Inp.tap("bash") and reload_t <= 0 and _swap < .3: _bash = BASH; _bashed = false; _ready_t = 0; world.sfx.play("swing", .6, 1.2); return
	if st.mode == "sticky" and Inp.tap("aim"): detonate()
	aim = move_toward(aim, 1.0 if Inp.held("aim") and st.mode != "sticky" and reload_t <= 0 else 0.0, dt * 7)
	if reload_t > 0 and st.cells > 0:
		if not _load_cells(dt): return
	elif reload_t > 0:
		var was: float = 1 - reload_t / st.reload; reload_t -= dt; var now: float = 1 - reload_t / st.reload
		for e in [[.02, "cloth", .35], [.05, "magout", .6], [.27, "cloth", .3], [.515, "magin", .8], [.60, "rack", .45], [.76, "cloth", .3]]: if was < e[0] and now >= e[0]: world.sfx.play(e[1], e[2])
		if reload_t <= 0: ammo = st.mag
		return
	if (Inp.tap("reload") and ammo < st.mag) or (ammo <= 0 and Inp.tap("attack")): reload(); return
	bloom = move_toward(bloom, 0, SPREAD.settle * dt) if _ready_t > .10 else bloom
	if st.mode == "bow": # hold to draw, let go to shoot
		if Inp.held("attack") and _shot_t <= 0 and ammo > 0 and _swap < .3:
			if charge_ <= 0: world.sfx.play("creak", .45, 1.3)
			charge_ = minf(1, charge_ + dt / WINDUP.bow); _ready_t = minf(_ready_t, .3)
		elif charge_ > 0: _power = charge_; charge_ = 0; if _power > .15 and ammo > 0: _fire()
		return
	if st.mode == "rail": # hold until it's full, then it goes off
		if Inp.held("attack") and _shot_t <= 0 and ammo > 0 and _swap < .3 and (charge_ > 0 or _off_by() < 5.0 or _raise > .2):
			if charge_ <= 0: world.sfx.play("whine", .5)
			charge_ += dt / WINDUP.rail; _ready_t = minf(_ready_t, .3); if charge_ >= 1: charge_ = 0; _fire()
		else: charge_ = maxf(0, charge_ - dt * 3); _raise = _raise + dt if Inp.held("attack") else 0.0; if Inp.held("attack"): _ready_t = minf(_ready_t, .3)
		return
	if Inp.held("attack") and _shot_t <= 0 and ammo > 0 and _swap < .3:
		_ready_t = minf(_ready_t, .3); _raise += dt; if _raise > .20 or _off_by() < 5.0: _fire() # out of a sprint the gun has to come up first
	elif not Inp.held("attack"): _raise = 0

## Starts loading. Guns that take cells only need the ones that aren't full any more.
func reload():
	if st.cells == 0: reload_t = st.reload; return
	load_from = ammo / st.shots; load_n = st.cells - load_from; reload_t = Guns.cell_time(load_n) / st.swap if load_n > 0 else 0.0
## How far along that is, in seconds at the usual speed. Less than 0: not loading
func loading() -> float: return Guns.cell_time(load_n) - reload_t * st.swap if reload_t > 0 else -1.0
## Spent cells out, then one at a time by hand. Every cell counts as soon as it is in. True if you would rather shoot with what you have.
func _load_cells(dt: float) -> bool:
	var was := loading(); reload_t -= dt; var now := loading() if reload_t > 0 else 99.0; var past := func(t: float) -> bool: return was < t and now >= t
	if past.call(.05): ammo = load_from * st.shots; world.sfx.play("magout", .5, 1.25)
	for i in load_n:
		var t := Guns.CELL_START + i * Guns.CELL_EACH
		if past.call(t + .22 * Guns.CELL_EACH): world.sfx.play("cloth", .3)
		if past.call(t + Guns.CELL_IN * Guns.CELL_EACH): ammo = (load_from + i + 1) * st.shots; world.sfx.play("magin", .7, 1.15 + .12 * (load_from + i)) # each one a little higher, so you hear it filling up
	if reload_t > 0 and ammo > 0 and was > .05 and Inp.tap("attack"): reload_t = 0; return true
	return false

## How far a round may stray right now, in degrees.
func spread() -> float:
	var S := SPREAD; var s: float = S.still + S.moving * clampf(player.hspeed() / 9.5, 0, 1.3) * (.4 if player.state == Player.S.SLIDE else 1.0) + (0.0 if player.grounded() else S.air); if player.low(): s *= S.low
	return lerpf(s * st.spread, S.aimed * st.aimed + s * .12 * st.spread, aim * aim * (3 - 2 * aim)) + bloom * (1 - .65 * aim)
## The tip of the barrel and the way it points, exactly as you see it.
func barrel() -> Array:
	if world.own.puppet and DisplayServer.get_name() != "headless": var g: Transform3D = world.own._gun.global_transform; return [g * (world.own._gun.get_meta("muzzle") as Vector3), -g.basis.z.normalized()]
	var c := player.cam.global_transform; if DisplayServer.get_name() == "headless": var a := c * Vector3(.22, -.16, -.8); return [a, (c * Vector3(0, 0, -maxf(_far, 4)) - a).normalized()]
	var m: Vector3 = arms.gun.get_meta("muzzle"); var x := arms.gun.global_transform; var a := arms.seen(x * m); return [a, (a - arms.seen(x * (m + Vector3(0, 0, .3)))).normalized()]
func _off_by() -> float: var b := barrel(); return rad_to_deg((b[1] as Vector3).angle_to(player.cam.global_transform * Vector3(0, 0, -_far) - b[0]))

func _fire():
	_shot_t = maxf(1.0 / (st.rate * (1 + st.fx.get("steam", 0.0) * _steam)) - WINDUP.get(st.mode, 0.0), .05); ammo -= 1; _ready_t = 0; var two: bool = randf() < st.fx.get("twin", 0.0); var harder: float = 1 + (st.fx.get("last", 0.0) if ammo < st.mag / 3.0 else 0.0)
	# the round leaves the tip of the barrel and flies to whatever is under the crosshair. The gun is held so that this is where the barrel points
	var c := player.cam.global_transform; var o: Vector3 = c.origin; var ahead := -c.basis.z; var seen_ := Bullet.meets(world, o, o + ahead * st.range); var at: Vector3 = seen_.get("at", o + ahead * st.range); var from: Vector3 = barrel()[0]
	if o.distance_to(at) < o.distance_to(from) + .4: from = o + ahead * .25 # nose to nose
	var fly := from.distance_to(at) / Bullet.SPEED; var f := (at + Vector3.UP * .5 * Bullet.FALL * fly * fly - from).normalized()
	var shut := _ray(o, from); if not shut.is_empty(): from = shut.position - (from - o).normalized() * .05 # the barrel is poking into a wall
	var u := f.cross(Vector3.UP).normalized(); var ended := from
	if st.mode != "gun": _special(from, at, harder, two); return
	for i in st.pellets * (2 if two else 1):
		var w := tan(deg_to_rad(spread())) * sqrt(randf()); var t := randf() * TAU; var g := (f + (u * cos(t) + u.cross(f) * sin(t)) * w).normalized(); var b := Bullet.fire(world, from, g, "storm" if st.cells > 0 else ""); b.dmg = st.damage; b.far = st.range; b.boost = harder; b.fx = st.fx
		if i == 0: ended = Bullet.meets(world, from, from + g * st.range).get("at", from + g * st.range)
	var heavy: float = clampf(sqrt(st.damage * st.pellets / SHOT) / st.steady, .5, 2.4); world.sfx.play("shot", clampf(.34 + .08 * heavy, .3, .6), clampf(1.25 - .25 * heavy, .62, 1.2)); world.net.act(Net.SHOT, ended); bloom = minf(bloom + SPREAD.shot * clampf(heavy, .4, 1.6), SPREAD.most)
	_muzzle.visible = true; _muzzle.position = player.cam.global_transform.affine_inverse() * muzzle(); _muzzle.rotation.z = randf() * TAU; _muzzle.scale = Vector3.ONE * randf_range(.45, .75); _kick_v += 52.0 * heavy; if world.own.puppet: world.own.puppet.shot(heavy)
	_flash.light_color = Color(1, .72, .36) if st.cells == 0 else Color(.35, 1, .95); _flash.light_energy = 3.0; (_muzzle.material_override as StandardMaterial3D).albedo_color = Color(2.6, 1.75, .70) if st.cells == 0 else Color(.75, 2.5, 2.4)
	if ammo <= 0: reload()

## A round hits someone: the damage, and whatever else the gun does.
func land(g: Skeleton, dmg: float, push: Vector3, at: Vector3, fx: Dictionary, big := false, kind := 0):
	var near := []; if fx.has("storm") or fx.has("boom"): near = get_tree().get_nodes_in_group("enemy").filter(func(x): return x != g and not x.dead and x.centre().distance_to(at) < 7.0); near.sort_custom(func(a, b): return a.centre().distance_squared_to(at) < b.centre().distance_squared_to(at))
	_harm(g, dmg, push, big, kind, fx.get("chill", 0.0)); var show_ := _fx_t <= 0; if show_: _fx_t = .07
	if fx.has("ember") and not g.dead: _fires[g] = _fires.get(g, 0.0) + dmg * fx.ember
	if fx.has("storm"):
		var from := at
		for x in near.slice(0, 2):
			if show_: world.fx.bolt(from, x.centre()); world.sfx.at("zap", x.centre(), .5, 1.3)
			_harm(x, dmg * fx.storm, Vector3.ZERO, false, 2); from = x.centre()
	if fx.has("boom"):
		if show_: world.fx.blast(at); world.sfx.at("thud", at, .7, .8)
		for x in near: var d: Vector3 = x.centre() - at; if d.length() < 2.8: _harm(x, dmg * fx.boom, d.normalized() * 5 + Vector3.UP * 2, false, 3)
func _harm(g: Skeleton, dmg: float, push: Vector3, big: bool, kind := 0, slow := 0.0):
	if g.dead or g.hp <= 0: return
	g.hit(dmg, push, big, 0, kind, slow); if g.hp <= 0: _killed()
func _killed():
	var F: Dictionary = st.fx; if F.is_empty() or current != 1: return
	if F.has("leech") and not player.dead: player.hp = minf(Player.HP_MAX, player.hp + F.leech)
	if F.has("chase"): _rush = 4.0
	if F.has("feast"):
		if reload_t > 0 and reload_t > st.reload * .75: reload_t = 0 # it was only just empty
		if reload_t <= 0: ammo = mini(st.mag, ammo + ceili(st.mag * F.feast))
func _burn(dt):
	_fire_t -= dt; if _fire_t > 0 or _fires.is_empty(): return
	_fire_t = .4
	for g in _fires.keys():
		if not is_instance_valid(g) or g.dead: _fires.erase(g); continue
		var d: float = minf(_fires[g], maxf(_fires[g] * .28, 3.0)); _fires[g] -= d; _harm(g, d, Vector3.ZERO, false, 1); if _fires[g] < .1: _fires.erase(g)

## Extra damage against someone nobody has hurt yet.
func worth(g: Skeleton, fx: Dictionary) -> float: return 1 + (fx.get("first", 0.0) if g.hp >= g.hp_max - .5 else 0.0)
func shake(x: float): _shake = maxf(_shake, x)
## Cores that don't fire bullets. from: the tip of the barrel, at: what is under the crosshair.
func _special(from: Vector3, at: Vector3, harder: float, two: bool):
	var m: String = st.mode if st.mode != "bow" else "arrow"; var f := (at - from).normalized(); var c := player.cam.global_transform; var o := c.origin; var ahead := -c.basis.z; var tell := at; var d: float = st.damage * harder; var k := 1.0
	match m:
		"missile", "grenade", "sticky", "saw", "arrow":
			if m == "arrow": d *= lerpf(.3, 1.0, _power)
			for i in 2 if two else 1:
				var w := tan(deg_to_rad(spread() + 2.0 * i)) * sqrt(randf()); var t := randf() * TAU; var v: Vector3 = (f + (c.basis.x * cos(t) + c.basis.y * sin(t)) * w + (Vector3.UP * .07 if m in ["grenade", "sticky"] else Vector3.ZERO)).normalized() * Payload.SPEED[m] * (lerpf(.45, 1.0, _power) if m == "arrow" else 1.0); if m != "missile": v += player.velocity * .4
				var q := Payload.fire(world, m, from, v, self); q.dmg = d; q.blast = st.blast; q.far = st.range; q.fx = st.fx; tell = v; world.net.act(Net.SHOT, tell)
			if m == "sticky": var mine_ := _bombs(); if mine_.size() > Payload.MOST_STUCK: mine_[0].boom()
			world.sfx.play({"missile": "rocket", "saw": "saw", "arrow": "twang"}.get(m, "thunk"), .6, 1.0 if m != "grenade" else .8)
		"beam":
			d *= 2 if two else 1; var a := o; var way := ahead; var left: float = st.range; var skip := []; var shown_ := from
			for i in 1 + int(st.fx.get("bounce", 0)) + int(st.fx.get("lance", 0)): # past or off whatever it meets, if the barrel can do that
				var h := Bullet.meets(world, a, a + way * left, skip); tell = h.get("at", a + way * left); if h.is_empty(): break
				left -= a.distance_to(tell)
				if h.has("enemy"): _ray_hit(h, d, way); skip.append(h.enemy); a = tell; if skip.size() > int(st.fx.get("lance", 0)): break
				else:
					if _fx_t <= 0: world.fx.chips(tell, h.wall.normal, world.fx.hue("last"), 2, 2.5)
					break
				if left < .5: break
			world.sfx.play("beam", .28, 1.0 + .25 * _steam); k = .12
		"rail":
			d *= 2 if two else 1; var skip := []; var a := o
			for i in 12:
				var h := Bullet.meets(world, a, o + ahead * st.range, skip); tell = h.get("at", o + ahead * st.range); if h.is_empty(): break
				if not h.has("enemy"): world.impact(h.wall, 10, 6.0); break
				_ray_hit(h, d, ahead); skip.append(h.enemy); a = h.at
			world.fx.beam(self, from, tell, "chill", .075, .40); world.sfx.play("rail", .7); shake(.020)
		"flame":
			d *= 2 if two else 1; tell = from + f * st.range
			for g in get_tree().get_nodes_in_group("enemy"):
				var e: Vector3 = g.centre() - o; if g.dead or e.length() > st.range or e.length() > 1.2 and e.normalized().dot(ahead) < .90 or not _see(o, g.centre()): continue
				land(g, d * worth(g, st.fx), e.normalized() * .6, g.centre(), st.fx, false, 1); _fires[g] = _fires.get(g, 0.0) + d * .5; if _fx_t <= 0: world.hud.mark(false)
			world.sfx.play("flame", .30); k = .15
	if m not in Payload.SPEED: world.net.act(Net.SHOT, tell)
	_beam_to = tell if m == "beam" else Vector3.INF; var heavy: float = clampf(sqrt(st.damage / SHOT) / st.steady, .5, 2.4) * k; bloom = minf(bloom + SPREAD.shot * heavy, SPREAD.most); _kick_v += 52.0 * heavy
	if world.own.puppet: world.own.puppet.shot(heavy)
	_flash.light_color = Guns.FX[{"beam": "last", "rail": "chill", "flame": "ember"}.get(m, "boom")].c; _flash.light_energy = 2.5
	if m in ["missile", "grenade", "sticky"]: _muzzle.visible = true; _muzzle.position = player.cam.global_transform.affine_inverse() * muzzle(); _muzzle.rotation.z = randf() * TAU; _muzzle.scale = Vector3.ONE * .7; (_muzzle.material_override as StandardMaterial3D).albedo_color = Color(2.6, 1.75, .70)
	if ammo <= 0: reload()
func _ray_hit(h: Dictionary, d: float, way: Vector3): # lasers and rails: straight to the one they touch
	land(h.enemy, d * worth(h.enemy, st.fx) * (HEAD * (1 + st.fx.get("dead", 0.0)) if h.head else 1.0), way * (1.0 if st.mode == "beam" else 12.0) + Vector3.UP, h.at, st.fx, st.mode == "rail", 2 if st.mode == "beam" and randf() > .2 else 0); world.hud.mark(h.head)
func _bombs() -> Array: return get_tree().get_nodes_in_group("payload").filter(func(q): return q.whose == self and q.what == "sticky")
func detonate():
	var all := _bombs().filter(func(q): return q.stuck or q._t > .35); if all.is_empty(): return
	world.sfx.play("beep", .6); world.net.act(Net.DET, Vector3.ZERO)
	for q in all: q.boom()

func _shove():
	var o: Vector3 = player.cam.global_position; var f: Vector3 = -player.cam.global_basis.z; var got := false
	for g in get_tree().get_nodes_in_group("enemy"):
		var d: Vector3 = g.centre() - o; if g.dead or d.length() > 2.7 or d.normalized().dot(f) < .55 or not _see(o, g.centre()): continue
		_harm(g, st.melee, f * Vector3(1, 0, 1) * 9 + Vector3.UP * 2, st.melee > 40); world.fx.burst(g.centre(), .8); got = true
	if st.fx.has("quake"):
		world.fx.ring(player.global_position + f * Vector3(1, 0, 1) * .8 + Vector3.UP * .2, 14); world.sfx.at("thud", player.global_position, .9, .6); _shake = maxf(_shake, .024)
		for g in get_tree().get_nodes_in_group("enemy"): var d: Vector3 = g.global_position - player.global_position; if not g.dead and d.length() < 5.5: _harm(g, st.fx.quake, Vector3(d.x, 0, d.z).normalized() * 13 + Vector3.UP * 4, true); got = true
	if got: world.hud.mark(false); _shake = maxf(_shake, .012)
	else: var h := _ray(o, o + f * 2.0); if not h.is_empty(): world.impact(h, 3, 3.0)
func muzzle() -> Vector3: return barrel()[0]
func _moment() -> float:
	var m: Array = _swing.map
	var slope := func(i: int) -> float: return (m[i + 1][1] - m[i][1]) / (m[i + 1][0] - m[i][0]) if i >= 0 and i < m.size() - 1 else 0.0
	var bend := func(i: int) -> float: var a: float = slope.call(i - 1); var b: float = slope.call(i); return 2 * a * b / (a + b) if i > 0 and i < m.size() - 1 and a * b > 0 else (b if i == 0 else a) # how fast the clip runs as it passes a mark: no sudden gear changes
	for i in m.size() - 1:
		if _st < m[i + 1][0]:
			var h: float = m[i + 1][0] - m[i][0]; var u := clampf((_st - m[i][0]) / h, 0, 1); var u2 := u * u; var u3 := u2 * u
			return (2 * u3 - 3 * u2 + 1) * m[i][1] + (u3 - 2 * u2 + u) * h * bend.call(i) + (3 * u2 - 2 * u3) * m[i + 1][1] + (u3 - u2) * h * bend.call(i + 1)
	return m[-1][1]

func _process(dt):
	for i in 2: _kick_v += (-400.0 * _kick - 36.0 * _kick_v) * dt * .5; _kick += _kick_v * dt * .5 # recoil is a spring: it jumps back and always returns to the same place
	_flash.light_energy = lerpf(_flash.light_energy, 0, 1 - exp(-30 * dt)); _swap = move_toward(_swap, 0, dt * 3.6 * st.swap); shown = current if _swap < .5 else shown; _shake = lerpf(_shake, 0, 1 - exp(-11 * dt)); _view = _view.lerp(Vector3.ZERO, 1 - exp(-13 * dt)); player.cam.rotation = _view + Vector3(.0055 * _kick * (1 - .4 * aim), 0, 0); _ready_t += dt
	player.cam.h_offset = randfn(0, 1) * _shake; player.cam.v_offset = randfn(0, 1) * _shake; player.zoom = lerpf(1.0, st.zoom, aim * aim * (3 - 2 * aim))
	_muzzle.visible = _muzzle.visible and _ready_t < .045
	var eye_ := player.cam.global_transform; var seen_ := Bullet.meets(world, eye_.origin, eye_ * Vector3(0, 0, -maxf(st.range, RANGE))); var far: float = clampf(eye_.origin.distance_to(seen_.at), 3.0, RANGE) if not seen_.is_empty() else RANGE; _far = 1 / lerpf(1 / _far, 1 / far, 1 - exp(-18 * dt))
	on_target = _best(REACH, .90) != null if current == 0 else seen_.has("enemy")
	var up_: bool = not player.dead; arms.visible = up_; arms.sword.visible = shown == 0; arms.gun.visible = shown == 1; if not up_ or DisplayServer.get_name() == "headless": return
	if world.own.puppet and st.mode == "bow": Gear.draw(world.own._gun, charge_, ammo > 0 and reload_t <= 0 and _ready_t > .12 or charge_ > 0)
	if world.own.puppet: arms.visible = false; arms.hold.loose = move_toward(arms.hold.loose, 1.0 if reload_t > .22 or world.own.puppet.sprint else 0.0, dt * 7); _draw_trail(dt); return
	_pose(dt); _draw_trail(dt)
	if st.mode == "bow": Gear.draw(arms.gun, charge_, ammo > 0 and reload_t <= 0 and _ready_t > .12 or charge_ > 0)
	if st.mode == "flame" and _ready_t < .10 and shown == 1 and reload_t <= 0: # flames pour out every frame, not in puffs with every tick
		var mz := muzzle(); var fw := (eye_ * Vector3(0, 0, -st.range) - mz).normalized(); _pour += dt * 190; while _pour >= 1: _pour -= 1; world.fx.flame(mz + fw * randf_range(.05, .55), fw * st.range * randf_range(2.0, 3.4) + player.velocity + Vector3(randfn(0, 1.2), randfn(.2, .9), randfn(0, 1.2)), 1.15)
	if _beam_to.is_finite(): # the laser stays on the barrel and the crosshair between its ticks
		if _ready_t < .12 and shown == 1 and st.mode == "beam" and reload_t <= 0: var q := Bullet.meets(world, eye_.origin, eye_ * Vector3(0, 0, -st.range)); world.fx.beam(self, muzzle(), q.get("at", eye_ * Vector3(0, 0, -st.range)) if not (q.has("enemy") and st.fx.has("lance")) else eye_ * Vector3(0, 0, -eye_.origin.distance_to(_beam_to)), "last", .026 + .006 * sin(_clock * 60), .08)
		else: _beam_to = Vector3.INF

## The sword move being played and its moment, for the body.
func move_now() -> Array:
	if _swing.is_empty(): return ["", 0.0]
	var over: float = _swing.map[-1][0]; if _st <= over or not _swing.has("after"): return [_swing.clip, _moment()]
	return [_swing.after, _st - over] if _st < _swing.all - .16 else ["", 0.0]

## What your arms are doing right now.
func _pose(dt):
	var P := Player.S; var floor_ := player.grounded(); var sp := player.hspeed(); var a := aim * aim * (3 - 2 * aim); var gun := shown == 1; var calm := _ready_t > .45 and reload_t <= 0 and aim < .1 and _swing.is_empty()
	# standing, running, climbing
	if player.state == P.MANTLE: arms.base("ClimbUp_1m", 1.4)
	elif player.sprinting and player.state == P.NORMAL and sp > 7 and floor_ and calm: arms.base("Sprint_Loop", clampf(sp / 9.5, .8, 1.3))
	elif gun: arms.base("Pistol_Aim_Neutral")
	else: arms.base("Sword_Guard")
	var run: bool = arms._base in ["Sprint_Loop", "ClimbUp_1m"] and arms._full < .5; arms.reach.use("run" if run else ("gun" if gun else "sword"), 1 - exp(-(13 if not run else 9) * dt))
	# the gun is dead still and lined up with the crosshair. Only running, climbing and reloading move it about
	var H := arms.hold; H.on = gun; H.loose = move_toward(H.loose, 1.0 if run or reload_t > .22 else 0.0, dt * (6.5 if _ready_t > .3 or reload_t > 0 else 11.0)); H.left = move_toward(H.left, 0.0 if run else 1.0, dt * 6); arms.reach.move = H.loose if gun else 1.0
	H.look_at_ = arms.eye + Arms.Reach.view(Vector3(0, 0, _far))
	# attacking and reloading
	if not gun and not _swing.is_empty():
		var over: float = _swing.map[-1][0]
		if _st <= over or not _swing.has("after"): arms.act(_swing.clip, _moment(), .09)
		elif _st < _swing.all - .16: arms.act(_swing.after, _st - over, .16)
		else: arms.act("", 0, .26)
	elif gun and reload_t > 0: arms.act("Pistol_Reload", (1 - reload_t / st.reload) * 1.63, .22)
	else: arms.act("", 0, .26)
	# sway, bob and landing dip make the arms feel like yours
	var rot := Vector2(player.rotation.y, player.head.rotation.x); var dr := Vector2(wrapf(rot.x - _last_rot.x, -PI, PI), rot.y - _last_rot.y); _last_rot = rot; _sway = _sway.lerp((dr / maxf(dt, .001) * .008).limit_length(.05), 1 - exp(-12 * dt)); var w := clampf(sp / 9.5, 0, 1) if floor_ and player.state == P.NORMAL else 0.0
	var off := Vector3(cos(player._bob) * .010 * w + _sway.x * .4, absf(sin(player._bob)) * -.012 * w - _sway.y * .3 - player._dip * .2 + clampf(-player.velocity.y * .0018, -.015, .03) * (0.0 if floor_ else 1.0) - pow(sin(PI * _swap), 1.5) * .46, 0) * (1 - .8 * a); off.z += .032 * _kick * (1 - .4 * a)
	if _wait and _hold > CHARGE * .5: off += Vector3(randfn(0, 1), randfn(0, 1), 0) * (.003 if _hold >= charge() else .0012) # trembling while it is held back
	if _bash > 0 and gun: var bu := 1 - _bash / BASH; var push := sin(PI * minf(1, bu * 1.9)) if bu < .53 else 0.0; off += Vector3(-.05, .05, -.26) * push; _view.z = lerpf(_view.z, .02 * push, .3)
	off += AT_GUN if gun else AT_SWORD; arms.place(off + _off, Vector3(1.5 * _kick * (1 - .6 * a) - 24 * pow(sin(PI * _swap), 1.5) - _sway.y * 20, _sway.x * 20, 0)); _off = Vector3.ZERO
	arms.reach.aim = a if gun else 0.0; arms.reach.load_ = lerpf(arms.reach.load_, 1.0 if gun and reload_t > .12 else 0.0, 1 - exp(-9 * dt)); if _muzzle.visible: _muzzle.position = player.cam.global_transform.affine_inverse() * muzzle()
	arms.reload((1 - reload_t / st.reload) * 1.63 if gun and reload_t > 0 else -1.0)

func _draw_trail(dt):
	var seen: Callable = (func(v: Vector3) -> Vector3: return v) if world.own.puppet else arms.seen
	for q in _tp: q[2] += dt
	_tp = _tp.filter(func(q): return q[2] < TRAIL); var c := player.cam.global_transform.affine_inverse()
	if current == 0 and not _swing.is_empty() and not _wait and _st > _swing.hit - .06 and _st < _swing.hit + .10:
		var x: Transform3D = world.own._sword.global_transform if world.own.puppet else arms.sword.global_transform; var n := [c * seen.call(x * Vector3(0, .62 * Gear.BLADE_SIZE, 0)), c * seen.call(x * Vector3(0, 1.35 * Gear.BLADE_SIZE, 0)), 0.0]
		if not _tp.is_empty() and _tp[-1][2] < .05: # fill in between frames along a curve, so the smear is round
			var o: Array = _tp[-1]
			for i in range(1, 6): var f := i / 6.0; var m0: Vector3 = o[0].lerp(n[0], f).normalized() * lerpf(o[0].length(), n[0].length(), f); var m1: Vector3 = o[1].lerp(n[1], f).normalized() * lerpf(o[1].length(), n[1].length(), f); _tp.append([m0, m1, o[2] * (1 - f)])
		_tp.append(n)
	_trail.clear_surfaces(); if _tp.size() < 2: return
	var hot := Color(.62, .96, .95) if _swing.is_empty() or _swing.name.begins_with("light") else Color(1, .95, .74); var edge := Color(.10, .92, .88) if hot.r < .9 else Color(1, .62, .22)
	# three bands across: soft teal, white-hot middle, sharp bright rim
	for band in [[0.0, .45, .0, .22], [.45, .96, .22, .50], [.96, 1.0, .75, .0]]:
		_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for q in _tp:
			var life: float = 1 - q[2] / TRAIL; var k := edge.lerp(hot, clampf(life * 2.2 - .45, 0, 1)); var al := pow(clampf(life * 1.9, 0, 1), 1.2)
			_trail.surface_set_color(Color(k, al * band[2])); _trail.surface_add_vertex(q[0].lerp(q[1], band[0])); _trail.surface_set_color(Color(k, al * band[3])); _trail.surface_add_vertex(q[0].lerp(q[1], band[1]))
		_trail.surface_end()
