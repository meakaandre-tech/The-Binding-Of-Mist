class_name Skeleton extends CharacterBody3D
## The undead that hold the camps. What each one carries decides how it fights: see arsenal.gd.
## They always wind up before they hit, so there is always time to dodge, back off or interrupt them.

enum G { IDLE, CHASE, WINDUP, STRIKE, RECOVER, STAGGER, DEAD, NOTICE }
const SEE := 20.0
const LEASH := 55.0
const LEGS := ["Idle_Loop", "Walk_Loop", "Jog_Fwd_Loop", "Sprint_Loop"]

var world
var camp
var kind := Arsenal.SWORD
var pick := 0                   # which of its kind's weapons it carries
var asleep := false             # a heap on the ground until someone comes close
var size := 1.0
var hp := 80.0
var hp_max := 80.0
var dead := false
var state := G.IDLE
var attack := 0                 # which of its kind's attacks it is doing
var K: Dictionary
var A: Dictionary
var home := Vector3.ZERO
var hurt_at := -99.0
var gid := -1                   # which one this is, the same on every computer
var remote := false             # run by the server; this computer only shows it
var _t := 0.0
var _clock := 0.0
var _cool := 0.0
var _dur := 0.0
var _hit_i := 0                 # hits of this strike already over
var _landed := false            # this hit has already caught someone
var _fired := false
var _token := false
var _freeze := 0.0
var _flash := 0.0
var _slot := 0.0
var _goal := Vector3.ZERO
var _aim := Vector3.ZERO        # where a shot will go, settled before the end of the wind-up so it can be dodged
var _yaw := 0.0
var _stuck := 0.0
var _step := 0.0
var _foe                        # who it is after
var _foe_t := 0.0
# how it looks
var _rig: Node3D
var _sk: Skeleton3D
var _mesh: MeshInstance3D
var _tree: AnimationTree
var _bt: AnimationNodeBlendTree
var _held: Array[Node3D] = []
var _legs := ""
var _hold := ""
var _clip := ""
var _when := 0.0
var _ease: Ease
var _rage := 0.0
var _slow := 0.0               # chilled: how much slower it runs, and for how long
var _slow_t := 0.0
var _string: Array[MeshInstance3D] = []
var _nock: MeshInstance3D
var _gem: MeshInstance3D
var _beam: MeshInstance3D
var _trail: MeshInstance3D
var _tp := []
var _bits := []

func _ready():
	K = Arsenal.KINDS[kind]; A = K.attacks[0]; hp_max = K.hp; hp = hp_max
	add_to_group("enemy"); collision_layer = 2; collision_mask = 1; floor_max_angle = deg_to_rad(52); floor_snap_length = .4
	var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = .28 * size; s.height = 1.74 * size; c.shape = s; c.position.y = .88 * size; add_child(c)
	_slot = randf() * TAU; _cool = randf_range(.3, 1.4); home = global_position; _goal = home; _yaw = randf() * TAU; _build(); _rig.rotation.y = _yaw

func centre() -> Vector3: return global_position + Vector3.UP * (.35 if asleep and state == G.IDLE else 1.05) * size
func zones() -> Array: # where bullets hit: [middle, radius, is it the head]
	if asleep and state == G.IDLE: return [[centre(), .6, false]]
	return [[global_position + Vector3.UP * 1.66 * size, .23 * size, true], [global_position + Vector3.UP * 1.28 * size, .33 * size, false], [global_position + Vector3.UP * .92 * size, .30 * size, false], [global_position + Vector3.UP * .45 * size, .27 * size, false]]
func does() -> String: return A.get("does", "")
func _go(s: G, d := 0.0):
	if state == G.WINDUP or state == G.STRIKE: if s != G.STRIKE: _drop_token()
	state = s; _t = 0; _dur = d
func _drop_token(): if _token: _token = false; camp.tokens += 1
func alert():
	if state != G.IDLE: return
	_go(G.NOTICE, randf_range(1.3, 1.7) if asleep else randf_range(.55, .95)); _cool = randf_range(.1, .8)

