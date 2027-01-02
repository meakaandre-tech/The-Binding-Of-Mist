class_name Avatar extends Node3D
## Another player, as you see them. Bodies and moves are Quaternius's, dressed by art/people.py.
const SKINS := [[Color(1.0, .96, .92), Color(.62, .50, .66)], [Color(.62, 1.02, .55), Color(.22, .46, .42)], [Color(.62, .86, 1.10), Color(.26, .34, .66)], [Color(.78, .60, .50), Color(.36, .24, .36)], [Color(1.10, .66, .60), Color(.56, .22, .38)], [Color(.80, .72, 1.05), Color(.36, .28, .64)]]
const OUTFITS := ["peasant", "ranger"]
const LOCO := ["Idle_Loop", "Jog_Fwd_Loop", "Sprint_Loop", "Crouch_Idle_Loop", "Crouch_Fwd_Loop", "Jump_Loop", "Slide_Loop", "NinjaJump_Idle_Loop", "Death01", "Walk_Loop", Stride.NAME, Stride.STILL]
const ARMS := ["Sword_Idle", "Sword_Hold", "Sword_Regular_A", "Sword_Regular_B", "Sword_Regular_C", "Pistol_Reload"]
const PACE := {"Jog_Fwd_Loop": 5.2, "Sprint_Loop": 8.2, "Crouch_Fwd_Loop": 1.9, "Walk_Loop": 1.6} # how fast each one looks right, in m/s

# Leaning into every change of speed, so the feet stay under the weight. Turn these to taste
const LEAN := .005              # how far to lean for each m/s2, in radians
const LEAN_DASH := 3.0          # a dash leans this many times more
const LEAN_MOST := .26          # never further than this (15 degrees)
const LEAN_AIR := .4            # share of it left in the air, where there is nothing to push against
const LEAN_SELF := .3           # share of it on your own body in first person. Your view itself never leans
const LEAN_SPRING := Vector2(14, .9) # speed, damping. Less damping: more wobble when you stop
const LEAN_SENSE := 10.0        # how quickly a change of speed is noticed. Higher: sharper and more nervous

const LENS := 1.664             # your own arms are drawn as if through a 62 degree lens, so a wide view doesn't stretch them

static var _lib: AnimationLibrary
var world
var id := 0
var own := false                # this is you: legs and a shadow only, your arms are drawn by arms.gd
var title := "Player"
var hp := Player.HP_MAX
var dead := false
var velocity := Vector3.ZERO
var track := Net.Track.new()
var clock := Net.Clock.new()
var state := 0
var pitch := 0.0
var hits := 0
var shots := 0
var _rig: Node3D
var _mesh: MeshInstance3D
static var fresh := not (Hero.OLD in OS.get_cmdline_user_args()) # the new body from puppet.gd, or the old one on animations
var puppet: Puppet
var _swing_clip := ""
var _mine := 0.0                 # how long a remote player has been in the air or on the ground, to guess the legs
var _legs: MeshInstance3D       # what you see of yourself in first person
var _tree: AnimationTree
var _sword: Node3D
var _gun: Node3D
var stow: Stow                  # the weapon that is put away
var _was_dead := false
var _in_hand := false           # someone else's: a gun and not a sword. It changes halfway through the switch
var _switch := 0.0
var gear: Dictionary = Gear.PARTS   # which parts the gun in hand is made of
var _hold: Hold
var _tag: Label3D
var _loco := ""
var _sk: Skeleton3D
var _ease: Ease
var _mix := ""                  # what every part of the body is doing, to notice when it changes
var _face: BoneAttachment3D     # rides on the head
var _brow := Transform3D()      # the eyes, seen from the head bone
var _arm := ""
var _swing := 9.0
var _heavy := false
var _left := false
var _flash := 0.0
var _flags := 2
var _step := 0.0
var _air := 0.0                 # how long since the feet touched something. Small bumps don't count as jumping
var _turn := 0.0
static var rolling := true      # stand and run the way stride.gd does. F4 goes back to the finished animations, to compare
var wheel := 0.0                # how far round the stride is, 0 to 1
var _way := 0.0                 # the way the hips point
var _tilt := Spring.new(LEAN_SPRING.x, LEAN_SPRING.y)
var _usual := Vector3.ZERO      # the speed a moment ago, smoothed
var push := Vector3.ZERO        # acceleration along the ground, smoothed

