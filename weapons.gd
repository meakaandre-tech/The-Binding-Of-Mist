class_name Weapons extends Node3D
## Hammer and rifle, held in view. Sits on the player's camera.

const LIGHT := 30.0
const HEAVY := 85.0
const SPRINT_HIT := 60.0        # first hit out of a sprint
const REACH := 3.1
const ARC := .35                # cosine of half the swing's width
const CHARGE := .32             # hold this long for a heavy
const LUNGE := 13.5
const SHOT := 24.0
const HEAD := 1.6
const RATE := 6.0               # shots a second
const MAG := 20
const RELOAD := 1.5

var world
var player: Player
var current := 0                # 0 hammer, 1 rifle
var ammo := MAG
var reload_t := 0.0
var _hammer: Node3D
var _rifle: Node3D
var _swing := {}                # the attack being played
var _st := 0.0
var _side := 1
var _hold := 0.0
var _held := false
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
var _hands: Array = []          # each hand holds a grip; its forearm always points back to the elbow
const WRIST := Vector3(.047, -.015, .145)
var _pose := [Vector3.ZERO, Vector3.ZERO]
var aim := 0.0
var _muzzle: MeshInstance3D
var _run := 0.0
var on_target := false
var _trail := ImmediateMesh.new()
var _tp: Array = []             # recent hammer head positions: inner, outer, time

# poses: time, position, rotation in degrees
const IDLE := [Vector3(.42, -.46, -.66), Vector3(-16, 16, -20)]
const SWINGS := {
	"light_r": {"k": [[0.0, IDLE[0], IDLE[1]], [.11, Vector3(.52, -.10, -.50), Vector3(8, -38, -62)], [.19, Vector3(-.20, -.24, -.72), Vector3(-58, 42, 62)], [.27, Vector3(-.40, -.36, -.52), Vector3(-52, 70, 80)], [.48, IDLE[0], IDLE[1]]], "hit": .15, "end": .30, "stop": .06, "snd": "swing"},
	"light_l": {"k": [[0.0, Vector3(-.36, -.34, -.54), Vector3(-40, 60, 70)], [.10, Vector3(-.42, -.10, -.50), Vector3(6, 46, 66)], [.18, Vector3(.26, -.24, -.72), Vector3(-58, -34, -56)], [.27, Vector3(.50, -.36, -.52), Vector3(-50, -58, -70)], [.48, IDLE[0], IDLE[1]]], "hit": .14, "end": .30, "stop": .06, "snd": "swing"},
	"heavy": {"k": [[0.0, Vector3(.30, .06, -.42), Vector3(48, 4, -10)], [.07, Vector3(.26, .10, -.40), Vector3(58, 2, -6)], [.16, Vector3(.10, -.34, -.80), Vector3(-92, 4, 4)], [.34, Vector3(.10, -.44, -.76), Vector3(-104, 4, 4)], [.62, IDLE[0], IDLE[1]]], "hit": .13, "end": .46, "stop": .12, "snd": "heavy"},
	"sprint": {"k": [[0.0, Vector3(.50, -.12, -.44), Vector3(0, -50, -80)], [.05, Vector3(.54, -.14, -.42), Vector3(4, -58, -84)], [.16, Vector3(-.24, -.18, -.78), Vector3(-70, 50, 78)], [.30, Vector3(-.46, -.30, -.52), Vector3(-60, 84, 92)], [.58, IDLE[0], IDLE[1]]], "hit": .11, "end": .42, "stop": .10, "snd": "heavy"}}
const CHARGED := [Vector3(.30, .06, -.42), Vector3(50, 4, -10)]
const R_IDLE := [Vector3(.25, -.25, -.46), Vector3(0, 2, 0)]
const R_AIM := [Vector3(0, -.172, -.42), Vector3(0, 0, 0)]