## kind: 0 a real hit, 1 burning, 2 lightning, 3 a blast. Only real hits stop what it is doing. slow: how much slower it gets for 2 seconds
func hit(dmg: float, push: Vector3, big: bool, by := 0, kind := 0, slow := 0.0):
	if dead: return
	if remote: feel(big, kind, slow); hp -= dmg; world.net.send_hit(gid, dmg, push, big, kind, slow); return # shown at once, but the server decides
	hp -= dmg; var tough: bool = K.get("tough", false) and state in [G.WINDUP, G.STRIKE] and not big or kind > 0 # big ones swing right through a light hit
	if not tough: velocity = push
	camp.alert(); feel(big, kind, slow)
	if world.net.mode == Net.SERVER: world.net.tell_hit(self, push, big, by, kind, slow)
	if hp <= 0: die(push)
	elif not tough: world.sfx.at("rattle", centre(), .5); _go(G.STAGGER, .75 if big else .34); asleep = false
func feel(big: bool, kind := 0, slow := 0.0):
	if slow > 0: _slow = clampf(slow, 0, .7); _slow_t = 2.0; world.fx.chips(centre(), Vector3.UP * .3, world.fx.hue("chill"), 2, 2.5)
	if kind > 0: hurt_at = _clock; _flash = maxf(_flash, .5); world.fx.chips(centre() + Vector3(randfn(0, .15), randf_range(-.4, .3), randfn(0, .15)), Vector3.UP * 1.2, world.fx.hue(["", "ember", "storm", "boom"][kind]), 4, 2.6, Vector3(.5, 1.3, .5)); return
	hurt_at = _clock; _flash = 1; _freeze = .11 if big else .055; world.sfx.at("crunch" if big else "thock", centre(), .9); world.fx.chips(centre(), Vector3.UP * .5, world.mats.bone, 6 if big else 3, 4)
func die(push: Vector3):
	if dead: return
	hp = 0; dead = true; _drop_token(); state = G.DEAD; _t = 0; velocity = Vector3.ZERO; collision_layer = 0; world.sfx.at("bones", centre(), .95); camp.lost(self); _fall_apart(push)

