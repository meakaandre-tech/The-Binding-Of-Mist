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
var _skel: Skeleton3D
var _mesh: MeshInstance3D
var _bone := {}
var _rest := {}
var _loc := {}
var _p := {}                    # the pose being shown, eased towards the one each state asks for
var _held: MeshInstance3D

func _ready():
	add_to_group("enemy"); collision_layer = 2; collision_mask = 1; floor_max_angle = deg_to_rad(52); floor_snap_length = .4
	var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = .28 * size; s.height = 1.15 * size; c.shape = s; c.position.y = .58 * size; add_child(c)
	_slot = randf() * TAU; _cool = randf_range(.3, 1.4); home = global_position; _goal = home; _yaw = randf() * TAU
	_rig = Node3D.new(); add_child(_rig); _rig.scale = Vector3.ONE * size
	# modelled in Blender, see art/goblin.blend. One skinned mesh, moved by the bones below
	var model: Node3D = load("res://models/goblin.glb").instantiate(); _rig.add_child(model); _skel = model.find_children("*", "Skeleton3D", true, false)[0]
	_mesh = model.find_child("Goblin", true, false); _mesh.material_override = world.mats.goblin_skin2 if thrower else world.mats.goblin_skin; _mesh.visibility_range_end = 130
	for b in _skel.get_bone_count(): var nm := _skel.get_bone_name(b).replace("_", "."); _bone[nm] = b; _rest[nm] = _skel.get_bone_global_rest(b).basis.orthonormalized(); _loc[nm] = _skel.get_bone_rest(b).basis.orthonormalized()
	_held = model.find_child("Club", true, false); _held.reparent(_skel, false); _held.material_override = _mesh.material_override; _held.visibility_range_end = 90
	if thrower: _held.mesh = world.shared("rock", func(): return world._rock(77, 10, 40.0, .85, 8)); _held.material_override = world.mats.rock; _held.scale = Vector3.ONE * .17
	_rig.rotation.y = _yaw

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