const SOLDIER := "res://models/soldier.res" # not in git: its maker doesn't allow sharing the files. See art/soldier.gd
static func moves() -> AnimationLibrary: # only the parts that move, and loops that loop
	if _lib: return _lib
	_lib = AnimationLibrary.new()
	for file in ["moves", "fights"]:
		var s: Node = load("res://models/%s.glb" % file).instantiate(); var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
		for raw in ap.get_animation_list():
			var n: String = raw; for w in LOCO: if w.trim_suffix("_Loop") == raw: n = w # Godot takes "Loop" off the names when it imports them
			var a: Animation = ap.get_animation(raw).duplicate(); if n.ends_with("Loop") or n.ends_with("Idle") and n != "LayToIdle" or n.begins_with("Pistol_Aim") or n in Arsenal.LOOPS: a.loop_mode = Animation.LOOP_LINEAR
			for i in range(a.get_track_count() - 1, -1, -1):
				var p := a.track_get_path(i); var bone := String(p.get_concatenated_subnames())
				if a.track_get_type(i) == Animation.TYPE_SCALE_3D or a.track_get_type(i) == Animation.TYPE_POSITION_3D and bone != "pelvis": a.remove_track(i); continue
				a.track_set_path(i, NodePath("Skeleton3D:" + bone))
			_lib.add_animation(n, a)
		s.free()
	var g0 := _lib.get_animation("Sword_Regular_A"); var g := Animation.new(); g.length = 1.0; g.loop_mode = Animation.LOOP_LINEAR # the guard that the sword moves start and end in
	for i in g0.get_track_count(): var j := g.add_track(g0.track_get_type(i)); g.track_set_path(j, g0.track_get_path(i)); g.track_insert_key(j, 0.0, g0.track_get_key_value(i, 0))
	_lib.add_animation("Sword_Guard", g)
	if ResourceLoader.exists(SOLDIER): var more: AnimationLibrary = load(SOLDIER); for n in more.get_animation_list(): _lib.add_animation(n, more.get_animation(n))
	return _lib

static func outfit(look: int) -> int: return (look / 2) % OUTFITS.size()
static func body(look: int) -> Node3D: return load("res://models/%s%s.glb" % ["female" if look % 2 == 1 else "male", ["", "_ranger"][outfit(look)]]).instantiate()
## Skin, hair and clothes for one person. view: for the arms in front of your own camera
static func dress(world, look: int, view := false) -> Dictionary:
	var girl := look % 2 == 1; var skin: Array = SKINS[look % SKINS.size()]; var k := "female" if girl else "male"; var wear: String = OUTFITS[outfit(look)]; var v := {"view": view}
	var tx := func(a: String, d: Dictionary, n := "") -> Material: return world.sh("person", d.merged({"textured": true, "tex": load("res://tex/kit/%s.jpg" % a), "nrm": load("res://tex/kit/%s_n.jpg" % n) if n != "" else null}).merged(v))
	return {"Skin": tx.call(k, {"lit": skin[0], "shade": skin[1], "gloss": .35, "strokes": .2}, k), "Hair": tx.call("hair2" if girl else "hair1", {"lit": Color(1.1, 1.0, .95), "shade": Color(.55, .45, .6)}), "Eyes": tx.call("eye", {"lit": Color(1.1, 1.1, 1.1), "shade": Color(.8, .8, .9), "gloss": .8, "strokes": 0.0}),
		"Outfit": tx.call("%s%d" % [wear, 1 + (look / 4) % 3], {"lit": Color(1.25, 1.2, 1.15), "shade": Color(.62, .52, .76), "strokes": .3, "gloss": .3}, wear)}