# ---- thinking. Only the server does this
func _physics_process(dt):
	_clock += dt; _slow_t -= dt; _flash = maxf(0, _flash - dt * 7); _t += dt
	if state == G.DEAD:
		_tumble(dt); if _t > 2.7: world.fx.puff(_bits[0].p if not _bits.is_empty() else centre(), 7, 1.0, 2.5); queue_free()
		return
	if _freeze > 0: _freeze -= dt; _t -= dt; _rig.position = Vector3(randfn(0, .02), 0, randfn(0, .02)); return
	_rig.position = Vector3.ZERO; _cool -= dt
	if remote: _animate(dt); return
	_foe_t -= dt; if _foe_t <= 0 and state in [G.IDLE, G.CHASE] or not is_instance_valid(_foe): _foe_t = .4; _foe = world.nearest_player(global_position)
	var p = _foe; if state == G.IDLE and is_on_floor() and p.global_position.distance_squared_to(global_position) > 4900: _tree.active = false; return # far camps cost nothing
	var to: Vector3 = p.global_position - global_position; var up := to.y; to.y = 0; var dist := to.length(); var dir := to / maxf(dist, .01); var want := Vector3.ZERO; var face := Vector3.ZERO; var turn := 10.0; var ground := is_on_floor(); var f := -Basis(Vector3.UP, _yaw).z; var run: float = K.run
	match state:
		G.IDLE:
			if not p.dead and dist < SEE and absf(up) < 9: camp.alert()
			if _clock - hurt_at > 6: hp = minf(hp_max, hp + 20 * dt) # back home, patching up
			var g := _goal - global_position; g.y = 0
			if asleep: pass
			elif g.length() > .6: want = g.normalized() * 1.5; face = want
			elif _t > 3.5: _t = randf(); _goal = home + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		G.NOTICE:
			if not asleep or _t > .9: face = dir
			if _t - dt <= 0: world.sfx.at("rattle", centre(), .6, .8)
			if _t >= _dur: asleep = false; _go(G.CHASE)
		G.CHASE:
			face = dir; var keep: Array = K.get("keep", [])
			if p.dead or global_position.distance_to(home) > LEASH or dist > SEE * 2.2: _go(G.IDLE); _goal = home
			elif keep.is_empty():
				var close: float = 1.65 if K.attacks[0].near < .5 else 2.4 # spears stay further out
				var ring: Vector3 = p.global_position + Vector3(cos(_slot), 0, sin(_slot)) * (3.4 if _cool > 0 else close) - global_position; ring.y = 0; want = ring.normalized() * run * clampf(ring.length() * .9, 0, 1)
			else:
				var way := dir.cross(Vector3.UP) * (1 if _slot > PI else -1); want = way * 2.0
				if dist > keep[1] or not _sees(p): want = dir * run * .85
				elif dist < keep[0]: want = (-dir + way * .5).normalized() * run * (.80 if dist > 3 else .5)
			if state == G.CHASE and _cool <= 0 and ground: _choose(dist, up, dt, p)
		G.WINDUP:
			if _t < _dur * .72: face = dir; _aim = p.global_position + Vector3.UP * 1.1
			if _t >= _dur: _go(G.STRIKE, A.strike); _begin(p, dist, f)
		G.STRIKE:
			var d := does(); var go: float = A.get("go", 0.0); var u := _t / _dur
			if d == "charge":
				face = dir if dist > 2.5 else f; turn = 1.6; velocity.x = f.x * go; velocity.z = f.z * go
				if is_on_wall() and _t > .15: _go(G.STAGGER, .9); world.sfx.at("thud", centre(), .9)
			elif d == "whirl": var w := dir * (go if dist > 1.2 else .5); velocity.x = move_toward(velocity.x, w.x, 14 * dt); velocity.z = move_toward(velocity.z, w.z, 14 * dt)
			elif d != "leap":
				var slow := 1.0 if u < A.get("glide", .35) else 0.0; if dist < 1.4: slow = 0
				velocity.x = lerpf(velocity.x, f.x * go * slow, 1 - exp(-22 * dt)); velocity.z = lerpf(velocity.z, f.z * go * slow, 1 - exp(-22 * dt))
				if A.hits.size() > 1: face = dir; turn = 3.0
			_swing_at(dt)
			if state == G.STRIKE and (_t >= _dur or d == "leap" and _t > .25 and ground and _t > _dur - .16 or d == "charge" and _landed): _go(G.RECOVER, A.rest)
		G.RECOVER: if _t >= _dur: _cool = randf_range(.5, 1.4) if K.get("keep", []).is_empty() else randf_range(.3, 1.1); _slot = randf() * TAU; _go(G.CHASE)
		G.STAGGER: if _t >= _dur: _cool = randf_range(.05, .5); _go(G.CHASE)
	# steering: keep apart, step round walls, hop when stuck
	if state in [G.IDLE, G.CHASE]:
		for g in camp.members:
			if g != self and is_instance_valid(g) and not g.dead: var a: Vector3 = global_position - g.global_position; a.y = 0; if a.length() < 1.25 and a.length() > .01: want += a.normalized() * (1.25 - a.length()) * 7
		if asleep: want = Vector3.ZERO
		if _slow_t > 0: want *= 1 - _slow
		if want.length() > 2:
			var o := global_position + Vector3.UP * .5; var w := want.normalized(); var h := _ray(o, o + w * 1.6)
			if not h.is_empty() and h.normal.y < .6: want = (w - h.normal * w.dot(h.normal)).normalized() * want.length() * .9 + h.normal * 1.5
			_stuck = _stuck + dt if Vector2(velocity.x, velocity.z).length() < 1.2 else 0.0; if _stuck > .5 and ground: velocity.y = 8.5; _stuck = 0
		velocity.x = move_toward(velocity.x, want.x, 38 * dt); velocity.z = move_toward(velocity.z, want.z, 38 * dt)
	elif ground and state != G.STRIKE: velocity.x = move_toward(velocity.x, 0, 24 * dt); velocity.z = move_toward(velocity.z, 0, 24 * dt)
	if dist < 1.35 and absf(up) < 1.5 and ground and not asleep and state != G.NOTICE and does() != "charge": velocity -= dir * (1.35 - dist) * 60 * dt # never right in your face
	velocity.y -= 22 * dt; move_and_slide()
	if global_position.y < -30: global_position = home + Vector3.UP
	if face.length() > .1: _yaw = lerp_angle(_yaw, atan2(-face.x, -face.z), 1 - exp(-turn * dt))
	_animate(dt)