func _ready():
	var M: Dictionary = world.view_mats
	_hammer = Node3D.new(); add_child(_hammer); _rifle = Node3D.new(); add_child(_rifle)
	var F := Transform3D(); var put := func(n: Node3D, k: String, a: Array):
		var i := MeshInstance3D.new(); i.mesh = Kit.merge(a); i.material_override = M[k]; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.extra_cull_margin = 4; n.add_child(i)
	var hand := func(n: Node3D, grip: Transform3D, elbow: Vector3):
		var fist := Node3D.new(); add_child(fist); var arm := Node3D.new(); add_child(arm)
		for q in [["fist", "glove", fist], ["cuff", "brass", arm], ["sleeve", "sleeve", arm]]: var i := MeshInstance3D.new(); i.mesh = load("res://models/%s.obj" % q[0]); i.material_override = M[q[1]]; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.extra_cull_margin = 4; q[2].add_child(i); if q[2] == arm: i.position = -WRIST
		_hands.append({"on": n, "grip": grip, "elbow": elbow, "fist": fist, "arm": arm})
	# hammer: grip at the origin, shaft up Y, head facing -Z
	put.call(_hammer, "wood", [[Kit.lathe([[0, -.20], [.034, -.20], [.040, -.17], [.030, -.12], [.025, .0], [.024, .25], [.028, .50]], 18), F]])
	put.call(_hammer, "brass", [[Kit.ring(.045, .02, .03, .005), Kit.X(Vector3(0, -.17, 0))], [Kit.ring(.046, .022, .045, .005), Kit.X(Vector3(0, .40, 0))], [Kit.lathe([[.03, 0], [.052, .01], [.052, .05], [.03, .08], [0, .085]], 18), Kit.X(Vector3(0, .665, 0))]])
	var z := Vector3(0, 0, -1)
	put.call(_hammer, "teal", [[Kit.rbox(Vector3(.17, .19, .20), .045), Kit.X(Vector3(0, .565, 0))]])
	put.call(_hammer, "steel", [[Kit.lathe([[0, .0], [.115, .0], [.135, .02], [.135, .075], [.115, .10], [.075, .115], [.075, .15]], 28), Transform3D(Kit.X(Vector3.ZERO, -z).basis, Vector3(0, .565, -.245))], [Kit.lathe([[0, .0], [.045, .01], [.075, .05], [.085, .09], [.075, .13]], 24), Transform3D(Kit.X(Vector3.ZERO, z).basis, Vector3(0, .565, .215))]])
	put.call(_hammer, "spark", [[Kit.rbox(Vector3(.178, .09, .10), .03), Kit.X(Vector3(0, .565, 0))]]); hand.call(_hammer, Transform3D(Basis(), Vector3(-.012, .03, .008)), Vector3(.46, -.66, -.02))
	# rifle: grip behind the origin, barrel down -Z
	var B := Kit.X(Vector3.ZERO, z).basis
	put.call(_rifle, "teal", [[Kit.rbox(Vector3(.085, .115, .34), .03), Kit.X(Vector3(0, .055, -.06))], [Kit.rbox(Vector3(.06, .035, .20), .015), Kit.X(Vector3(0, .125, -.02))]])
	put.call(_rifle, "steel", [[Kit.lathe([[.026, 0], [.026, .40], [.034, .41], [.034, .50], [.022, .505], [.022, .40]], 20), Transform3D(B, Vector3(0, .075, -.36))]])
	put.call(_rifle, "brass", [[Kit.ring(.050, .024, .022, .005), Transform3D(B, Vector3(0, .075, -.24))], [Kit.ring(.050, .024, .022, .005), Transform3D(B, Vector3(0, .075, -.37))], [Kit.ring(.036, .012, .02, .005), Transform3D(B, Vector3(0, .075, -.62))], [Kit.rbox(Vector3(.012, .03, .012), .004), Kit.X(Vector3(0, .125, -.83))], [Kit.rbox(Vector3(.012, .024, .02), .004), Kit.X(Vector3(-.018, .152, .03))], [Kit.rbox(Vector3(.012, .024, .02), .004), Kit.X(Vector3(.018, .152, .03))], [Kit.ring(.034, .010, .008, .003), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, -.02, .03))]])
	put.call(_rifle, "spark", [[Kit.lathe([[.038, 0], [.038, .11]], 20), Transform3D(B, Vector3(0, .075, -.25))]])
	put.call(_rifle, "wood", [[Kit.rbox(Vector3(.062, .11, .30), .028), Transform3D(Basis(Vector3.RIGHT, .16), Vector3(0, .015, .26))], [Kit.rbox(Vector3(.05, .15, .06), .022), Transform3D(Basis(Vector3.RIGHT, -.30), Vector3(0, -.055, .075))], [Kit.rbox(Vector3(.06, .055, .24), .024), Kit.X(Vector3(0, .015, -.36))]])
	put.call(_rifle, "navy", [[Kit.rbox(Vector3(.05, .16, .09), .018), Transform3D(Basis(Vector3.RIGHT, .12), Vector3(0, -.055, -.10))]])
	hand.call(_rifle, Transform3D(Basis(Vector3.RIGHT, -.30), Vector3(-.012, -.055, .085)), Vector3(.44, -.52, .10)); hand.call(_rifle, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, -.004, -.36)), Vector3(-.42, -.62, -.10))
	_flash = OmniLight3D.new(); _flash.light_color = Color(.4, 1, .9); _flash.omni_range = 6; _flash.light_energy = 0; _flash.position = Vector3(.2, -.1, -1.2); add_child(_flash)
	# muzzle flash: a little star that lives for a few hundredths of a second
	var sm := SurfaceTool.new(); sm.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 7: var a := TAU * k / 7; var d := Vector3(cos(a), sin(a), 0); var e := Vector3(-sin(a), cos(a), 0) * .035; var L := .20 if k % 2 == 0 else .12; for v in [Vector3(0, 0, -.26 if k == 0 else 0.0), d * L, e, d * L, Vector3.ZERO, -e]: sm.add_vertex(v)
	_muzzle = MeshInstance3D.new(); _muzzle.mesh = sm.commit(); var mm := StandardMaterial3D.new(); mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mm.albedo_color = Color(.9, 2.2, 2.0); mm.cull_mode = BaseMaterial3D.CULL_DISABLED; _muzzle.material_override = mm; _muzzle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _rifle.add_child(_muzzle); _muzzle.position = Vector3(0, .075, -.90); _muzzle.visible = false
	var tr := MeshInstance3D.new(); tr.mesh = _trail; tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; tr.extra_cull_margin = 8; add_child(tr); var tm := StandardMaterial3D.new(); tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; tm.vertex_color_use_as_albedo = true; tm.cull_mode = BaseMaterial3D.CULL_DISABLED; tm.no_depth_test = true; tm.disable_fog = true; tm.render_priority = -1; tr.material_override = tm
	_rifle.visible = false; _pose = IDLE.duplicate()