static var _parts := {}
## Only the arms of a body, or everything except the arms and head
static func part(m: Mesh, sk: Skeleton3D, what: String) -> Mesh:
	var key := [m, what]; if _parts.has(key): return _parts[key]
	var keep := {}; for b in sk.get_bone_count():
		var q := b; var arm := false; var up := false
		while q >= 0: var n := sk.get_bone_name(q); arm = arm or n.begins_with("clavicle"); up = up or n.begins_with("clavicle") or n == "neck_01"; q = sk.get_bone_parent(q)
		var n_ := sk.get_bone_name(b); if (arm if what == "arms" else n_ not in ["Head", "neck_01"] and not n_.begins_with("head") if what == "headless" else not up): keep[b] = true
	var o := ArrayMesh.new()
	for s in m.get_surface_count():
		var bare: float = absf(sk.get_bone_global_rest(sk.find_bone("lowerarm_l")).origin.x) - .09 if what == "arms" and m.surface_get_material(s).resource_name == "Skin" else -1.0 # no bare shoulder poking through the sleeve
		var a := m.surface_get_arrays(s); var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]; var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]; var n := bo.size() / (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(); var ok := PackedByteArray(); ok.resize(bo.size() / n)
		for i in ok.size():
			var w := 0.0
			for j in n: if keep.has(bo[i * n + j]): w += we[i * n + j]
			ok[i] = 1 if w > .5 and absf((a[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i].x) > bare else 0
		var out := PackedInt32Array(); for i in range(0, ix.size(), 3): if ok[ix[i]] and ok[ix[i + 1]] and ok[ix[i + 2]]: out.append_array(ix.slice(i, i + 3))
		if out.is_empty(): continue
		a[Mesh.ARRAY_INDEX] = out; o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, m.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS); o.surface_set_material(o.get_surface_count() - 1, m.surface_get_material(s))
	_parts[key] = o; return o

func rebuild():
	for c in get_children(): c.free()
	_loco = ""; _arm = ""; _ready()
func _ready():
	var look := 0 if id == 1 else id; _st = Guns.plain(gear); _full = _st.cells; _rig = Node3D.new(); add_child(_rig); var m := body(look); _rig.add_child(m); m.rotation.y = PI # the pack's people face the other way
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]; sk.name = "Skeleton3D"; _sk = sk; _mesh = m.find_children("*", "MeshInstance3D", true, false)[0]; _mesh.extra_cull_margin = 1.0; var M := dress(world, look)
	for i in _mesh.mesh.get_surface_count(): _mesh.set_surface_override_material(i, M[_mesh.mesh.surface_get_material(i).resource_name])
	if not fresh: _build_tree(sk)
	_ease = Ease.new()
	if not fresh: sk.add_child(_ease)
	_mix = ""; var hb := sk.find_bone("Head"); var hr := sk.get_bone_global_rest(hb); _brow = hr.affine_inverse() * Transform3D(Basis(), hr.origin + Vector3(0, .09, .09)); _face = BoneAttachment3D.new(); _face.bone_name = "Head"; sk.add_child(_face)
	_sword = Gear.sword(world); _gun = Gear.gun(world, false, gear); Gear.hold(sk, _sword, "hand_r"); _hold = Hold.new(); _hold.free = .06; _hold.setup(sk, _gun, look); stow = Stow.new(); stow.setup(sk, _gun, _sword)
	if fresh: puppet = Puppet.new(); _rig.add_child(puppet); puppet.setup(m, sk, moves(), _gun, _hold, _sword)
	if own:
		var legs: MeshInstance3D = _mesh.duplicate(); legs.mesh = part(_mesh.mesh, sk, "headless" if fresh else "legs"); _mesh.get_parent().add_child(legs); _legs = legs; legs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; for i in legs.mesh.get_surface_count(): legs.set_surface_override_material(i, M[legs.mesh.surface_get_material(i).resource_name])
	_tag = Label3D.new(); _tag.text = title; _tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _tag.font_size = 44; _tag.outline_size = 12; _tag.pixel_size = .0045; _tag.modulate = Color(1, .95, .84); _tag.outline_modulate = Color(.06, .03, .07, .9); _tag.position.y = 2.12; add_child(_tag); visible = false; if own: _tag.text = ""; outside(world.view != null and world.view.on)

