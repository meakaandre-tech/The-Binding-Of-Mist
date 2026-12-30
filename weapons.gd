class_name Weapons extends Node3D
## Sword and rifle, held in view. Sits on the player's camera.

const LIGHT := 30.0
const HEAVY := 85.0
const SPRINT_HIT := 60.0        # first hit out of a sprint
const REACH := 3.5
const ARC := .35                # cosine of half the swing's width
const CHARGE := .45             # hold this long for a heavy
const LUNGE := 13.5
const SHOT := 24.0
const HEAD := 1.6
const RATE := 6.0               # shots a second
const MAG := 20
const RELOAD := 1.5

var world
var player: Player
var current := 0                # 0 sword, 1 rifle
var ammo := MAG
var reload_t := 0.0
var _sword: Node3D
var _rifle: Node3D
var _swing := {}                # the attack being played
var _st := 0.0
var _side := 1
var _hold := 0.0
var _held := false
var _from := Transform3D()      # where the sword was when this swing began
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
var _hands: Array = []          # each hand holds a grip; its forearm always points back to the elbow
const WRIST := Vector3(.047, -.015, .145)
var _pose := [Vector3.ZERO, Vector3.ZERO]
var aim := 0.0
var _mag: Node3D                # the magazine and bolt move on their own while reloading
var _bolt: Node3D
var _glass: ShaderMaterial      # spark in the chamber: goes dark when empty
var _left := {}                 # the hand on the front of the rifle
var _rl := 0.0                  # how far through the reload, 0 to 1
var _muzzle: MeshInstance3D
var _run := 0.0
var on_target := false
var _trail := ImmediateMesh.new()
var _tp: Array = []             # recent sword positions: grip end, far end, age
var _tl := 0.0
var _view := Vector3.ZERO       # small camera push from swings and hits

# The sword rests like this: position, rotation in degrees.
const IDLE := [Vector3(.42, -.46, -.66), Vector3(-16, 16, -20)]
# Swings are arcs. The arm goes round the shoulder and the sword trails behind it, then whips past.
# Each row: time, arm angle, sword angle, hand height, upward tilt. 0 is straight ahead, + is to the right.
# Everything up to WIND happens the moment you press; the sword leaves the view, then crosses it in a tenth of a second.
const WIND := .19
const SWINGS := {
	"light_r": {"k": [[.05, 80, 125, -.36, .30], [WIND, 104, 178, -.20, .22], [.222, 48, 112, -.30, .30], [.255, -14, 8, -.36, .26], [.295, -76, -84, -.42, .14], [.37, -104, -138, -.46, -.05], [.50, -96, -130, -.95, .0], [.53, -8, -80, -.80, .10], [.74]], "hit": .245, "end": .39, "stop": .035},
	"light_l": {"k": [[.05, -84, -125, -.42, .10], [WIND, -104, -178, -.36, .05], [.222, -50, -112, -.44, .16], [.255, 14, -8, -.37, .26], [.295, 76, 84, -.30, .34], [.37, 104, 138, -.26, .30], [.50, 104, 130, -.70, .30], [.53, 74, 52, -.85, .35], [.74]], "hit": .245, "end": .39, "stop": .035},
	"sprint": {"k": [[.04, 84, 130, -.30, .35], [.14, 108, 190, -.10, .30], [.175, 48, 118, -.22, .42], [.21, -16, 8, -.36, .24], [.25, -84, -92, -.50, .0], [.36, -112, -150, -.55, -.10], [.52, -96, -130, -1.0, .0], [.55, -8, -80, -.80, .10], [.80]], "hit": .20, "end": .50, "stop": .07},
	"heavy": {"over": true, "k": [[.05, 80, 172, -.42, 0], [.085, 42, 95, -.40, 0], [.12, -4, 2, -.36, 0], [.16, -26, -34, -.36, 0], [.36, -30, -40, -.40, 0], [.50, -62, -70, -.85, 0], [.74]], "hit": .12, "end": .52, "stop": .08}}
const CHARGED := [Vector3(.36, .02, -.42), Vector3(62, 6, -14)]
const TRAIL := .115             # how long the smear behind the sword lasts
const R_IDLE := [Vector3(.25, -.25, -.46), Vector3(0, 2, 0)]
const R_AIM := [Vector3(0, -.172, -.42), Vector3(0, 0, 0)]

