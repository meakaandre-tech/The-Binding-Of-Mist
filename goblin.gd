class_name Goblin extends CharacterBody3D
## Runs in packs. Always winds up before it hits, so there is always time to dodge or interrupt it.

enum G { IDLE, CHASE, WINDUP, STRIKE, RECOVER, STAGGER, DEAD, NOTICE }
const HP := 80.0
const RUN := 7.6                # faster than your walk, slower than your sprint
const SEE := 20.0
const LEASH := 55.0

var world
var camp
var thrower := false
var size := 1.0
var hp := HP
var dead := false
var state := G.IDLE
var home := Vector3.ZERO
var hurt_at := -99.0
var _t := 0.0
var _clock := 0.0
var _cool := 0.0
var _dur := 0.0
var _pounce := false
var _landed := false
var _token := false
var _freeze := 0.0
var _flash := 0.0
var _slot := 0.0
var _walk := 0.0
var _goal := Vector3.ZERO
var _spin := Vector3.ZERO
var _yaw := 0.0
var _stuck := 0.0
var _rig: Node3D
var _body: Node3D
var _al: Node3D
var _ar: Node3D
var _ll: Node3D
var _lr: Node3D
var _meshes: Array = []
var _eyes: Array = []
var _held: Node3D

func _ready():
	add_to_group("enemy"); collision_layer = 2; collision_mask = 1; floor_max_angle = deg_to_rad(52); floor_snap_length = .4
	var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = .28 * size; s.height = 1.15 * size; c.shape = s; c.position.y = .58 * size; add_child(c)
	_slot = randf() * TAU; _cool = randf_range(.3, 1.4); home = global_position; _goal = home; _yaw = randf() * TAU
	var M: Dictionary = world.mats; _rig = Node3D.new(); add_child(_rig); _rig.scale = Vector3.ONE * size; _body = Node3D.new(); _rig.add_child(_body)
	var part := func(mesh, mat, par: Node3D, p := Vector3.ZERO) -> Node3D: var n := Node3D.new(); par.add_child(n); n.position = p; var i := MeshInstance3D.new(); i.mesh = mesh; i.material_override = mat; i.rotation.y = PI; n.add_child(i); i.visibility_range_end = 130; _meshes.append(i); return n
	var skin = M.goblin2 if thrower else M.goblin
	part.call(load("res://models/goblin_body.obj"), skin, _body); part.call(load("res://models/goblin_teeth.obj"), M.bone, _body)
	_al = part.call(load("res://models/goblin_arm.obj"), skin, _body, Vector3(-.265, .67, 0)); _ar = part.call(load("res://models/goblin_arm.obj"), skin, _body, Vector3(.265, .67, 0)); _ll = part.call(load("res://models/goblin_leg.obj"), skin, _rig, Vector3(-.12, .41, 0)); _lr = part.call(load("res://models/goblin_leg.obj"), skin, _rig, Vector3(.12, .41, 0))
	var fit := Transform3D(Basis().scaled(Vector3(1, 1, .90)), Vector3(0, 0, .035))
	part.call(world.shared("skirt", func(): return Kit.lathe([[.262, .235], [.300, .225], [.312, .24], [.285, .36], [.258, .49], [.235, .50]], 11)), M.cloth2 if thrower else M.cloth, _body).get_child(0).transform *= fit
	part.call(world.shared("belt", func(): return Kit.ring(.272, .035, .024, .010)), M.wood, _body, Vector3(0, .485, 0)).get_child(0).transform *= fit
	if not thrower: part.call(world.shared("pad", func(): return Kit.merge([[Kit.lathe([[.115, -.05], [.128, -.045], [.125, .0], [.10, .06], [.055, .098], [.03, .105], [0, .20]], 16), Kit.X(Vector3(0, .015, 0), Vector3(.45, 1, 0))]])), M.steel, _al)
	for x in [-.105, .105]: var e := MeshInstance3D.new(); e.mesh = world.shared("eye", func(): return sph(.056)); e.material_override = M.eye; e.position = Vector3(x, 1.02, -.248); _body.add_child(e); _eyes.append(e); var q := MeshInstance3D.new(); q.mesh = world.shared("pupil", func(): return sph(.024)); q.material_override = M.navy; q.position = Vector3(x * .92, 1.02, -.292); _body.add_child(q)
	_held = Node3D.new(); _ar.add_child(_held); _held.position = Vector3(0, -.49, -.10)
	if thrower: part.call(world.shared("rock", func(): return world._rock(77, 10, 40.0, .85, 8)), M.rock, _held); _held.get_child(0).scale = Vector3.ONE * .17
	else:
		part.call(world.shared("club", func(): return Kit.lathe([[0, -.16], [.035, -.15], [.030, .1], [.055, .35], [.10, .55], [.105, .68], [.07, .77], [0, .79]], 14)), M.wood, _held); part.call(world.shared("clubring", func(): return Kit.merge([[Kit.ring(.094, .03, .022, .006), Kit.X(Vector3(0, .46, 0))], [Kit.ring(.117, .03, .022, .006), Kit.X(Vector3(0, .62, 0))]] + Kit.around(.10, 5, .54).map(func(x): return [Kit.lathe([[.03, 0], [0, .08]], 8), x]))), M.steel, _held); _held.rotation_degrees.x = -70
	_rig.rotation.y = _yaw