func busy() -> bool: return not _swing.is_empty() and _st < _swing.end
func select(i: int):
	if i == current or busy(): return
	current = i; _swap = 1.0; reload_t = 0; _hold = 0; _held = false; _swing = {}; world.sfx.play("reload", .25, 1.3)

func _physics_process(dt):
	_clock += dt; _shot_t -= dt; _queued -= dt
	if player.dead: _held = false; _hold = 0; return
	if Input.is_action_just_pressed("weapon1"): select(0)
	if Input.is_action_just_pressed("weapon2"): select(1)
	if Input.is_action_just_pressed("swap"): select(1 - current)
	if current == 0: _melee(dt)
	else: _gun(dt)

func _melee(dt):
	aim = 0
	if Input.is_action_just_pressed("attack"):
		if player.sprinting and player.hspeed() > 8.0 and not busy(): _begin("sprint"); return
		_held = true; _hold = 0
	if _held and Input.is_action_pressed("attack"): _hold += dt
	if _held and not Input.is_action_pressed("attack"):
		_held = false
		if _hold >= CHARGE and not busy(): _begin("heavy")
		else: _queued = .25
		_hold = 0
	if _queued > 0 and not busy() and not _held: _queued = 0; _side = -_side if (not _swing.is_empty() and _st < .6) else 1; _begin("light_r" if _side > 0 else "light_l")
	if _swing.is_empty(): return
	if _stop > 0: _stop -= dt; return
	var was := _st; _st += dt
	if was < _swing.hit and _st >= _swing.hit: _strike()
	if _st >= _swing.k[-1][0]: _swing = {}