func _ready():
	var M: Dictionary = world.view_mats
	_sword = Node3D.new(); add_child(_sword); _rifle = Node3D.new(); add_child(_rifle)
	var F := Transform3D(); var put := func(n: Node3D, k: String, a: Array):
		var i := MeshInstance3D.new(); i.mesh = Kit.merge(a); i.material_override = M[k]; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.extra_cull_margin = 4; n.add_child(i)
	var hand := func(n: Node3D, grip: Transform3D, elbow: Vector3):
		var fist := Node3D.new(); add_child(fist); var arm := Node3D.new(); add_child(arm)
		for q in [["fist", "glove", fist], ["cuff", "brass", arm], ["sleeve", "sleeve", arm]]: var i := MeshInstance3D.new(); i.mesh = load("res://models/%s.obj" % q[0]); i.material_override = M[q[1]]; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.extra_cull_margin = 4; q[2].add_child(i); if q[2] == arm: i.position = -WRIST
		_hands.append({"on": n, "grip": grip, "elbow": elbow, "fist": fist, "arm": arm})
	# sword: grip at the origin, blade up Y, cutting edge facing -Z
	var z := Vector3(0, 0, -1)
	put.call(_sword, "steel", [[_blade(), F]])
	put.call(_sword, "spark", [[Kit.rbox(Vector3(.040, .88, .022), .008), Kit.X(Vector3(0, .61, .030))]]) # spark burning in a slot along the spine
	put.call(_sword, "wood", [[Kit.lathe([[0, -.17], [.030, -.17], [.034, -.13], [.027, -.09], [.031, -.04], [.027, .01], [.031, .06], [.028, .10]], 16), F]])
	put.call(_sword, "brass", [[Kit.rbox(Vector3(.085, .045, .25), .018), Kit.X(Vector3(0, .115, -.005))], [Kit.lathe([[0, -.235], [.034, -.225], [.046, -.20], [.040, -.175], [.028, -.165]], 18), F],
		[Kit.tube([Vector3(0, .10, -.115), Vector3(0, .04, -.150), Vector3(0, -.09, -.145), Vector3(0, -.175, -.085), Vector3(0, -.20, -.02)], .013, 10), F], # knuckle guard, made from pipe
		[Kit.ring(.030, .012, .012, .003), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(.050, .115, .06))], [Kit.rbox(Vector3(.058, .034, .10), .010), Kit.X(Vector3(0, .205, .030))], [Kit.rbox(Vector3(.058, .034, .10), .010), Kit.X(Vector3(0, 1.03, .030))]])
	put.call(_sword, "teal", [[Kit.rbox(Vector3(.062, .085, .115), .020), Kit.X(Vector3(0, .165, .018))]])
	hand.call(_sword, Transform3D(Basis(), Vector3(-.012, -.03, .008)), Vector3(.46, -.66, -.02))
	# rifle: grip behind the origin, barrel down -Z
	var B := Kit.X(Vector3.ZERO, z).basis
	put.call(_rifle, "teal", [[Kit.rbox(Vector3(.085, .115, .34), .03), Kit.X(Vector3(0, .055, -.06))], [Kit.rbox(Vector3(.06, .035, .20), .015), Kit.X(Vector3(0, .125, -.02))]])
	put.call(_rifle, "steel", [[Kit.lathe([[.026, 0], [.026, .40], [.034, .41], [.034, .50], [.022, .505], [.022, .40]], 20), Transform3D(B, Vector3(0, .075, -.36))]])
	put.call(_rifle, "brass", [[Kit.ring(.050, .024, .022, .005), Transform3D(B, Vector3(0, .075, -.24))], [Kit.ring(.050, .024, .022, .005), Transform3D(B, Vector3(0, .075, -.37))], [Kit.ring(.036, .012, .02, .005), Transform3D(B, Vector3(0, .075, -.62))], [Kit.rbox(Vector3(.012, .03, .012), .004), Kit.X(Vector3(0, .125, -.83))], [Kit.rbox(Vector3(.012, .024, .02), .004), Kit.X(Vector3(-.018, .152, .03))], [Kit.rbox(Vector3(.012, .024, .02), .004), Kit.X(Vector3(.018, .152, .03))], [Kit.ring(.034, .010, .008, .003), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, -.02, .03))]])
	put.call(_rifle, "spark", [[Kit.lathe([[.038, 0], [.038, .11]], 20), Transform3D(B, Vector3(0, .075, -.25))]]); _glass = M.spark.duplicate(); _rifle.get_child(-1).material_override = _glass
	put.call(_rifle, "wood", [[Kit.rbox(Vector3(.062, .11, .30), .028), Transform3D(Basis(Vector3.RIGHT, .16), Vector3(0, .015, .26))], [Kit.rbox(Vector3(.05, .15, .06), .022), Transform3D(Basis(Vector3.RIGHT, -.30), Vector3(0, -.055, .075))], [Kit.rbox(Vector3(.06, .055, .24), .024), Kit.X(Vector3(0, .015, -.36))]])
	_mag = Node3D.new(); _rifle.add_child(_mag); var mb := Basis(Vector3.RIGHT, .12)
	put.call(_mag, "navy", [[Kit.rbox(Vector3(.05, .19, .09), .016), Transform3D(mb, Vector3(0, -.070, -.10))]])
	put.call(_mag, "brass", [[Kit.rbox(Vector3(.058, .022, .098), .008), Transform3D(mb, Vector3(0, -.160, -.111))], [Kit.rbox(Vector3(.056, .014, .096), .005), Transform3D(mb, Vector3(0, -.075, -.101))]])
	put.call(_mag, "spark", [[Kit.rbox(Vector3(.054, .060, .020), .006), Transform3D(mb, Vector3(0, -.118, -.106))]])
	_bolt = Node3D.new(); _rifle.add_child(_bolt); var bx := Basis(Vector3.BACK, PI / 2)
	put.call(_bolt, "steel", [[Kit.lathe([[0, 0], [.011, 0], [.011, .055]], 12), Transform3D(bx, Vector3(-.035, .085, .02))]])
	put.call(_bolt, "brass", [[Kit.lathe([[0, 0], [.018, .003], [.022, .014], [.018, .028], [0, .032]], 14), Transform3D(bx, Vector3(-.085, .085, .02))]])
	hand.call(_rifle, Transform3D(Basis(Vector3.RIGHT, -.30), Vector3(-.012, -.055, .085)), Vector3(.44, -.52, .10)); hand.call(_rifle, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, -.004, -.36)), Vector3(-.42, -.62, -.10)); _left = _hands[-1]
	_flash = OmniLight3D.new(); _flash.light_color = Color(.4, 1, .9); _flash.omni_range = 6; _flash.light_energy = 0; _flash.position = Vector3(.2, -.1, -1.2); add_child(_flash)
	# muzzle flash: a little star that lives for a few hundredths of a second
	var sm := SurfaceTool.new(); sm.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 7: var a := TAU * k / 7; var d := Vector3(cos(a), sin(a), 0); var e := Vector3(-sin(a), cos(a), 0) * .035; var L := .20 if k % 2 == 0 else .12; for v in [Vector3(0, 0, -.26 if k == 0 else 0.0), d * L, e, d * L, Vector3.ZERO, -e]: sm.add_vertex(v)
	_muzzle = MeshInstance3D.new(); _muzzle.mesh = sm.commit(); var mm := StandardMaterial3D.new(); mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mm.albedo_color = Color(.9, 2.2, 2.0); mm.cull_mode = BaseMaterial3D.CULL_DISABLED; _muzzle.material_override = mm; _muzzle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _rifle.add_child(_muzzle); _muzzle.position = Vector3(0, .075, -.90); _muzzle.visible = false
	var tr := MeshInstance3D.new(); tr.mesh = _trail; tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; tr.extra_cull_margin = 8; add_child(tr); var tm := StandardMaterial3D.new(); tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; tm.vertex_color_use_as_albedo = true; tm.albedo_color = Color(1.5, 1.5, 1.5); tm.cull_mode = BaseMaterial3D.CULL_DISABLED; tm.no_depth_test = true; tm.disable_fog = true; tm.render_priority = -1; tr.material_override = tm
	_rifle.visible = false; _pose = IDLE.duplicate()