## Your own body: all of it when seen from outside, only the legs and a shadow through your own eyes.
func outside(on: bool):
	var how := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; _legs.visible = not on; _mesh.cast_shadow = how; if fresh: how = GeometryInstance3D.SHADOW_CASTING_SETTING_ON # one body: the same hands and gun from inside and outside
	for n in [_sword, _gun]: for i in n.find_children("*", "MeshInstance3D", true, false): i.cast_shadow = how

## Legs play one move while the arms hold, swing, aim or reload over the top of it.
func _build_tree(sk: Skeleton3D):
	var ap := AnimationPlayer.new(); sk.get_parent().add_child(ap); ap.add_animation_library("", moves()); ap.root_node = ap.get_path_to(sk.get_parent())
	if not _lib.has_animation(Stride.NAME): _lib.add_animation(Stride.NAME, Stride.build(sk, _lib)); _lib.add_animation(Stride.STILL, Stride.stand(sk, _lib))
	var bt := AnimationNodeBlendTree.new(); var clip := func(n: String) -> AnimationNodeAnimation: var a := AnimationNodeAnimation.new(); a.animation = n; return a
	var pick := func(nm: String, list: Array):
		var tr := AnimationNodeTransition.new(); tr.xfade_time = 0.0; tr.input_count = list.size(); bt.add_node(nm, tr)
		for i in list.size(): tr.set_input_name(i, list[i]); tr.set_input_reset(i, not list[i].ends_with("Loop") or list[i] == "Slide_Loop"); bt.add_node(nm + list[i], clip.call(list[i])); bt.connect_node(nm, i, nm + list[i])
	pick.call("loco", LOCO); pick.call("arms", ARMS); var at := LOCO.find(Stride.NAME); bt.disconnect_node("loco", at); bt.add_node("wheel", AnimationNodeTimeSeek.new()); bt.connect_node("wheel", 0, "loco" + Stride.NAME); bt.connect_node("loco", at, "wheel")
	bt.add_node("pace", AnimationNodeTimeScale.new()); bt.connect_node("pace", 0, "loco"); bt.add_node("beat", AnimationNodeTimeScale.new()); bt.connect_node("beat", 0, "arms")
	var aim := AnimationNodeBlend3.new(); bt.add_node("aim", aim); for q in [["down", "Pistol_Aim_Down", 0], ["level", "Pistol_Aim_Neutral", 1], ["up", "Pistol_Aim_Up", 2]]: bt.add_node(q[0], clip.call(q[1])); bt.connect_node("aim", q[2], q[0])
	bt.add_node("which", AnimationNodeBlend2.new()); bt.connect_node("which", 0, "beat"); bt.connect_node("which", 1, "aim")
	var over := AnimationNodeBlend2.new(); over.filter_enabled = true
	for b in sk.get_bone_count():
		var q := b; var top := false
		while q >= 0 and not top:
			top = sk.get_bone_name(q) == "spine_02"; q = sk.get_bone_parent(q)
		if top: over.set_filter_path(NodePath("Skeleton3D:" + sk.get_bone_name(b)), true)
	bt.add_node("over", over); bt.connect_node("over", 0, "pace"); bt.connect_node("over", 1, "which"); bt.connect_node("output", 0, "over")
	_tree = AnimationTree.new(); _tree.tree_root = bt; sk.get_parent().add_child(_tree); _tree.anim_player = _tree.get_path_to(ap); _tree.root_node = _tree.get_path_to(sk.get_parent()); _tree.active = true