func _ray(a: Vector3, b: Vector3) -> Dictionary: return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
func _sees(p) -> bool: return _ray(global_position + Vector3.UP * 1.5 * size, p.global_position + Vector3.UP * 1.2).is_empty()
func _choose(dist: float, up: float, dt: float, p):
	var can := []; for i in K.attacks.size(): # everything that reaches you from here, the eager ones more often
		var a: Dictionary = K.attacks[i]; if dist >= a.near and dist <= a.far and (a.far > 7 or absf(up) < 2.0) and randf() < a.rate * dt * (4 if a.rate > 50 else 1): can.append(i)
	if can.is_empty(): return
	var i: int = can.pick_random(); if K.attacks[i].far > 6 and not _sees(p) or not camp.take(self): return
	_token = true; attack = i; A = K.attacks[i]; _go(G.WINDUP, A.wind); _warn()
func _warn(): # what you hear before it strikes
	var d := does(); world.sfx.at("rattle", centre(), .65, .7 if K.get("tough", false) else 1.0)
	if d == "shot" and A.shot < 2 or d == "volley": world.sfx.at("creak", centre(), .7)
	elif d == "erupt" or d == "shot" and A.shot == 3: world.sfx.at("charge", centre(), .6, .7)

## The moment the wind-up ends.
func _begin(p, dist: float, f: Vector3):
	_hit_i = 0; _landed = false; _fired = false
	if does() == "leap": var T := .46; velocity = f * clampf(dist / T, 5, 15) + Vector3.UP * (22 * T * .5)
	_whoosh()
	if does() == "shot": _fired = true; _shoot(p)
	if does() == "volley": _fired = true; var q: Vector3 = p.global_position; for i in 3: _zone(Zone.ARROWS, Vector3(q.x, 0, q.z) + (Vector3.ZERO if i == 0 else Vector3(p.velocity.x, 0, p.velocity.z) * .7 + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))), 2.1, 1.15 + i * .35)
func _whoosh():
	match does():
		"leap": world.sfx.at("swing", centre(), .5, 1.4)
		"shot", "volley": world.sfx.at(Arsenal.SHOTS[A.get("shot", 0)].sound, centre(), .8)
		"erupt": pass
		_: world.sfx.at("heavy" if K.get("tough", false) else "swing", centre(), .7)
func _zone(what: int, at: Vector3, r: float, wait: float, dmg := 14.0): at.y = _floor(at); Zone.make(world, what, at, r, wait, dmg); world.net.tell_zone(what, at, r, wait, dmg)
func _floor(at: Vector3) -> float: var h := _ray(Vector3(at.x, global_position.y + 6, at.z), Vector3(at.x, global_position.y - 8, at.z)); return h.position.y if not h.is_empty() else global_position.y

## Every hit of a strike has its own short moment, and catches each player once.
func _swing_at(_dt):
	var d := does(); if d == "shot" or d == "volley" or _hit_i >= A.hits.size(): return
	var at: float = A.hits[_hit_i]; if _t < at: return
	if d == "slam" or d == "erupt":
		if not _fired:
			_fired = true; _hit_i += 1; var c := global_position - Basis(Vector3.UP, _yaw).z * (1.5 if K.get("tough", false) else 0.0)
			if d == "slam": _zone(Zone.WAVE, c, 5.2 if K.get("tough", false) else 3.6, 0.0, A.dmg * .6)
			else: var q: Vector3 = _foe.global_position; var v := Vector3(_foe.velocity.x, 0, _foe.velocity.z); for i in 3: _zone(Zone.SPIKES, q + v * .35 * i + Vector3(randfn(0, .5), 0, randfn(0, .5)) * i, 1.7, .85 + .32 * i, 16.0)
		if d == "slam" and A.has("reach"): _reach(A)
		return
	_reach(A); var span := .10 if d != "leap" and d != "charge" else 9.0
	if _t > at + span: _hit_i += 1; _landed = false; if _hit_i < A.hits.size(): world.sfx.at("heavy" if K.get("tough", false) else "swing", centre(), .6)
func _reach(a: Dictionary):
	if _landed: return
	var f := -Basis(Vector3.UP, _yaw).z
	for p in [world.player] + world.net.avatars.values():
		if p.dead: continue
		var to: Vector3 = p.global_position - global_position; var up := to.y; to.y = 0; var L := to.length()
		if L < a.reach * size and absf(up) < 1.9 and (L < .6 or to.normalized().dot(f) > a.arc): _landed = true; p.hurt(a.dmg, global_position, a.push)