func _begin(n: String):
	_swing = SWINGS[n].duplicate(); _swing.name = n; _st = 0; world.sfx.play(_swing.snd, .42); 
	if n == "heavy": player.say("Heavy hit")
	if n == "sprint": player.say("Sprint attack")
	var f := -player.global_basis.z
	if n == "heavy" and _clock - _lunge_at > .8: # the lunge also works as a movement trick, in the air too
		_lunge_at = _clock; var v := maxf(LUNGE, Vector3(player.velocity.x, 0, player.velocity.z).dot(f)); player.velocity = Vector3(f.x * v, maxf(player.velocity.y, 2.5), f.z * v); player.lunge_t = .20
	elif n.begins_with("light"): # small step towards whoever you are aiming at
		var g := _best(4.6, .86)
		if g and player.is_on_floor(): var d: Vector3 = g.global_position - player.global_position; d.y = 0; if d.length() > 1.9: player.velocity += d.normalized() * minf(6.0, d.length() * 1.9); player.lunge_t = .12

func _best(reach: float, c: float) -> Node3D:
	var b: Node3D = null; var bs := c; var o: Vector3 = player.cam.global_position; var f: Vector3 = -player.cam.global_basis.z
	for g in get_tree().get_nodes_in_group("enemy"):
		if g.dead: continue
		var d: Vector3 = g.centre() - o; if d.length() < reach and d.normalized().dot(f) > bs: bs = d.normalized().dot(f); b = g
	return b

func _strike():
	var o: Vector3 = player.cam.global_position; var f: Vector3 = -player.cam.global_basis.z; var flat := Vector3(f.x, 0, f.z).normalized(); var n: String = _swing.name; var got := 0
	var dmg: float = {"heavy": HEAVY, "sprint": SPRINT_HIT}.get(n, LIGHT); var push: float = {"heavy": 13.0, "sprint": 15.0}.get(n, 5.0)
	for g in get_tree().get_nodes_in_group("enemy"):
		if g.dead: continue
		var d: Vector3 = g.centre() - o; var fl := Vector3(d.x, 0, d.z)
		if fl.length() > REACH or absf(d.y) > 2.3 or (fl.length() > .8 and fl.normalized().dot(flat) < (ARC if n != "heavy" else .72)): continue
		if not _see(o, g.centre()): continue
		g.hit(dmg, (fl.normalized() * .8 + flat * .4).normalized() * push + Vector3.UP * (3.5 if push > 10 else 1.5), push > 10); got += 1; world.fx.chips(g.centre() - fl.normalized() * .25, -f, world.mats.goblin, 6 if push < 10 else 12, 5)
	for r in get_tree().get_nodes_in_group("rock"): # bat thrown rocks back where they came from
		if r.friendly: continue
		var d: Vector3 = r.global_position - o; if d.length() < REACH + .9 and d.normalized().dot(f) > .2: r.bat(f); got += 1; player.say("Sent it back!")
	if got > 0:
		_stop = _swing.stop; _shake = maxf(_shake, .012 if push < 10 else .030); world.hud.mark(push > 10)
	else:
		var h := _ray(o, o + f * REACH)
		if not h.is_empty(): world.sfx.at("clang" if h.normal.y < .6 else "thud", h.position, .5); world.fx.chips(h.position, h.normal, world.mats.loose, 6, 4); _stop = .05; _shake = maxf(_shake, .010)
	if n == "heavy" and got == 0 or n == "heavy" and player.is_on_floor(): # slam the ground
		var a := o + flat * 2.0; var gr := _ray(a, a + Vector3.DOWN * 3.2)
		if not gr.is_empty(): world.fx.ring(gr.position, 11); world.sfx.at("thud", gr.position, .8, .6); _shake = maxf(_shake, .022)
	if n == "sprint": player.end_sprint()

func _ray(a: Vector3, b: Vector3) -> Dictionary: return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
func _see(a: Vector3, b: Vector3) -> bool: return _ray(a, b).is_empty()