## Broad single-edged blade with a clipped point. The worn-edge colour puts a bright line on the cutting edge.
func _blade() -> ArrayMesh:
	var S := [[.13, .062, -.058], [.24, .064, -.074], [.60, .067, -.086], [1.02, .072, -.108], [1.24, .062, -.118], [1.35, .010, -.094], [1.45, -.055, -.062]] # height, spine, edge
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, k: Array): var n := (c - a).cross(b - a).normalized(); var v := [a, b, c]; for q in 3: st.set_normal(n); st.set_color(Color(k[q], k[q], k[q])); st.set_uv(Vector2(v[q].z, v[q].y)); st.add_vertex(v[q])
	var ring := func(r: Array) -> Array: var t: float = .017 * clampf((1.48 - r[0]) * 5, .12, 1); var w: float = r[1] - r[2]; return [Vector3(t * .6, r[0], r[1]), Vector3(t, r[0], r[1] - w * .12), Vector3(t, r[0], r[2] + w * .34), Vector3(0, r[0], r[2]), Vector3(-t, r[0], r[2] + w * .34), Vector3(-t, r[0], r[1] - w * .12), Vector3(-t * .6, r[0], r[1])]
	var wear := [.3, 1.0, 1.0, 0.0, 1.0, 1.0, .3]
	for i in S.size() - 1:
		var a: Array = ring.call(S[i]); var b: Array = ring.call(S[i + 1])
		for k in 7: var q := (k + 1) % 7; tri.call(a[k], b[k], b[q], [wear[k], wear[k], wear[q]]); tri.call(a[k], b[q], a[q], [wear[k], wear[q], wear[q]])
	var e: Array = ring.call(S[-1]); for k in range(1, 6): tri.call(e[0], e[k], e[k + 1], [0, 0, 0])
	return st.commit()