func _shoot(p):
	var k: Dictionary = Arsenal.SHOTS[A.shot]; var from := global_position + (Vector3.UP * 1.45 - Basis(Vector3.UP, _yaw).z * .55) * size; var to := _aim; var T := maxf(.05, from.distance_to(p.global_position) / k.speed)
	if A.shot != 1: to = p.global_position + Vector3.UP * 1.1 + Vector3(p.velocity.x, 0, p.velocity.z) * minf(T, .7) * .55 # a bolt goes where the red line pointed; the rest lead you a little
	var d := to - from; var v: Vector3 = d / T; v.y += .5 * k.fall * T; if v.length() > k.speed * 1.35: v = v.normalized() * k.speed * 1.35
	var s := Shot.new(); s.world = world; s.what = A.shot; s.from = self; s.vel = v; world.add_child(s); s.global_position = from; world.net.tell_shot(s)

## What the server says this one is doing.
func show_state(pos: Vector3, vel: Vector3, yaw: float, s: int, t: float, dur: float, a: int):
	if dead: return
	global_position = pos; velocity = vel; _yaw = yaw; _dur = dur; attack = mini(a, K.attacks.size() - 1); A = K.attacks[attack]
	if s == state: return
	state = s as G; _t = t
	if s != G.IDLE: camp.awake = true
	if s not in [G.IDLE, G.NOTICE]: asleep = false
	match s:
		G.NOTICE: world.sfx.at("rattle", centre(), .6, .8)
		G.WINDUP: _warn()
		G.STRIKE: _whoosh()
		G.STAGGER: world.sfx.at("rattle", centre(), .5)

# ---- how it looks
func _build():
	_rig = Node3D.new(); add_child(_rig); _rig.scale = Vector3.ONE * size; var m: Node3D = load("res://models/skeleton.glb").instantiate(); _rig.add_child(m); m.rotation.y = PI
	_sk = m.find_children("*", "Skeleton3D", true, false)[0]; _sk.name = "Skeleton3D"; _mesh = m.find_children("*", "MeshInstance3D", true, false)[0]; _mesh.extra_cull_margin = 2.0; _mesh.visibility_range_end = 130
	for i in _mesh.mesh.get_surface_count(): _mesh.set_surface_override_material(i, world.mats.bone_eye if _mesh.mesh.surface_get_material(i).resource_name == "Glow" else world.mats["bone_dark" if K.get("tough", false) else ("bone_cool" if K.has("keep") else "bone_skin")])
	var n: String = K.arms[pick % K.arms.size()]; var hands := ["l"] if K.get("left", false) else (["r", "l"] if K.get("both", false) else ["r"])
	for h in hands: # the same fist the animations were made with, see fist() in art/skeleton.py
		var b := BoneAttachment3D.new(); b.bone_name = "hand_" + h; _sk.add_child(b); var i := MeshInstance3D.new(); i.mesh = Arsenal.mesh(n); i.material_override = world.mats.weapon; i.visibility_range_end = 100; b.add_child(i); _held.append(i)
		var s := 1.0 if h == "l" else -1.0; var j := _sk.find_bone("hand_" + h); var r := _sk.get_bone_global_rest(j); i.transform = r.affine_inverse() * Transform3D(Basis(Vector3(s, 0, 0), Vector3(0, 0, 1), Vector3(0, -s, 0)), r.origin + Vector3(s * .075, -.012, 0))
	_build_tree(); if DisplayServer.get_name() == "headless": return
	if n == "Bow":
		for i in 2: var q := MeshInstance3D.new(); q.mesh = world.shared("string", func(): return Kit.cyl(.004, 1.0, .001, 5)); q.material_override = world.mats.rope; _held[0].add_child(q); _string.append(q)
		_nock = MeshInstance3D.new(); _nock.mesh = Arsenal.mesh("Broadhead_Arrow"); _nock.material_override = world.mats.weapon; _held[0].add_child(_nock)
	if n == "Wizard_Staff": _gem = MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = .5; sp.height = 1; sp.radial_segments = 14; sp.rings = 7; _gem.mesh = sp; _gem.material_override = world.mats.hex; _gem.position = Vector3(.02, 1.42, 0); _held[0].add_child(_gem)
	if n == "Crossbow": _beam = MeshInstance3D.new(); _beam.mesh = world.shared("beam", func(): return Kit.cyl(.007, 1.0, .001, 5)); _beam.material_override = world.mats.beam; _beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _beam.top_level = true; _beam.visible = false; add_child(_beam)
	if K.attacks[0].has("reach"): _trail = MeshInstance3D.new(); _trail.mesh = ImmediateMesh.new(); _trail.material_override = world.mats.swoosh; _trail.top_level = true; _trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_trail)