func sph(r): var s := SphereMesh.new(); s.radius = r; s.height = r * 2; s.radial_segments = 14; s.rings = 7; return s

func centre() -> Vector3: return global_position + Vector3.UP * .7 * size
func _go(s: G, d := 0.0):
	if state == G.WINDUP or state == G.STRIKE: if s != G.STRIKE: _drop_token()
	state = s; _t = 0; _dur = d
func _drop_token(): if _token: _token = false; camp.tokens += 1
func alert(): if state == G.IDLE: _go(G.NOTICE, randf_range(.35, .75)); _cool = randf_range(.1, .8)

func hit(dmg: float, push: Vector3, big: bool):
	if dead: return
	hp -= dmg; hurt_at = _clock; _flash = 1; _freeze = .11 if big else .055; velocity = push; camp.alert(); world.sfx.at("crunch" if big else "thud", centre(), .9)
	if hp <= 0:
		dead = true; _drop_token(); state = G.DEAD; _t = 0; velocity = push * 1.15 + Vector3.UP * 3.5; _spin = Vector3(randf_range(-9, -4), randf_range(-5, 5), randf_range(-4, 4)); world.sfx.at("die", centre(), .8); camp.lost(self)
	else: world.sfx.at("yelp", centre(), .6); _go(G.STAGGER, .75 if big else .34)