func busy() -> bool: return not _swing.is_empty() and (_wait or _st < _swing.end)
func select(i: int):
	if i == current or busy(): return
	current = i; _swap = 1.0; reload_t = 0; _hold = 0; _held = false; _swing = {}; world.sfx.play("reload", .25, 1.3)

func _physics_process(dt):
	_clock += dt; _shot_t -= dt; _queued -= dt
	if player.dead or world.builder.on: _held = false; _hold = 0; _queued = 0; if _wait: _wait = false; _swing = {}
	if player.dead or world.builder.on: return
	if Input.is_action_just_pressed("weapon1"): select(0)
	if Input.is_action_just_pressed("weapon2"): select(1)
	if Input.is_action_just_pressed("swap"): select(1 - current)
	if current == 0: _melee(dt)
	else: _gun(dt)

func _melee(dt):
	aim = 0
	if Input.is_action_just_pressed("attack"): _held = true; _hold = 0; _queued = .30
	if _held:
		if Input.is_action_pressed("attack"): _hold += dt
		else: _held = false
	if _queued > 0 and not busy(): # the wind-up starts as soon as the button goes down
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
	if _st > .10 and _st < _swing.hit + .12: _bat_rocks()
	if was < _swing.hit and _st >= _swing.hit: _strike()
	if _st >= _swing.k[-1][0]: _swing = {}

func _step_in(): # small step towards whoever you are aiming at
	var g := _best(4.6, .86)
	if g and player.is_on_floor(): var d: Vector3 = g.global_position - player.global_position; d.y = 0; if d.length() > 1.9: player.velocity += d.normalized() * minf(6.0, d.length() * 1.9); player.lunge_t = .12

## Where the sword is, t seconds into the current swing.
func _arc(t: float) -> Transform3D:
	var k: Array = _swing.k; var n := k.size(); var rest := Transform3D(Basis.from_euler(IDLE[1] * (PI / 180)), IDLE[0])
	if t >= k[n - 2][0]: var u := clampf((t - k[n - 2][0]) / (k[n - 1][0] - k[n - 2][0]), 0, 1); return _row(k[n - 2]).interpolate_with(rest, 1 - pow(1 - u, 2.6))
	if t < k[0][0]: var u := t / float(k[0][0]); return _from.interpolate_with(_row(k[0]), u * u)
	for i in n - 2:
		if t < k[i + 1][0]:
			var u: float = (t - k[i][0]) / (k[i + 1][0] - k[i][0]); var q := [0.0]
			for c in range(1, 5): q.append(lerpf(k[i][c], k[i + 1][c], u))
			return _row(q)
	return rest