func _gun(dt):
	aim = move_toward(aim, 1.0 if Input.is_action_pressed("aim") and reload_t <= 0 else 0.0, dt * 7)
	if reload_t > 0:
		reload_t -= dt; if reload_t <= 0: ammo = MAG; world.sfx.play("reload", .4)
		return
	if (Input.is_action_just_pressed("reload") and ammo < MAG) or (ammo <= 0 and Input.is_action_just_pressed("attack")): reload_t = RELOAD; world.sfx.play("reload", .4, .8); return
	if Input.is_action_pressed("attack") and _shot_t <= 0 and ammo > 0 and _swap < .3: _fire()

func _fire():
	_shot_t = 1.0 / RATE; if player.state != Player.S.SLIDE: ammo -= 1 # sliding shots are free
	var o: Vector3 = player.cam.global_position; var sp := lerpf(.012, .002, aim); var f: Vector3 = (-player.cam.global_basis.z + player.cam.global_basis.x * randfn(0, sp) + player.cam.global_basis.y * randfn(0, sp)).normalized()
	var h := _ray(o, o + f * 120); var L: float = o.distance_to(h.position) if not h.is_empty() else 120.0; var tg: Node3D = null; var head := false
	for g in get_tree().get_nodes_in_group("enemy"):
		if g.dead: continue
		for part in [[g.global_position + Vector3.UP * 1.0 * g.size, .34 * g.size, true], [g.global_position + Vector3.UP * .48 * g.size, .36 * g.size, false]]:
			var t := (part[0] - o as Vector3).dot(f); if t > 0 and t < L and (o + f * t).distance_to(part[0]) < part[1]: L = t; tg = g; head = part[2]
	var e := o + f * L; world.fx.tracer(_rifle.global_transform * Vector3(0, .075, -.9), e); world.sfx.play("shot", .42)
	if tg: tg.hit(SHOT * (HEAD if head else 1.0), f * 4 + Vector3.UP, false); world.fx.chips(e, -f, world.mats.goblin, 5, 4); world.hud.mark(head)
	elif not h.is_empty(): world.fx.chips(e, h.normal, world.mats.loose, 4, 3)
	_muzzle.visible = true; _muzzle.rotation.z = randf() * TAU; _muzzle.scale = Vector3.ONE * randf_range(.8, 1.25); _kick = 1.0; _flash.light_energy = 3.0; player.look(randf_range(-.002, .002), .006 * (1 - .4 * aim))
	if ammo <= 0: reload_t = RELOAD; world.sfx.play("reload", .4, .8)