func heard(e: Array): clock.heard(e[0]); track.add(e)
func newest() -> Vector3: return track.q[-1][1] if not track.q.is_empty() else global_position
## Dying: what you held falls out of your hands.
func _let_go(gun: bool):
	if dead and not _was_dead and _gun: Stow.drop(world, _gun if gun else _sword, velocity)
	_was_dead = dead
func hurt(dmg: float, from: Vector3, push := 1.0): if not dead: world.net.hurt_player(id, dmg, from, push)
## Shows a shot of whatever this player is holding. v: where it ended, or how fast it left for things that fly.
func _shoot(a: Vector3, v: Vector3):
	var m := Guns.mode_of(gear.Chamber)
	match m:
		"missile", "grenade": var q := Payload.fire(world, m, a, v.limit_length(90), self); q.mine = false; q.blast = Guns.SPARK[gear.Chamber].get("blast", 3.0); world.sfx.at("rocket" if m == "missile" else "thunk", a, .7)
		"flame": var d := (v - a).limit_length(11); for i in 7: world.fx.flame(a + d * randf_range(.02, .20), d * randf_range(1.7, 3.2) + Vector3(randfn(0, .9), randfn(0, .6), randfn(0, .9)), 1.1)
		_: Bullet.show_from(world, a, v); world.sfx.at("shot", a, .55)
func act(what: int, v: Vector3):
	if what == Net.SHOT:
		shots += 1; _since = 0; _full = maxf(0, _full - 1.0 / _st.shots); if puppet: puppet.shot(Guns.kick(_st))
		_shoot((puppet.gun_place() if puppet else _gun.global_transform) * (_gun.get_meta("muzzle") as Vector3), v)
	elif what == Net.HURT:
		hits += 1; if puppet: puppet.struck(v)
	elif what == Net.SWING: swing(v.x > .5); world.sfx.at("heavy" if _heavy else "swing", global_position + Vector3.UP, .7)

func swing(big: bool): _swing = 0; _swing_clip = ""; _heavy = big; _left = not _left and not _heavy
func _process(dt):
	if own:
		var p: Player = world.player; dead = p.dead; velocity = p.velocity; _let_go(world.weapons.shown == 1); visible = not dead or world.view.on; if not visible or DisplayServer.get_name() == "headless": return
		var W: Weapons = world.weapons; _swing += dt; velocity = p.velocity; pitch = p.head.rotation.x; state = p.state; _flags = (2 if p.grounded() else 0) | (4 if p.low() else 0) | (8 if W.current == 1 else 0) | (16 if W.reload_t > 0 else 0)
		if fresh: _mirror(dt, p, W); return
		pose(dt, p.rotation.y)
		# the camera rides on your own face: hand the player the place between the eyes, and move the body along with whatever part of that it can't follow
		var brow := Basis(Vector3.UP, PI) * (_face.transform * _brow.origin); var eyes := Basis(Vector3.UP, _way) * brow; p.face = Basis(Vector3.UP, -p.rotation.y) * eyes; eyes = _rig.basis * brow # through your own eyes the head stays put and the legs lean away from it
		if world.view.on: global_position = p.global_position; return # from outside there is no view to keep up with
		var off := p.rotation_basis() * p.head.position - eyes; off.y = 0; global_position = p.global_position + off; return
	var e := track.at(clock.there() - (.0 if world.net.alone else Net.BEHIND)); if e.is_empty(): return
	visible = true; var was := hp; global_position = e[1]; velocity = e[2]; pitch = e[4]; state = e[5][0]; _flags = e[5][1]; hp = e[5][2]; dead = _flags & 1
	if hp < was - 1: _flash = 1
	var gun_ := _flags & 8 > 0; if gun_ != _in_hand and _switch <= 0: _switch = 1.0
	_switch = move_toward(_switch, 0, dt * Weapons.SWAP); if _switch < .5: _in_hand = gun_
	_let_go(_in_hand)
	_flash = maxf(0, _flash - dt * 6); _swing += dt; if DisplayServer.get_name() != "headless": pose(dt, e[3])