func _row(q: Array) -> Transform3D:
	var a := deg_to_rad(q[1]); var h := deg_to_rad(q[2]); var y: Vector3; var m: Vector3; var p: Vector3
	if _swing.has("over"): p = Vector3(.20, q[3] + sin(a) * .56, -.10 - cos(a) * .56); y = Vector3(0, sin(h), -cos(h)); m = Vector3(0, -cos(h), -sin(h))
	else: p = Vector3(.10 + sin(a) * .60, q[3], -.08 - cos(a) * .60); y = Vector3(sin(h) * cos(q[4]), sin(q[4]), -cos(h) * cos(q[4])); m = Vector3(-cos(h), 0, -sin(h))
	var x := y.cross(-m).normalized(); return Transform3D(Basis(x, y, x.cross(y)), p)

func _begin(n: String):
	_from = Transform3D(_sword.basis.orthonormalized(), _sword.position); _swing = SWINGS[n].duplicate(); _swing.name = n; _st = 0; _tl = 0; _burst_done = false; _wait = false
	var f := -player.global_basis.z
	if n == "heavy" and _clock - _lunge_at > .8: # the lunge also works as a movement trick, in the air too
		_lunge_at = _clock; var v := maxf(LUNGE, Vector3(player.velocity.x, 0, player.velocity.z).dot(f)); player.velocity = Vector3(f.x * v, maxf(player.velocity.y, 2.5), f.z * v); player.lunge_t = .20

func _best(reach: float, c: float) -> Node3D:
	var b: Node3D = null; var bs := c; var o: Vector3 = player.cam.global_position; var f: Vector3 = -player.cam.global_basis.z
	for g in get_tree().get_nodes_in_group("enemy"):
		if g.dead: continue
		var d: Vector3 = g.centre() - o; if d.length() < reach and d.normalized().dot(f) > bs: bs = d.normalized().dot(f); b = g
	return b

func _shockwave(done: Array):
	var c: Vector3 = player.global_position - player.global_basis.z * 1.6; world.fx.burst(c + Vector3.UP * .4, 3.2); world.fx.ring(c, 18)
	for g in get_tree().get_nodes_in_group("enemy"):
		if g.dead or g in done or g.global_position.distance_to(c) > 5.5: continue
		var d: Vector3 = g.global_position - c; d.y = 0; g.hit(35, d.normalized() * 10 + Vector3.UP * 3.5, true); world.fx.burst(g.centre(), .9)
func _jump_spark(dmg: float, done: Array):
	var from: Node3D = done[0]; var best: Node3D = null; var bd := 6.0
	for g in get_tree().get_nodes_in_group("enemy"):
		if g.dead or g in done: continue
		var d: float = g.global_position.distance_to(from.global_position); if d < bd: bd = d; best = g
	if best == null: return
	world.fx.tracer(from.centre(), best.centre()); world.fx.burst(best.centre(), .9); best.hit(dmg, Vector3.UP * 2 + (best.global_position - from.global_position).normalized() * 3, false); done.append(best)
func _bat_rocks(): # send thrown rocks back where they came from; any part of the swing will do
	var o: Vector3 = player.cam.global_position; var f: Vector3 = -player.cam.global_basis.z
	for r in get_tree().get_nodes_in_group("rock"):
		if r.friendly: continue
		var d: Vector3 = r.global_position - o; if d.length() < REACH + .4 and d.normalized().dot(f) > .2: r.bat(f); world.fx.burst(r.global_position, .9); world.hud.mark(true); _view += Vector3(-.014, 0, 0); player.say("Sent it back!")