func _process(dt):
	_kick = lerpf(_kick, 0, 1 - exp(-16 * dt)); _flash.light_energy = lerpf(_flash.light_energy, 0, 1 - exp(-30 * dt)); _swap = move_toward(_swap, 0, dt * 5); _shake = lerpf(_shake, 0, 1 - exp(-11 * dt))
	player.cam.h_offset = randfn(0, 1) * _shake; player.cam.v_offset = randfn(0, 1) * _shake; player.zoom = lerpf(1.0, .72, aim * aim * (3 - 2 * aim))
	_muzzle.visible = _muzzle.visible and _shot_t > 1.0 / RATE - .045; _run = lerpf(_run, 1.0 if player.sprinting and player.state == Player.S.NORMAL and player.hspeed() > 7 and _swing.is_empty() and not _held and aim < .1 and reload_t <= 0 and _shot_t < -.25 else 0.0, 1 - exp(-9 * dt))
	on_target = _best(REACH if current == 0 else 60.0, .90 if current == 0 else .9985) != null
	_hammer.visible = current == 0; _rifle.visible = current == 1
	# sway, bob and landing dip make the weapon feel held
	var rot := Vector2(player.rotation.y, player.head.rotation.x); var dr := Vector2(wrapf(rot.x - _last_rot.x, -PI, PI), rot.y - _last_rot.y); _last_rot = rot; _sway = _sway.lerp((dr / maxf(dt, .001) * .010).limit_length(.07), 1 - exp(-12 * dt))
	var sp := clampf(player.hspeed() / 9.5, 0, 1) if player.is_on_floor() and player.state == Player.S.NORMAL else 0.0
	var off := Vector3(cos(player._bob) * .016 * sp + _sway.x * .5, absf(sin(player._bob)) * -.018 * sp - _sway.y * .4 - player._dip * .25 + clampf(-player.velocity.y * .0022, -.02, .035) * (0.0 if player.is_on_floor() else 1.0) - sin(PI * _swap) * .30, 0); var tw := Vector3(-_sway.y * 60, _sway.x * 60, _sway.x * 45)
	off += Vector3(0, -.11 if current == 0 else -.04, .02) * _run; tw += (Vector3(-20, 0, -12) if current == 0 else Vector3(-14, 26, 10)) * _run # carried lower while sprinting
	if current == 0:
		var t := [IDLE[0], IDLE[1]]; var sharp := 14.0
		if _held and _hold > .10: t = CHARGED.duplicate(); var c := clampf((_hold - CHARGE) * 4, 0, 1); t[0] += Vector3(randfn(0, 1), randfn(0, 1), 0) * .003 * c
		if not _swing.is_empty():
			var k: Array = _swing.k; sharp = 60.0
			for i in k.size() - 1: if _st < k[i + 1][0]: var u := clampf((_st - k[i][0]) / (k[i + 1][0] - k[i][0]), 0, 1); u = u * u * (3 - 2 * u); t = [k[i][1].lerp(k[i + 1][1], u), k[i][2].lerp(k[i + 1][2], u)]; break
		_pose[0] = _pose[0].lerp(t[0], 1 - exp(-sharp * dt)); _pose[1] = _pose[1].lerp(t[1], 1 - exp(-sharp * dt)); _hammer.position = _pose[0] + off; _hammer.rotation_degrees = _pose[1] + tw
	else:
		var a := aim * aim * (3 - 2 * aim); var rl := sin(PI * clampf(reload_t / RELOAD, 0, 1)) if reload_t > 0 else 0.0
		_rifle.position = R_IDLE[0].lerp(R_AIM[0], a) + off * (1 - .75 * a) + Vector3(0, -.10 * rl, .055 * _kick); _rifle.rotation_degrees = R_IDLE[1].lerp(R_AIM[1], a) + tw * (1 - .7 * a) + Vector3(3.5 * _kick * (1 - .6 * a) - 18 * rl, 0, 34 * rl)
	_draw_trail(dt)
	for h in _hands:
		h.fist.visible = h.on.visible; h.arm.visible = h.on.visible
		var g: Transform3D = h.on.transform * h.grip; var y := g.basis.y.normalized(); var to: Vector3 = h.elbow - g.origin; var z := to - y * to.dot(y); if z.length() < .05: z = g.basis.z
		z = z.normalized(); var b := Basis(y.cross(z), y, z); h.fist.transform = Transform3D(b, g.origin); var wr := g.origin + b * WRIST; var d: Vector3 = (h.elbow - wr).normalized().lerp(z, .25).normalized(); var x := y.cross(d).normalized() if absf(y.dot(d)) < .98 else b.x
		h.arm.transform = Transform3D(Basis(x, d.cross(x), d) * Basis(Vector3.RIGHT, -.11), wr).scaled_local(Vector3(1, 1, maxf(1.35, wr.distance_to(h.elbow) / .26)))

func _draw_trail(dt):
	for q in _tp: q[2] += dt
	_tp = _tp.filter(func(q): return q[2] < .11)
	if current == 0 and not _swing.is_empty() and _st > _swing.hit - .08 and _st < _swing.hit + .07: _tp.append([_hammer.transform * Vector3(0, .40, 0), _hammer.transform * Vector3(0, .72, 0), 0.0])
	_trail.clear_surfaces(); if _tp.size() < 2: return
	var c := Color(1, .86, .50) if _swing.is_empty() or _swing.name in ["heavy", "sprint"] else Color(.85, 1, .97)
	_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _tp.size(): var q: Array = _tp[i]; var a: float = clampf(1 - q[2] / .11, 0, 1) * minf(1, i * .5); _trail.surface_set_color(Color(c, a * .05)); _trail.surface_add_vertex(q[0]); _trail.surface_set_color(Color(c, a * .55)); _trail.surface_add_vertex(q[1])
	_trail.surface_end()