## Your own view rides on your face, so through your own eyes the old run stays until the new one is approved.
func rolls() -> bool: return rolling and (not own or world.view.on)

## Tips the whole body around the feet, towards whatever way it is speeding up.
func _lean(dt: float, flat: Vector3, ground: bool) -> Basis:
	push = (flat - _usual) * LEAN_SENSE; _usual += (flat - _usual) * (1 - exp(-LEAN_SENSE * dt))
	var much := 0.0 if dead or state not in [Player.S.NORMAL, Player.S.DASH] else LEAN * (LEAN_DASH if state == Player.S.DASH else 1.0 if ground else LEAN_AIR) * (LEAN_SELF if own and not world.view.on else 1.0)
	var to := push * much; var n := to.length(); if n > .0001: to *= LEAN_MOST * tanh(n / LEAN_MOST) / n
	var v := _tilt.step(to, dt); var a := v.length(); return Basis(Vector3.UP.cross(v).normalized(), a) if a > .0001 else Basis()

## Your own body: shows exactly what your mass, your eyes and your weapon are doing.
func _mirror(dt: float, p: Player, W: Weapons):
	var h := p as Hero; var q := puppet; global_position = h.soft_pos; _rig.basis = Basis(); q.speed = h.velocity; q.leg = h.soft_leg(); q.ground = h.on_ground; q.push = h.push; q.yaw = h.rotation.y; q.pitch = pitch; q.eye = h._eye; q.state = h.state; q.dead = dead
	q.gun_on = W.shown == 1; q.aim = W.aim; q.firing = W.firing(); q.sprint = h.sprinting and h.state == Player.S.NORMAL and h.hspeed() > 7 and W._ready_t > .45; q.load_t = W.loading(); q.load_from = W.load_from; q.load_n = W.load_n; q.full = float(W.ammo) / W.st.shots; q.far = W._far; q.inside = not world.view.on; q.heavy = Guns.heft(W.st); q.away = pow(sin(PI * W._swap), 1.5); q.swap = W._swap; q.swing = W.move_now(); q.wall = h._wall() if not h.on_ground and h.state == Player.S.NORMAL else Vector3.ZERO
	q.racked = stow.hangs(q.gun_on); q.update(dt); _sword.visible = not q.gun_on and not dead; _gun.visible = q.gun_on and not dead; stow.update(dt, q.gun_on)

