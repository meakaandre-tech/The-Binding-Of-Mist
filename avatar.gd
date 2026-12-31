class_name Avatar extends Node3D
## Another player, as you see them. Bodies and moves are Quaternius's, dressed by art/people.py.
const SKINS := [[Color(1.0, .96, .92), Color(.62, .50, .66)], [Color(.62, 1.02, .55), Color(.22, .46, .42)], [Color(.62, .86, 1.10), Color(.26, .34, .66)], [Color(.78, .60, .50), Color(.36, .24, .36)], [Color(1.10, .66, .60), Color(.56, .22, .38)], [Color(.80, .72, 1.05), Color(.36, .28, .64)]]
const CLOTH := [Color(.20, .46, .78), Color(.82, .30, .24), Color(.92, .66, .22), Color(.16, .60, .52), Color(.60, .30, .66), Color(.86, .80, .70)]
const LOCO := ["Idle_Loop", "Jog_Fwd_Loop", "Sprint_Loop", "Crouch_Idle_Loop", "Crouch_Fwd_Loop", "Jump_Loop", "Slide_Loop", "NinjaJump_Idle_Loop", "Death01", "Walk_Loop"]
const ARMS := ["Sword_Idle", "Sword_Regular_A", "Sword_Regular_B", "Sword_Regular_C", "Pistol_Reload"]
const PACE := {"Jog_Fwd_Loop": 5.2, "Sprint_Loop": 8.2, "Crouch_Fwd_Loop": 1.9, "Walk_Loop": 1.6} # how fast each one looks right, in m/s

static var _lib: AnimationLibrary
var world
var id := 0
var title := "Player"
var hp := Player.HP_MAX
var dead := false
var velocity := Vector3.ZERO
var track := Net.Track.new()
var clock := Net.Clock.new()
var state := 0
var pitch := 0.0
var shots := 0
var _rig: Node3D
var _mesh: MeshInstance3D
var _tree: AnimationTree
var _sword: Node3D
var _gun: Node3D
var _tag: Label3D
var _palm := Vector3.ZERO
var _loco := ""
var _arm := ""
var _swing := 9.0
var _heavy := false
var _left := false
var _flash := 0.0
var _flags := 2
var _step := 0.0
var _turn := 0.0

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
	return _lib

func _ready():
	_rig = Node3D.new(); add_child(_rig); var girl := id % 2 == 1; var m: Node3D = load("res://models/%s.glb" % ("female" if girl else "male")).instantiate(); _rig.add_child(m); m.rotation.y = PI # the pack's people face the other way
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]; sk.name = "Skeleton3D"; _mesh = m.find_children("*", "MeshInstance3D", true, false)[0]; _mesh.extra_cull_margin = 1.0
	var skin: Array = SKINS[id % SKINS.size()]; var cl: Color = CLOTH[(id / 2) % CLOTH.size()]; var k := "female" if girl else "male"; var tx := func(a: String, d: Dictionary) -> Material: return world.sh("person", d.merged({"textured": true, "tex": load("res://tex/kit/%s.jpg" % a), "nrm": load("res://tex/kit/%s_n.jpg" % k) if a == k else null}))
	var M := {"Skin": tx.call(k, {"lit": skin[0], "shade": skin[1], "gloss": .35, "strokes": .2}), "Hair": tx.call("hair2" if girl else "hair1", {"lit": Color(1.1, 1.0, .95), "shade": Color(.55, .45, .6)}), "Eyes": tx.call("eye", {"lit": Color(1.1, 1.1, 1.1), "shade": Color(.8, .8, .9), "gloss": .8, "strokes": 0.0}),
		"Tunic": world.sh("person", {"lit": cl, "shade": Color(cl.r * .40, cl.g * .36, cl.b * .62), "strokes": .6, "gloss": .12}), "Trousers": world.sh("person", {"lit": Color(.36, .30, .34), "shade": Color(.15, .12, .24), "strokes": .6, "gloss": .1}), "Leather": world.sh("person", {"lit": Color(.58, .34, .20), "shade": Color(.24, .11, .14), "strokes": .5, "gloss": .4})}
	for i in _mesh.mesh.get_surface_count(): _mesh.set_surface_override_material(i, M[_mesh.mesh.surface_get_material(i).resource_name])
	_build_tree(sk)
	# the same sword and gun you carry, with ordinary materials
	var hand := BoneAttachment3D.new(); hand.bone_name = "hand_r"; sk.add_child(hand)
	_sword = _copy(world.weapons._sword, .80); _gun = _copy(world.weapons._model, 1.0); hand.add_child(_sword); hand.add_child(_gun); _palm = sk.get_bone_rest(sk.find_bone("middle_01_r")).origin * .8; _sword.position = _palm
	_tag = Label3D.new(); _tag.text = title; _tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _tag.font_size = 44; _tag.outline_size = 12; _tag.pixel_size = .0045; _tag.modulate = Color(1, .95, .84); _tag.outline_modulate = Color(.06, .03, .07, .9); _tag.position.y = 2.12; add_child(_tag); visible = false

## Legs play one move while the arms hold, swing, aim or reload over the top of it.
func _build_tree(sk: Skeleton3D):
	var ap := AnimationPlayer.new(); sk.get_parent().add_child(ap); ap.add_animation_library("", moves()); ap.root_node = ap.get_path_to(sk.get_parent())
	var bt := AnimationNodeBlendTree.new(); var clip := func(n: String) -> AnimationNodeAnimation: var a := AnimationNodeAnimation.new(); a.animation = n; return a
	var pick := func(nm: String, list: Array, fade: float):
		var tr := AnimationNodeTransition.new(); tr.xfade_time = fade; tr.input_count = list.size(); bt.add_node(nm, tr)
		for i in list.size(): tr.set_input_name(i, list[i]); tr.set_input_reset(i, not list[i].ends_with("Loop") or list[i] == "Slide_Loop"); bt.add_node(nm + list[i], clip.call(list[i])); bt.connect_node(nm, i, nm + list[i])
	pick.call("loco", LOCO, .16); pick.call("arms", ARMS, .07)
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