## Legs walk and run on their own while the arms carry the weapon. Attacks take over the whole body, and are wound to exactly where the fight says they are.
func _build_tree():
	var par := _sk.get_parent(); var ap := AnimationPlayer.new(); par.add_child(ap); ap.add_animation_library("", Avatar.moves()); ap.root_node = ap.get_path_to(par); _bt = AnimationNodeBlendTree.new(); var bt := _bt
	var clip := func(k: String, n: String): var a := AnimationNodeAnimation.new(); a.animation = n; bt.add_node(k, a)
	var tr := AnimationNodeTransition.new(); tr.xfade_time = 0.0; tr.input_count = LEGS.size(); bt.add_node("legs", tr); for i in LEGS.size(): tr.set_input_name(i, LEGS[i]); tr.set_input_reset(i, false); clip.call("l" + LEGS[i], LEGS[i]); bt.connect_node("legs", i, "l" + LEGS[i])
	bt.add_node("pace", AnimationNodeTimeScale.new()); bt.connect_node("pace", 0, "legs"); _hold = K.hold; clip.call("hold", _hold)
	var over := AnimationNodeBlend2.new(); over.filter_enabled = true
	for b in _sk.get_bone_count():
		var q := b; var top := false
		while q >= 0 and not top:
			top = _sk.get_bone_name(q) == "spine_02"; q = _sk.get_bone_parent(q)
		if top: over.set_filter_path(NodePath("Skeleton3D:" + _sk.get_bone_name(b)), true)
	bt.add_node("over", over); bt.connect_node("over", 0, "pace"); bt.connect_node("over", 1, "hold"); clip.call("act", K.attacks[0].clip); bt.add_node("seek", AnimationNodeTimeSeek.new()); bt.connect_node("seek", 0, "act")
	bt.add_node("full", AnimationNodeBlend2.new()); bt.connect_node("full", 0, "over"); bt.connect_node("full", 1, "seek"); bt.connect_node("output", 0, "full"); _ease = Ease.new(); _sk.add_child(_ease)
	_tree = AnimationTree.new(); _tree.tree_root = bt; par.add_child(_tree); _tree.anim_player = _tree.get_path_to(ap); _tree.root_node = _tree.get_path_to(par); _tree.set("parameters/over/blend_amount", 1.0); _tree.active = DisplayServer.get_name() != "headless"

func _act(n: String, t: float, blend := .16): # show this moment of a move, or go back to walking with an empty name
	if n != _clip or n != "" and t < _when - .06:
		if blend > 0: _ease.cut(blend)
		_clip = n; if n != "": (_bt.get_node("act") as AnimationNodeAnimation).animation = n
	_when = t; _tree.set("parameters/full/blend_amount", 1.0 if n != "" else 0.0); if n != "": _tree.set("parameters/seek/seek_request", t)

## Where the attack's own clock is now.
func moment() -> float:
	var at: Array = A.at; var u := clampf(_t / maxf(_dur, .01), 0, 1)
	match state:
		G.WINDUP: return at[0] * u
		G.STRIKE: return lerpf(at[0], at[1], u)
		_: return lerpf(at[1], at[2], u)