## Someone else's body: the same, from what the network says. Their legs and their push have to be guessed.
func _show(dt: float, yaw: float):
	var q := puppet; var flat := Vector3(velocity.x, 0, velocity.z); push = push.lerp((flat - _usual) / maxf(dt, .001), 1 - exp(-12 * dt)).limit_length(140); _usual = flat; var was := q.ground; _mesh.set_instance_shader_parameter("flash", _flash); _rig.basis = Basis()
	q.ground = _flags & 2 > 0; var want := Hero.SLIDING if state == Player.S.SLIDE else Hero.CROUCHED if _flags & 4 else Hero.TALL; if q.ground and not was: _squash.vel.x += clampf(q._fell * .55, -9, 0)
	q.leg = maxf(Hero.SHORTEST, _squash.step(Vector3(want, 0, 0), dt).x); q.speed = velocity; q.push = push; q.yaw = yaw; q.pitch = pitch; q.eye = q.leg + .67; q.state = state; q.dead = dead; q.gun_on = _in_hand; q.away = pow(sin(PI * _switch), 1.5); q.swap = _switch; q.sprint = flat.length() > 7.6 and _flags & 2 > 0 and state == Player.S.NORMAL and _since > .45; _since += dt
	q.heavy = Guns.heft(_st); q.aim = move_toward(q.aim, 1.0 if _flags & 64 and _in_hand and not dead else 0.0, dt * 7); q.far = _look_far(dt, yaw)
	if not _flags & 16: _reload = -1.0
	elif _reload < 0: _reload = 0; _cells = _next if not _next.is_empty() else [0, _st.cells]; _next = [] # not told: then all of them
	else: _reload += dt * _st.swap
	if _reload >= 0: q.load_from = _cells[0]; q.load_n = _cells[1]; if _reload > .05: _full = _cells[0] + clampi(floori((_reload - Guns.CELL_START) / Guns.CELL_EACH + 1 - Guns.CELL_IN), 0, _cells[1])
	q.full = _full; q.load_t = minf(_reload, Guns.cell_time(q.load_n) - .01) if _reload >= 0 else -1.0
	var clip := "Sword_Regular_C" if _heavy else ("Sword_Regular_B" if _left else "Sword_Regular_A"); q.swing = [clip, _swing * (1.6 if _heavy else 1.0)] if _swing < .6 and not q.gun_on else ["", 0.0]
	q.racked = stow.hangs(q.gun_on); q.update(dt); _sword.visible = not q.gun_on and not dead; _gun.visible = q.gun_on and not dead; stow.update(dt, q.gun_on); _tag.visible = not dead
	if q.ground and flat.length() > 2 and not _flags & 4: _step += flat.length() * dt; if _step > (2.6 if flat.length() > 7 else 2.0): _step = 0; world.sfx.at("step", global_position, .3)
var _squash := Spring.new(13, .65)
var _reload := -1.0
var _cells := [0, 0]            # the first place they fill, and how many cells go in
var _next := []                 # the same for a reload that was told, but that you don't see yet
var _full := 0.0                # cells left, as well as you can tell from here
var _st := {}                   # the numbers of their gun, as if its parts were plain
var _since := 9.0               # how long ago they fired
var _far := 20.0
var _far_to := 20.0
var _far_t := randf() * .1      # not everyone in the same frame
## They start loading. False if their gun can't be loaded like that.
func loads(from: int, n: int) -> bool:
	if from < 0 or n < 1 or from + n > _st.cells: return false
	_next = [from, n]; if _reload >= 0 and _reload < .3: _cells = _next; _next = [] # it came late
	return true
## How far away the thing is that they look at. Their gun points there, like yours does.
func _look_far(dt: float, yaw: float) -> float:
	_far_t -= dt
	if _far_t <= 0 and _in_hand:
		_far_t = .1; var o := global_position + Vector3.UP * puppet.eye; var most := maxf(_st.range, Weapons.RANGE); var h := Bullet.meets(world, o, o + Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3(0, 0, -most))
		_far_to = clampf(o.distance_to(h.at), 3.0, Weapons.RANGE) if not h.is_empty() else Weapons.RANGE
	_far = 1 / lerpf(1 / _far, 1 / _far_to, 1 - exp(-12 * dt)); return _far