func charge() -> float: return CHARGE * (.55 if world.factory.sword >= 4 else 1.0)
func _strike():
	var o: Vector3 = player.cam.global_position; var f: Vector3 = -player.cam.global_basis.z; var flat := Vector3(f.x, 0, f.z).normalized(); var n: String = _swing.name; var got := 0; var hit_now := []
	var dmg: float = {"heavy": HEAVY, "sprint": SPRINT_HIT}.get(n, LIGHT); var push: float = {"heavy": 13.0, "sprint": 15.0}.get(n, 7.0)
	for g in get_tree().get_nodes_in_group("enemy"):
		if g.dead: continue
		var d: Vector3 = g.centre() - o; var fl := Vector3(d.x, 0, d.z)
		if fl.length() > REACH or absf(d.y) > 2.3 or (fl.length() > .8 and fl.normalized().dot(flat) < (ARC if n != "heavy" else .72)): continue
		if not _see(o, g.centre()): continue
		g.hit(dmg, (fl.normalized() * .8 + flat * .4).normalized() * push + Vector3.UP * (3.5 if push > 10 else 1.5), push > 10); got += 1; hit_now.append(g); var at: Vector3 = g.centre() - fl.normalized() * .30 * g.size + Vector3.UP * .1; world.fx.burst(at, 1.0 if push < 10 else 1.6); world.sfx.at("zap", at, .9, 1.0 if push < 10 else .8); _flash.light_energy = 5.0
	# sword upgrades from the forge
	if world.factory.sword >= 3 and got > 0: _jump_spark(dmg * .5, hit_now)
	if world.factory.sword >= 2 and n == "heavy": _shockwave(hit_now)
	if got > 0:
		_stop = _swing.stop; _shake = maxf(_shake, .010 if push < 10 else .026); _view += Vector3(-.012, 0, 0) * (1.0 if push < 10 else 2.0); world.hud.mark(push > 10)
	else:
		var h := _ray(o, o + f * REACH)
		if not h.is_empty(): world.impact(h); if h.collider.has_meta("tree"): world.factory.give("wood", 3)
		if not h.is_empty(): _stop = .05; _shake = maxf(_shake, .010)
	if n == "heavy" and got == 0 or n == "heavy" and player.is_on_floor(): # slam the ground
		var a := o + flat * 2.0; var gr := _ray(a, a + Vector3.DOWN * 3.2)
		if not gr.is_empty(): world.fx.ring(gr.position, 11); world.sfx.at("thud", gr.position, .8, .6); _shake = maxf(_shake, .022)
	if n == "sprint": player.end_sprint()

func _ray(a: Vector3, b: Vector3) -> Dictionary: return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
func _see(a: Vector3, b: Vector3) -> bool: return _ray(a, b).is_empty()

func _gun(dt):
	aim = move_toward(aim, 1.0 if Input.is_action_pressed("aim") and reload_t <= 0 else 0.0, dt * 7)
	if reload_t > 0:
		var was := 1 - reload_t / RELOAD; reload_t -= dt; var now := 1 - reload_t / RELOAD
		for e in [[.02, "cloth", .35], [.20, "magout", .6], [.665, "magin", .8], [.70, "charge", .4], [.79, "rack", .55], [.885, "magin", .5]]: if was < e[0] and now >= e[0]: world.sfx.play(e[1], e[2])
		if reload_t <= 0: ammo = MAG
		return
	if (Input.is_action_just_pressed("reload") and ammo < MAG) or (ammo <= 0 and Input.is_action_just_pressed("attack")): reload_t = RELOAD; return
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
	elif not h.is_empty(): world.impact(h, 3, 3.0)
	_muzzle.visible = true; _muzzle.rotation.z = randf() * TAU; _muzzle.scale = Vector3.ONE * randf_range(.8, 1.25); _kick = 1.0; _flash.light_energy = 3.0; player.look(randf_range(-.002, .002), .006 * (1 - .4 * aim))
	if ammo <= 0: reload_t = RELOAD