func _animate(dt):
	var sp := Vector2(velocity.x, velocity.z).length(); if state != G.STRIKE and state != G.DEAD: _step += sp * dt; if _step > 1.5 and (remote or is_on_floor()): _step = 0; if sp > 1: world.sfx.at("clack", global_position, .30 if sp > 3 else .16)
	if DisplayServer.get_name() == "headless": return
	var far: bool = world.player.global_position.distance_squared_to(global_position) > 3600; if _tree.active == far: _tree.active = not far
	_rig.rotation.y = _yaw; if far: return
	var d := does(); var hot := 0.0; var draw_ := 0.0
	# legs
	var charging := d == "charge" and state in [G.WINDUP, G.STRIKE, G.RECOVER]; var go := "Idle_Loop"
	if sp > 6.6: go = "Sprint_Loop"
	elif sp > 2.6: go = "Jog_Fwd_Loop"
	elif sp > .3: go = "Walk_Loop"
	if go != _legs: _ease.cut(.26); _legs = go; _tree.set("parameters/legs/transition_request", go)
	var back := -1.0 if sp > .5 and Vector3(velocity.x, 0, velocity.z).normalized().dot(-Basis(Vector3.UP, _yaw).z) < -.35 else 1.0; _tree.set("parameters/pace/scale", back * clampf(sp / Avatar.PACE[go], .5, 1.7) if Avatar.PACE.has(go) else 1.0)
	var h: String = "Spear_Couch" if charging else K.hold; if h != _hold: _ease.cut(.2); _hold = h; (_bt.get_node("hold") as AnimationNodeAnimation).animation = h
	# the whole body
	match state:
		G.IDLE: _act("LayToIdle" if asleep else "", 0.0, 0.0 if asleep else .3)
		G.NOTICE: _act("LayToIdle" if asleep else "Taunt", clampf(_t / _dur, 0, 1) * (1.5 if asleep else .93), .24)
		G.WINDUP: hot = clampf(_t * 5, 0, 1); _act("" if charging else A.clip, moment(), .16)
		G.STRIKE: hot = 1; _act("" if charging else A.clip, moment(), .09)
		G.RECOVER: _act("" if charging else A.get("after", A.clip), moment() if not A.has("after") else clampf(_t / _dur, 0, 1) * 1.5, .18)
		G.STAGGER: _act("Hit_Knockback" if _dur > .5 else "Hit_Chest", clampf(_t / _dur, 0, 1) * (.8 if _dur > .5 else .33), .07)
		_: _act("", 0, .28)
	if d == "whirl" and state in [G.STRIKE, G.RECOVER]: var u := clampf((_t if state == G.STRIKE else _dur + 9) / A.strike, 0, 1); _rig.rotation.y = _yaw + TAU * 3 * (u if state == G.STRIKE else 1.0)
	_rage = lerpf(_rage, hot, 1 - exp(-14 * dt)); _mesh.set_instance_shader_parameter("flash", _flash); _mesh.set_instance_shader_parameter("rage", _rage)
	for i in _held: i.set_instance_shader_parameter("flash", .55 * maxf(0, 1 - absf(_t / _dur - .75) * 5) if state == G.WINDUP else 0.0) # a glint just before it lands
	var ct := moment() if state in [G.WINDUP, G.STRIKE] else 9.0
	if _nock: # pull the string back to the other hand
		var end: float = A.at[0]; var on: bool = A.clip != "Bow_Bash" and ct > .30 and ct < end; draw_ = 1.0 if on else 0.0; var hand := ((_sk.get_bone_global_pose(_sk.find_bone("hand_l")) * _held[0].transform).affine_inverse() * _sk.get_bone_global_pose(_sk.find_bone("middle_01_r"))).origin; var mid := Vector3(-.183, 0, 0).lerp(hand, draw_); if mid.x > -.18 or hand.length() > 1.1: mid = Vector3(-.183, 0, 0)
		for i in 2: var a := Vector3(-.183, .846 * (1 if i == 0 else -1), 0); var L := mid - a; _string[i].transform = Transform3D(Kit.X(Vector3.ZERO, L).basis.scaled_local(Vector3(1, L.length(), 1)), (a + mid) * .5)
		_nock.visible = on or A.clip != "Bow_Bash" and ct > .2 and ct < end; _nock.transform = Transform3D(Kit.X(Vector3.ZERO, Vector3(.03, .03, 0) - mid).basis, mid + (Vector3(.03, .03, 0) - mid).normalized() * .36)
	if _gem: var g := .10 + .20 * _rage + .012 * sin(_clock * 5); _gem.scale = Vector3.ONE * g
	if _beam: # a red line shows where the bolt will go. It stops following you just before the shot
		_beam.visible = state == G.WINDUP and d == "shot" and _t > .25
		if _beam.visible:
			if remote and _t < _dur * .72: _aim = world.nearest_player(global_position).global_position + Vector3.UP * 1.1
			var a := _held[0].global_transform * Vector3(0, .5, 0); var L := (_aim - a).normalized() * 40; var w := _ray(a, a + L); if not w.is_empty(): L = w.position - a
			L = L.limit_length(maxf(.5, a.distance_to(world.player.cam.global_position) - 1.6)) if (_aim - a).normalized().dot((world.player.cam.global_position - a).normalized()) > .96 else L # not right up your nose
			_beam.global_transform = Transform3D(Kit.X(Vector3.ZERO, L).basis.scaled_local(Vector3(1, L.length(), 1)), a + L * .5); _beam.transparency = .35 if _t < _dur * .72 else 0.0; _beam.scale.x = 1.0 if _t < _dur * .72 else 2.2; _beam.scale.z = _beam.scale.x
	if kind == Arsenal.HATCHET: _held[0].visible = not (d == "shot" and (state == G.STRIKE or state == G.RECOVER and _t < _dur * .7)) # draws another one
	if _trail: _ribbon(state == G.STRIKE and A.has("reach") and _t < A.hits[-1] + .16)