func pose(dt: float, yaw: float):
	if fresh: _show(dt, yaw); return
	if not own: _mesh.set_instance_shader_parameter("flash", _flash)
	var flat := Vector3(velocity.x, 0, velocity.z); var sp := flat.length(); var ground := _flags & 2 > 0; _air = 0.0 if ground else _air + dt; var gun := _flags & 8 > 0; var face := -Basis(Vector3.UP, yaw).z; var go := "Idle_Loop"; var low := _flags & 4 > 0
	if dead: go = "Death01"
	elif state == Player.S.SLIDE: go = "Slide_Loop"
	elif state == Player.S.DASH: go = "Sprint_Loop"
	elif _air > .10 or not ground and velocity.y > 4.0 or state in [Player.S.RIDE, Player.S.CLIMB, Player.S.MANTLE]: go = "Jump_Loop"
	elif low: go = "Crouch_Fwd_Loop" if sp > .5 else "Crouch_Idle_Loop"
	elif sp > (7.4 if _loco == "Sprint_Loop" else 7.9): go = "Sprint_Loop"
	elif sp > (2.3 if _loco in ["Jog_Fwd_Loop", "Sprint_Loop"] else 2.8): go = "Jog_Fwd_Loop"
	elif sp > (.25 if _loco not in ["Idle_Loop", Stride.STILL] else .5): go = "Walk_Loop"
	if go in ["Sprint_Loop", "Jog_Fwd_Loop", "Walk_Loop"] and state == Player.S.NORMAL and rolls(): go = Stride.NAME if sp > (1.0 if _loco == Stride.NAME else 1.5) else "Idle_Loop"
	if go == "Idle_Loop" and rolls(): go = Stride.STILL
	var lie := dead or state == Player.S.SLIDE and not gun and _swing > .55; var mix := "%s %s %s %s" % [go, gun, _flags & 16, lie]
	if mix != _mix: if _mix != "": _ease.cut(.18 if go == "Jump_Loop" or _loco == "Jump_Loop" else .28)
	_mix = mix
	if go != _loco: _loco = go; _tree.set("parameters/loco/transition_request", go)
	var back := -1.0 if sp > .5 and flat.normalized().dot(face) < -.35 else 1.0
	if go == Stride.NAME: wheel = fposmod(wheel + back * sp * dt / Stride.length(sp), 1.0); _tree.set("parameters/wheel/seek_request", wheel)
	_tree.set("parameters/pace/scale", back * clampf(sp / PACE[go], .5, 1.7) if PACE.has(go) else 1.0)
	# what the arms do
	var arm := "Sword_Hold" if rolls() else "Sword_Idle"; var beat := 1.0
	if gun: arm = "Pistol_Reload"; beat = 1.67 / 2.0
	elif _swing < .55: arm = "Sword_Regular_C" if _heavy else ("Sword_Regular_B" if _left else "Sword_Regular_A"); beat = 1.6 if _heavy else 1.0
	if arm != _arm or (_swing <= dt * 1.5 and not gun):
		if _arm != "": _ease.cut(.10 if arm.begins_with("Sword_Regular") else .24)
		_arm = arm; _tree.set("parameters/arms/transition_request", arm)
	_tree.set("parameters/beat/scale", beat); var firing := 0.0 if _flags & 16 else 1.0
	_tree.set("parameters/which/blend_amount", firing if gun else 0.0); _tree.set("parameters/aim/blend_amount", clampf(pitch / .9, -1, 1)); _tree.set("parameters/over/blend_amount", 0.0 if lie else 1.0)
	_hold.on = gun and not dead; _hold.left = move_toward(_hold.left, 0.0 if _flags & 16 else 1.0, dt * 7)
	_sword.visible = not gun and not dead; _gun.visible = gun and not dead; stow.update(dt, gun); _tag.visible = not dead
	# hips turn towards the way they are going, so running sideways doesn't skate
	var side := 0.0; if ground and sp > 1 and not dead and state == Player.S.NORMAL: var d := flat.normalized() * back; side = clampf(wrapf(atan2(-d.x, -d.z) - yaw, -PI, PI), -.9, .9)
	_turn = lerpf(_turn, side, 1 - exp(-10 * dt)); _way = yaw + _turn * .6; _rig.basis = _lean(dt, flat, ground) * Basis(Vector3.UP, _way)
	if own: return
	if ground and sp > 2 and not low: _step += sp * dt; if _step > (2.6 if sp > 7 else 2.0): _step = 0; world.sfx.at("step", global_position, .3)