func _process(dt):
	_kick = lerpf(_kick, 0, 1 - exp(-16 * dt)); _flash.light_energy = lerpf(_flash.light_energy, 0, 1 - exp(-30 * dt)); _swap = move_toward(_swap, 0, dt * 5); _shake = lerpf(_shake, 0, 1 - exp(-11 * dt)); _view = _view.lerp(Vector3.ZERO, 1 - exp(-13 * dt)); player.cam.rotation = _view
	player.cam.h_offset = randfn(0, 1) * _shake; player.cam.v_offset = randfn(0, 1) * _shake; player.zoom = lerpf(1.0, .72, aim * aim * (3 - 2 * aim))
	_muzzle.visible = _muzzle.visible and _shot_t > 1.0 / RATE - .045; _run = lerpf(_run, 1.0 if player.sprinting and player.state == Player.S.NORMAL and player.hspeed() > 7 and _swing.is_empty() and not _held and aim < .1 and reload_t <= 0 and _shot_t < -.25 else 0.0, 1 - exp(-9 * dt))
	on_target = _best(REACH if current == 0 else 60.0, .90 if current == 0 else .9985) != null
	var up_: bool = not world.builder.on; _sword.visible = current == 0 and up_; _rifle.visible = current == 1 and up_
	# sway, bob and landing dip make the weapon feel held
	var rot := Vector2(player.rotation.y, player.head.rotation.x); var dr := Vector2(wrapf(rot.x - _last_rot.x, -PI, PI), rot.y - _last_rot.y); _last_rot = rot; _sway = _sway.lerp((dr / maxf(dt, .001) * .010).limit_length(.07), 1 - exp(-12 * dt))
	var sp := clampf(player.hspeed() / 9.5, 0, 1) if player.is_on_floor() and player.state == Player.S.NORMAL else 0.0
	var off := Vector3(cos(player._bob) * .016 * sp + _sway.x * .5, absf(sin(player._bob)) * -.018 * sp - _sway.y * .4 - player._dip * .25 + clampf(-player.velocity.y * .0022, -.02, .035) * (0.0 if player.is_on_floor() else 1.0) - sin(PI * _swap) * .30, 0); var tw := Vector3(-_sway.y * 60, _sway.x * 60, _sway.x * 45)
	off += Vector3(0, -.11 if current == 0 else -.04, .02) * _run; tw += (Vector3(-20, 0, -12) if current == 0 else Vector3(-14, 26, 10)) * _run # carried lower while sprinting
	if current == 0:
		if _swing.is_empty(): _pose[0] = IDLE[0]; _pose[1] = IDLE[1]; _sword.position = IDLE[0] + off; _sword.rotation_degrees = IDLE[1] + tw
		elif _wait: # held back over the shoulder, trembling once it is ready
			var c := clampf((_hold - WIND) / (CHARGE - WIND), 0, 1); var b := Transform3D(Basis.from_euler(CHARGED[1] * (PI / 180)), CHARGED[0]); b.origin += Vector3(randfn(0, 1), randfn(0, 1), 0) * (.004 if c >= 1 else 0.0); _sword.transform = _arc(_st).interpolate_with(b, c * c * (3 - 2 * c))
		else: var x := _arc(_st); var e := clampf((_st - _swing.k[-2][0]) / (_swing.k[-1][0] - _swing.k[-2][0]), 0, 1); x.origin += off * e; x.basis = x.basis * Basis.from_euler(tw * e * PI / 180); _sword.transform = x
	else:
		var a := aim * aim * (3 - 2 * aim); _rl = 1 - reload_t / RELOAD if reload_t > 0 else 0.0
		var up := smoothstep(0, .13, _rl) * (1 - smoothstep(.90, 1.0, _rl)) if _rl > 0 else 0.0
		# small knocks as each part moves: magazine out, magazine in, bolt back, bolt forward
		var jolt := Vector3(0, -.020 * _bump(.23, .05) + .034 * _bump(.675, .045), .030 * _bump(.84, .06) - .026 * _bump(.90, .035)); var turn := Vector3(-3.0 * _bump(.23, .06) + 6.0 * _bump(.68, .06) - 4.0 * _bump(.90, .05), 0, 4.0 * _bump(.84, .06))
		_rifle.position = R_IDLE[0].lerp(R_AIM[0], a) + off * (1 - .75 * a) + Vector3(0, 0, .055 * _kick) + Vector3(-.085, .055, -.03) * up + jolt; _rifle.rotation_degrees = R_IDLE[1].lerp(R_AIM[1], a) + tw * (1 - .7 * a) + Vector3(3.5 * _kick * (1 - .6 * a), 0, 0) + Vector3(17, 16, -30) * up + turn
		_reload_parts()
	_draw_trail(dt)
	for h in _hands:
		h.fist.visible = h.on.visible; h.arm.visible = h.on.visible
		var g: Transform3D = h.on.transform * h.grip; var y := g.basis.y.normalized(); var to: Vector3 = h.elbow - g.origin; var z := to - y * to.dot(y); if z.length() < .05: z = g.basis.z
		z = z.normalized(); var b := Basis(y.cross(z), y, z); h.fist.transform = Transform3D(b, g.origin); var wr := g.origin + b * WRIST; var d: Vector3 = (h.elbow - wr).normalized().lerp(z, .25).normalized(); var x := y.cross(d).normalized() if absf(y.dot(d)) < .98 else b.x
		h.arm.transform = Transform3D(Basis(x, d.cross(x), d) * Basis(Vector3.RIGHT, -.11), wr).scaled_local(Vector3(1, 1, maxf(1.35, wr.distance_to(h.elbow) / .26)))