## Turns a bone by R, written in the goblin's own space: X right, Y up, -Z forward.
func _turn(b: String, R: Basis): _skel.set_bone_pose_rotation(_bone[b], (_loc[b] * _rest[b].inverse() * R * _rest[b]).get_rotation_quaternion())
func _rx(a: float) -> Basis: return Basis(Vector3.RIGHT, a)
const REST := {"y": 0.0, "lean": -.14, "twist": 0.0, "head": .10, "nod": 0.0, "ls": .20, "lo": .62, "le": .55, "rs": .30, "ro": .62, "re": .80, "tl": .28, "tr": .28, "kl": .50, "kr": .50, "club": 62.0, "ear": 0.0, "sq": 1.0}
func _animate(dt):
	_mesh.set_instance_shader_parameter("flash", _flash)
	var sp := Vector2(velocity.x, velocity.z).length(); var wb := _walk; _walk += sp * dt * 2.7
	if floorf(wb / PI) != floorf(_walk / PI) and sp > 3 and is_on_floor() and state != G.DEAD: world.sfx.at("step", global_position, .28)
	var run := clampf(sp / 5.0, 0, 1) if state in [G.IDLE, G.CHASE] else 0.0; var s := sin(_walk) * run; var k := 1 - exp(-16 * dt); var hot := 0.0; var w := REST.duplicate()
	# idle breathing and the run
	w.lean -= .26 * run - sin(_clock * 2.4 + _slot) * .02; w.head += .20 * run + sin(_clock * 1.1 + _slot) * .05; w.twist = s * .30; w.y = absf(cos(_walk)) * .055 * run + sin(_clock * 2.4 + _slot) * .005
	w.tl = lerpf(w.tl, .30 + s * .95, run); w.tr = lerpf(w.tr, .30 - s * .95, run); w.kl = lerpf(w.kl, .35 + maxf(0, cos(_walk)) * 1.35, run); w.kr = lerpf(w.kr, .35 + maxf(0, -cos(_walk)) * 1.35, run)
	w.ls -= s * .85; w.le += .55 * run; w.rs += s * .45; w.club += 40 * run; w.ear = -.30 * run + sin(_walk * 2) * .10 * run + sin(_clock * 1.7 + _slot * 3) * .05
	match state:
		G.WINDUP:
			var u := clampf(_t / (_dur * .55), 0, 1); u = 1 - (1 - u) * (1 - u); hot = u; var sh := sin(_clock * 55) * .02 * u; w.ear = -.55 * u; w.head = .25 * u
			if _pounce: w.merge({"lean": -.55 * u, "ls": -.9 * u, "rs": -.9 * u, "le": .3, "re": .3, "tl": .28 + .75 * u, "tr": .28 + .75 * u, "kl": .5 + 1.25 * u, "kr": .5 + 1.25 * u, "y": -.12 * u, "club": 62 + 110 * u, "head": .6 * u, "sq": 1 - .10 * u + sh}, true)
			else: w.merge({"lean": .16 * u, "twist": -.60 * u, "rs": lerpf(.3, 2.55, u) + sh, "re": lerpf(.8, 1.15, u), "ro": .35, "ls": 1.05 * u, "le": .5, "tl": .28 + .35 * u, "tr": .28 - .30 * u, "kl": .7, "kr": .75, "y": -.05 * u, "club": lerpf(62, 172, u), "sq": 1 - .07 * u}, true)
		G.STRIKE:
			k = 1 - exp(-38 * dt); hot = .6
			if _pounce: w.merge({"lean": -.45, "rs": 2.3, "ls": 2.2, "re": .4, "le": .4, "tl": .9, "tr": .2, "kl": 1.5, "kr": 1.0, "club": 110.0, "head": .45, "ear": -.6, "sq": 1.07}, true)
			else: w.merge({"lean": -.62, "twist": .70, "rs": .95, "re": .10, "ro": .45, "ls": -.8, "le": .5, "tl": .85, "tr": -.45, "kl": .8, "kr": .35, "club": -22.0, "head": .5, "ear": .3, "sq": 1.05, "y": -.05}, true)
		G.RECOVER: w.merge({"lean": -.48 + sin(_clock * 8) * .03, "head": -.05, "rs": .45, "re": .25, "ls": .35, "le": .25, "club": -35.0, "tl": .45, "kl": .75, "tr": .1, "kr": .5, "ear": -.35, "y": -.03}, true)
		G.NOTICE: w.merge({"lean": .10, "head": .15, "rs": 2.3, "ls": 2.3, "re": .5, "le": .6, "club": 80.0, "ear": .45, "tl": .5, "tr": .2, "kl": .8, "kr": .5}, true)
		G.STAGGER: k = 1 - exp(-26 * dt); w.merge({"lean": .50, "head": .55, "twist": .35, "rs": -.7, "ls": -.9, "re": .7, "le": .7, "club": 120.0, "ear": .6, "tl": .7, "tr": -.2, "kl": .6, "kr": .5}, true)
		G.DEAD: w.merge({"lean": .3, "head": .7, "rs": 2.6, "ls": 2.4, "re": .3, "le": .3, "tl": .8, "tr": -.6, "kl": .9, "kr": 1.1, "ear": .7, "club": 100.0}, true)
	for q in w: _p[q] = lerpf(_p.get(q, w[q]), w[q], k)
	var P := _p; _mesh.set_instance_shader_parameter("rage", hot); _skel.position.y = P.y
	_turn("hips", _rx(P.lean * .35) * Basis(Vector3.UP, P.twist * .3)); _turn("chest", _rx(P.lean * .65) * Basis(Vector3.UP, P.twist * .7)); _turn("head", Basis(Vector3.UP, -P.twist * .8) * _rx(P.head - P.lean * .45))
	for e in [["L", 1.0], ["R", -1.0]]: _turn("ear." + e[0], Basis(Vector3.BACK, -e[1] * P.ear * .7) * Basis(Vector3.UP, e[1] * minf(P.ear, 0) * .9))
	for e in [["L", 1.0, P.ls, P.lo, P.le], ["R", -1.0, P.rs, P.ro, P.re]]: var out := Basis(Vector3.BACK, e[1] * e[3]); _turn("uarm." + e[0], _rx(e[2]) * out); _turn("farm." + e[0], out.inverse() * _rx(e[4]) * out)
	for e in [["L", P.tl, P.kl], ["R", P.tr, P.kr]]: _turn("thigh." + e[0], _rx(e[1] - P.lean * .35)); _turn("shin." + e[0], _rx(-e[2])); _turn("foot." + e[0], _rx(e[2] - e[1]))
	# the club follows the hand but points where the move needs it
	var at := _skel.get_bone_global_pose(_bone["grip.R"]).origin; var a := deg_to_rad(P.club); var y := Vector3(.12, sin(a), -cos(a)).normalized(); var x := y.cross(Vector3(0, -cos(a), -sin(a))).normalized()
	_held.transform = Transform3D(Basis(x, y, x.cross(y)), at) if not thrower else Transform3D(Basis().scaled(Vector3.ONE * .17), at); if thrower: _held.visible = state != G.RECOVER
	if state != G.DEAD: _rig.rotation.y = _yaw; _rig.scale = Vector3(size / sqrt(P.sq), size * P.sq, size / sqrt(P.sq))