func _physics_process(dt):
	_clock += dt; _flash = maxf(0, _flash - dt * 7)
	if _freeze > 0: _freeze -= dt; _rig.position = Vector3(randfn(0, .02), 0, randfn(0, .02)); return
	_rig.position = Vector3.ZERO; _t += dt; _cool -= dt
	var p: Player = world.player; if state == G.IDLE and is_on_floor() and p.global_position.distance_squared_to(global_position) > 4900: return # far camps cost nothing
	var to := p.global_position - global_position; var up := to.y; to.y = 0; var dist := to.length(); var dir := to / maxf(dist, .01); var want := Vector3.ZERO; var face := Vector3.ZERO; var ground := is_on_floor()
	match state:
		G.IDLE:
			if not p.dead and dist < SEE and absf(up) < 9: camp.alert()
			if _clock - hurt_at > 6: hp = minf(HP, hp + 20 * dt) # back home, patching up
			var g := _goal - global_position; g.y = 0
			if g.length() > .6: want = g.normalized() * 1.6; face = want
			elif _t > 2.5: _t = randf(); _goal = home + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		G.NOTICE: # spots you: a hop and a yelp before running in
			face = dir
			if _t - dt <= 0 and ground: velocity.y = 4.2; world.sfx.at("yelp", centre(), .5, 1.25)
			if _t >= _dur: _go(G.CHASE)
		G.CHASE:
			face = dir
			if p.dead or global_position.distance_to(home) > LEASH or dist > SEE * 2.2: _go(G.IDLE); _goal = home
			elif thrower:
				want = dir * RUN * .8 if dist > 14 else (-dir * RUN * .75 if dist < 7 else dir.cross(Vector3.UP) * 2.2 * (1 if _slot > PI else -1))
				if _cool <= 0 and dist < 22 and camp.take(self): _token = true; _go(G.WINDUP, .75); world.sfx.at("growl", centre(), .6, 1.4)
			else:
				var ring := p.global_position + Vector3(cos(_slot), 0, sin(_slot)) * (2.8 if _cool > 0 else 1.5) - global_position; ring.y = 0; want = ring.normalized() * RUN * clampf(ring.length() * .9, 0, 1)
				if _cool <= 0 and ground and absf(up) < 2.0 and (dist < 2.1 or (dist > 3.6 and dist < 6.8 and randf() < dt * 1.6)) and camp.take(self): _token = true; _pounce = dist > 3.0; _go(G.WINDUP, .62 if _pounce else .50); world.sfx.at("growl", centre(), .7)
		G.WINDUP:
			face = dir if _t < _dur * .75 else Vector3.ZERO
			if _t >= _dur:
				_landed = false; var f := -Basis(Vector3.UP, _yaw).z
				if thrower: _throw(p); _go(G.RECOVER, .8)
				elif _pounce: velocity = f * clampf(dist * 1.75, 7, 11) + Vector3.UP * 5.2; _go(G.STRIKE, .75); world.sfx.at("yelp", centre(), .5, 1.3)
				else: velocity = f * 6.5; _go(G.STRIKE, .20); world.sfx.at("swing", centre(), .7)
		G.STRIKE:
			var f := -Basis(Vector3.UP, _yaw).z
			if not _landed and dist < (1.35 if _pounce else 2.0) and absf(up) < 1.7 and (dist < .7 or dir.dot(f) > .35): _landed = true; p.hurt(16.0 if _pounce else 12.0, global_position)
			if dist < 1.25 and (_landed or not _pounce): velocity.x *= .6; velocity.z *= .6 # stop short instead of ending up in your face
			if _t >= _dur or (_pounce and _t > .25 and ground): _go(G.RECOVER, .85 if _pounce else .60)
		G.RECOVER: if _t >= _dur: _cool = randf_range(.6, 1.5); _slot = randf() * TAU; _go(G.CHASE)
		G.STAGGER: if _t >= _dur: _cool = randf_range(.05, .5); _go(G.CHASE)
		G.DEAD:
			_rig.rotate_object_local(Vector3.RIGHT, _spin.x * dt); _rig.rotate_y(_spin.y * dt)
			if _t > 1.1 or (_t > .35 and ground): world.fx.puff(centre(), 9, 1.3, 3.5); world.sfx.at("pop", centre(), .8); queue_free(); return
	# steering: keep apart, step round walls, hop when stuck
	if state in [G.IDLE, G.CHASE]:
		for g in camp.members:
			if g != self and is_instance_valid(g) and not g.dead: var a: Vector3 = global_position - g.global_position; a.y = 0; if a.length() < 1.15 and a.length() > .01: want += a.normalized() * (1.15 - a.length()) * 7
		if want.length() > 2:
			var o := global_position + Vector3.UP * .5; var w := want.normalized(); var q := PhysicsRayQueryParameters3D.create(o, o + w * 1.6, 1); var h := get_world_3d().direct_space_state.intersect_ray(q)
			if not h.is_empty() and h.normal.y < .6: want = (w - h.normal * w.dot(h.normal)).normalized() * want.length() * .9 + h.normal * 1.5
			_stuck = _stuck + dt if Vector2(velocity.x, velocity.z).length() < 1.2 else 0.0; if _stuck > .5 and ground: velocity.y = 8.5; _stuck = 0
		velocity.x = move_toward(velocity.x, want.x, 38 * dt); velocity.z = move_toward(velocity.z, want.z, 38 * dt)
	elif ground and state != G.STRIKE: velocity.x = move_toward(velocity.x, 0, 24 * dt); velocity.z = move_toward(velocity.z, 0, 24 * dt)
	if dist < 1.15 and absf(up) < 1.5 and ground and state != G.DEAD: velocity -= dir * (1.15 - dist) * 60 * dt
	velocity.y -= 22 * dt; move_and_slide()
	if global_position.y < -30: global_position = home + Vector3.UP
	if face.length() > .1: _yaw = lerp_angle(_yaw, atan2(-face.x, -face.z), 1 - exp(-10 * dt))
	_animate(dt)