func _bump(at: float, w: float) -> float: return maxf(0, 1 - absf(_rl - at) / w) if _rl > 0 else 0.0

## Where the magazine, the bolt and the left hand are at this point of the reload.
func _reload_parts():
	var u := _rl; var hold := Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, -.004, -.36))
	var drop := smoothstep(.20, .34, u) if u < .45 else 1 - smoothstep(.47, .67, u); drop = pow(drop, 1.5) if u < .45 else drop
	var m := Transform3D(Basis(Vector3.RIGHT, .55 * drop) * Basis(Vector3.BACK, .35 * drop), Vector3(-.10, -.62, .10) * drop); _mag.transform = m if u > 0 else Transform3D()
	var back := smoothstep(.79, .86, u) * (1 - smoothstep(.885, .905, u)); _bolt.position.z = .085 * back + (.05 * maxf(0, _kick - .4) if u <= 0 else 0.0)
	var on_mag := _mag.transform * Transform3D(Basis(Vector3.RIGHT, .12), Vector3(-.004, -.125, -.100)); var on_bolt := Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(-.088, .085, .02 + .085 * smoothstep(.79, .86, u)))
	var g := hold
	if u > 0:
		if u < .17: g = hold.interpolate_with(on_mag, smoothstep(.03, .16, u))
		elif u < .70: g = on_mag
		elif u < .88: g = on_mag.interpolate_with(on_bolt, smoothstep(.70, .78, u))
		else: g = on_bolt.interpolate_with(hold, smoothstep(.89, .99, u))
	_left.grip = g; _left.elbow = Vector3(-.42, -.62, -.10).lerp(Vector3(-.40, -.60, .02), clampf(u * 6, 0, 1) * (1 - smoothstep(.9, 1, u)))
	var full := 1.0 if ammo > 0 and u < .22 else (smoothstep(.70, .82, u) if u > 0 else .0); _glass.set_shader_parameter("power", .10 + 1.2 * full + .9 * _bump(.80, .10))

func _draw_trail(dt):
	for q in _tp: q[2] += dt
	_tp = _tp.filter(func(q): return q[2] < TRAIL)
	if current == 0 and not _swing.is_empty() and not _wait: # sampled finely, so the smear is smooth at any frame rate
		var a: float = maxf(_tl, _swing.hit - .05); var b: float = minf(_st, _swing.hit + .075)
		while a <= b: var x := _arc(a); _tp.append([x * Vector3(0, .05, 0), x * Vector3(0, 1.48, 0), maxf(0, _st - a) if _stop <= 0 else 0.0]); a += .003
		_tl = maxf(_tl, a)
	_trail.clear_surfaces(); if _tp.size() < 2: return
	var hot := Color(.62, .96, .95) if _swing.is_empty() or _swing.name.begins_with("light") else Color(1, .95, .74); var edge := Color(.10, .92, .88) if hot.r < .9 else Color(1, .62, .22)
	# three bands across: soft teal, white-hot middle, sharp bright rim
	for band in [[0.0, .30, .10, .80], [.30, .96, .70, .95], [.96, 1.0, 1.0, .0]]:
		_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for q in _tp:
			var life: float = 1 - q[2] / TRAIL; var c := edge.lerp(hot, clampf(life * 2.2 - .45, 0, 1)); var al := pow(clampf(life * 1.9, 0, 1), 1.2)
			_trail.surface_set_color(Color(c, al * band[2])); _trail.surface_add_vertex(q[0].lerp(q[1], band[0])); _trail.surface_set_color(Color(c, al * band[3])); _trail.surface_add_vertex(q[0].lerp(q[1], band[1]))
		_trail.surface_end()