func _ribbon(on: bool): # a pale streak behind the blade
	var now := _clock
	if on: var x := _held[0].global_transform; var top: float = _held[0].mesh.get_aabb().end.y; _tp.append([x * Vector3(0, top * .35, 0), x * Vector3(0, top, 0), now])
	while not _tp.is_empty() and now - _tp[0][2] > .13: _tp.pop_front()
	var m: ImmediateMesh = _trail.mesh; m.clear_surfaces(); if _tp.size() < 2: return
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP); for q in _tp: var a := clampf(1 - (now - q[2]) / .13, 0, 1); m.surface_set_color(Color(1, 1, 1, 0)); m.surface_add_vertex(q[0]); m.surface_set_color(Color(1, 1, 1, a * .75)); m.surface_add_vertex(q[1])
	m.surface_end()

## When it dies the magic lets go: every bone falls on its own.
func _fall_apart(push: Vector3):
	if DisplayServer.get_name() == "headless": return
	if not _tree.active: _t = 9; return
	_tree.active = false; _mesh.set_instance_shader_parameter("flash", 0.0); _mesh.set_instance_shader_parameter("rage", -1.0); if _trail: _trail.visible = false
	if _beam: _beam.visible = false
	var W := _sk.global_transform; W.basis = W.basis.orthonormalized()
	for e in [["spine_01", .22], ["Head", .10], ["pelvis", 0.0], ["upperarm_l", .14], ["upperarm_r", .14], ["lowerarm_l", .13], ["lowerarm_r", .13], ["hand_l", .05], ["hand_r", .05], ["thigh_l", .2], ["thigh_r", .2], ["calf_l", .2], ["calf_r", .2], ["foot_l", .04], ["foot_r", .04]]:
		var i := _sk.find_bone(e[0]); var x := _sk.global_transform * _sk.get_bone_global_pose(i); var along: Vector3 = (x.basis.y).normalized() * e[1] * size; _bits.append({"i": i, "n": null, "b": x.basis, "o": -along, "p": x.origin + along})
	_bits.sort_custom(func(a, b): return a.i < b.i) # parents first
	for w in _held: var x := w.global_transform; var c: Vector3 = w.mesh.get_aabb().get_center(); w.reparent(self); _bits.append({"i": -1, "n": w, "b": x.basis, "o": -(x.basis * c), "p": x * c})
	for b in _bits: var out: Vector3 = b.p - centre(); b.v = push * randf_range(.45, .95) + out * randf_range(1.5, 4.0) + Vector3(randfn(0, .8), randf_range(1.5, 4.5), randfn(0, .8)); b.w = Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 8.0; b.r = Basis()
func _tumble(dt):
	if _bits.is_empty(): return
	var inv := _sk.global_transform.affine_inverse(); var sink := maxf(0, _t - 2.1) * .5
	for b in _bits:
		b.v.y -= 20 * dt; b.p += b.v * dt; var y: float = world.hgt(b.p.x, b.p.z) + .06
		if b.p.y < y and b.p.y > y - 2.0:
			if b.v.y < -2.5 and randf() < .35: world.sfx.at("clack", b.p, .3)
			b.p.y = y; b.v = Vector3(b.v.x * .62, absf(b.v.y) * .32, b.v.z * .62); b.w *= .55; if b.v.length() < .5: b.v = Vector3.ZERO; b.w = Vector3.ZERO
		if b.w.length() > .01: b.r = Basis(b.w.normalized(), b.w.length() * dt) * b.r
		var x := Transform3D(b.r * b.b, b.p + b.r * b.o - Vector3.UP * sink)
		if b.n: b.n.global_transform = x
		else: _sk.set_bone_global_pose(b.i, inv * x)