func _copy(n: Node3D, s: float) -> Node3D:
	var o := Node3D.new(); var c := n.duplicate(); c.transform = Transform3D(); o.add_child(c); c.scale = Vector3.ONE * s; c.visible = true
	for i: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if i.material_override: i.material_override = _plain(i.material_override)
		for q in i.get_surface_override_material_count(): if i.get_surface_override_material(q): i.set_surface_override_material(q, _plain(i.get_surface_override_material(q)))
	return o
func _plain(m: Material) -> Material:
	if not m is ShaderMaterial: return m
	if not world._cache.has(m): var d: ShaderMaterial = m.duplicate(); d.set_shader_parameter("view", false); world._cache[m] = d
	return world._cache[m]

func heard(e: Array): clock.heard(e[0]); track.add(e)
func newest() -> Vector3: return track.q[-1][1] if not track.q.is_empty() else global_position
func hurt(dmg: float, from: Vector3, push := 1.0): if not dead: world.net.hurt_player(id, dmg, from, push)
func act(what: int, v: Vector3):
	if what == Net.SHOT:
		shots += 1; var a := _gun.global_transform * Vector3(0, .06, -.34); world.fx.tracer(a, v, true); world.sfx.at("shot", a, .55)
	elif what == Net.SWING: _swing = 0; _heavy = v.x > .5; _left = not _left and not _heavy; world.sfx.at("heavy" if _heavy else "swing", global_position + Vector3.UP, .7)

func _process(dt):
	var e := track.at(clock.there() - (.0 if world.net.alone else Net.BEHIND)); if e.is_empty(): return
	visible = true; var was := hp; global_position = e[1]; velocity = e[2]; pitch = e[4]; state = e[5][0]; _flags = e[5][1]; hp = e[5][2]; dead = _flags & 1
	if hp < was - 1: _flash = 1
	_flash = maxf(0, _flash - dt * 6); _swing += dt; if DisplayServer.get_name() != "headless": pose(dt, e[3])

func pose(dt: float, yaw: float):
	_mesh.set_instance_shader_parameter("flash", _flash); var flat := Vector3(velocity.x, 0, velocity.z); var sp := flat.length(); var ground := _flags & 2 > 0; var gun := _flags & 8 > 0; var face := -Basis(Vector3.UP, yaw).z; var go := "Idle_Loop"; var low := _flags & 4 > 0
	if dead: go = "Death01"
	elif state == Player.S.SLIDE: go = "Slide_Loop"
	elif state == Player.S.DASH: go = "Sprint_Loop"
	elif not ground or state in [Player.S.RIDE, Player.S.CLIMB, Player.S.MANTLE]: go = "Jump_Loop"
	elif low: go = "Crouch_Fwd_Loop" if sp > .5 else "Crouch_Idle_Loop"
	elif sp > 7.8: go = "Sprint_Loop"
	elif sp > 2.6: go = "Jog_Fwd_Loop"
	elif sp > .4: go = "Walk_Loop"
	if go != _loco: _loco = go; _tree.set("parameters/loco/transition_request", go)
	var back := -1.0 if sp > .5 and flat.normalized().dot(face) < -.35 else 1.0
	_tree.set("parameters/pace/scale", back * clampf(sp / PACE[go], .5, 1.7) if PACE.has(go) else 1.0)
	# what the arms do
	var arm := "Sword_Idle"; var beat := 1.0
	if gun: arm = "Pistol_Reload"; beat = 1.67 / Weapons.RELOAD
	elif _swing < .55: arm = "Sword_Regular_C" if _heavy else ("Sword_Regular_B" if _left else "Sword_Regular_A"); beat = 1.6 if _heavy else 1.0
	if arm != _arm or (_swing <= dt * 1.5 and not gun): _arm = arm; _tree.set("parameters/arms/transition_request", arm)
	_tree.set("parameters/beat/scale", beat); var firing := 0.0 if _flags & 16 else 1.0
	_tree.set("parameters/which/blend_amount", firing if gun else 0.0); _tree.set("parameters/aim/blend_amount", clampf(pitch / .9, -1, 1)); _tree.set("parameters/over/blend_amount", 0.0 if dead or state == Player.S.SLIDE and not gun and _swing > .55 else 1.0)
	if gun: _gun.rotation_degrees = Vector3(80.0 - 41.0 * pitch * firing, -10, -7); _gun.position = _palm + _gun.basis * Vector3(.0, .055, -.075) # sits in the palm and points where they look
	_sword.visible = not gun and not dead; _gun.visible = gun and not dead; _tag.visible = not dead
	# hips turn towards the way they are going, so running sideways doesn't skate
	var side := 0.0; if ground and sp > 1 and not dead and state == Player.S.NORMAL: var d := flat.normalized() * back; side = clampf(wrapf(atan2(-d.x, -d.z) - yaw, -PI, PI), -.9, .9)
	_turn = lerpf(_turn, side, 1 - exp(-10 * dt)); _rig.rotation.y = yaw + _turn * .6
	if ground and sp > 2 and not low: _step += sp * dt; if _step > (2.6 if sp > 7 else 2.0): _step = 0; world.sfx.at("step", global_position, .3)