func _throw(p: Player):
	var r := ThrownRock.new(); r.world = world; r.owner_goblin = self; world.add_child(r); r.global_position = global_position + Vector3.UP * 1.3 * size
	var tgt := p.global_position + Vector3.UP * .9 + Vector3(p.velocity.x, 0, p.velocity.z) * .45; var d := tgt - r.global_position; var T := clampf(Vector2(d.x, d.z).length() / 15.0, .45, 1.4); r.vel = Vector3(d.x / T, d.y / T + .5 * ThrownRock.GRAV * T, d.z / T); world.sfx.at("throw", centre(), .8)

func _animate(dt):
	for m in _meshes: m.set_instance_shader_parameter("flash", _flash)
	var sp := Vector2(velocity.x, velocity.z).length(); var wb := _walk; _walk += sp * dt * 2.9;
	if floorf(wb / PI) != floorf(_walk / PI) and sp > 3 and is_on_floor() and state != G.DEAD: world.sfx.at("step", global_position, .28)
	var s := sin(_walk) * clampf(sp / 5.0, 0, 1); var k := 1 - exp(-18 * dt)
	if state == G.DEAD: _al.rotation.x = 2.6; _ar.rotation.x = 2.4; _ll.rotation.x = .7; _lr.rotation.x = -.5; return
	var w := {"lean": -.10 - clampf(sp * .035, 0, .28), "al": .20 - s * 1.0, "ar": .45 + s * .6, "y": absf(cos(_walk)) * .05 * clampf(sp / 5.0, 0, 1) + sin(_clock * 2.6 + _slot) * .006, "sq": 1.0, "held": -70.0}; var hot := 0.0
	match state:
		G.WINDUP: var u := clampf(_t / (_dur * .6), 0, 1); hot = u; w.lean = .16 * u; w.ar = lerpf(.5, 2.75 if not _pounce else -1.0, u); w.al = lerpf(.2, 1.2 if not _pounce else -1.0, u); w.held = lerpf(-70, -138, u); w.sq = 1 - .20 * u + sin(_clock * 55) * .012 * u; w.y = -.07 * u
		G.STRIKE: w.lean = -.65; w.ar = .75 if not _pounce else 2.1; w.al = -.6 if not _pounce else 2.1; w.held = -135.0; w.sq = 1.10
		G.RECOVER: w.lean = -.40; w.ar = .5; w.al = .2; w.held = -125.0; w.sq = .94 + sin(_clock * 9) * .02
		G.NOTICE: w.lean = .12; w.ar = 2.2; w.al = 2.2; w.held = -120.0
		G.STAGGER: w.lean = .50; w.ar = -.9; w.al = -1.1; w.sq = .92
	if state == G.STRIKE: k = 1 - exp(-42 * dt)
	_rig.rotation.y = _yaw; _body.rotation.x = lerpf(_body.rotation.x, w.lean, k); _al.rotation.x = lerpf(_al.rotation.x, w.al, k); _ar.rotation.x = lerpf(_ar.rotation.x, w.ar, k); _ll.rotation.x = lerpf(_ll.rotation.x, s * .95, k); _lr.rotation.x = lerpf(_lr.rotation.x, -s * .95, k); _body.position.y = lerpf(_body.position.y, w.y, k)
	if not thrower: _held.rotation_degrees.x = lerpf(_held.rotation_degrees.x, w.held, k)
	_rig.scale = Vector3(size / sqrt(w.sq), size * w.sq, size / sqrt(w.sq)); for e in _eyes: e.material_override = world.mats.eye_hot if hot > .15 else world.mats.eye
