class_name Avatar extends Node3D
## Another player, as you see them. The body is a stand-in until the real characters are in.
const TALL := 1.5
const HUES := [Color(.36, .62, 1.0), Color(1.0, .55, .35), Color(.78, .48, 1.0), Color(1.0, .82, .30), Color(.30, .88, .78), Color(1.0, .46, .66)]
const SWING := .52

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
var _b: Bones
var _mesh: MeshInstance3D
var _sword: Node3D
var _gun: Node3D
var _tag: Label3D
var _walk := 0.0
var _clock_t := 0.0
var _swing := 9.0
var _heavy := false
var _kick := 0.0
var _flash := 0.0
var _flags := 2
var _fall := 0.0

func _ready():
	_rig = Node3D.new(); add_child(_rig); _rig.scale = Vector3.ONE * TALL
	var m: Node3D = load("res://models/goblin.glb").instantiate(); _rig.add_child(m); var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]; _b = Bones.new(sk)
	var hue: Color = HUES[id % HUES.size()] if id > 0 else HUES[0]; _mesh = m.find_child("Goblin", true, false); _mesh.material_override = world.sh("creature", {"skin_lit": hue, "skin_shade": Color(hue.r * .32, hue.g * .34, hue.b * .62)}); m.find_child("Club", true, false).visible = false
	# the same sword and gun you carry, with ordinary materials
	_sword = _copy(world.weapons._sword, .82); _gun = _copy(world.weapons._model, 1.05); sk.add_child(_sword); sk.add_child(_gun)
	_tag = Label3D.new(); _tag.text = title; _tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _tag.font_size = 44; _tag.outline_size = 12; _tag.pixel_size = .0045; _tag.modulate = Color(1, .95, .84); _tag.outline_modulate = Color(.06, .03, .07, .9); _tag.position.y = 2.25; add_child(_tag); visible = false

func _copy(n: Node3D, s: float) -> Node3D:
	var o := Node3D.new(); var c := n.duplicate(); c.transform = Transform3D(); o.add_child(c); c.scale = Vector3.ONE * s / TALL; c.visible = true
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
func hurt(dmg: float, from: Vector3): if not dead: world.net.hurt_player(id, dmg, from)
func act(what: int, v: Vector3):
	if what == Net.SHOT:
		shots += 1; _kick = 1; var a := _gun.global_transform * Vector3(0, .05, -.30); world.fx.tracer(a, v, true); world.sfx.at("shot", a, .55)
	elif what == Net.SWING: _swing = 0; _heavy = v.x > .5; world.sfx.at("heavy" if _heavy else "swing", global_position + Vector3.UP, .7)

func _process(dt):
	var e := track.at(clock.there() - (.0 if world.net.alone else Net.BEHIND)); if e.is_empty(): return
	visible = true; _clock_t += dt; var was := hp; global_position = e[1]; velocity = e[2]; pitch = e[4]; state = e[5][0]; _flags = e[5][1]; hp = e[5][2]; dead = _flags & 1
	if hp < was - 1: _flash = 1
	_flash = maxf(0, _flash - dt * 6); _kick = lerpf(_kick, 0, 1 - exp(-16 * dt)); _swing += dt; if DisplayServer.get_name() != "headless": _pose(dt, e[3])

func _pose(dt: float, yaw: float):
	_mesh.set_instance_shader_parameter("flash", _flash); var sp := Vector2(velocity.x, velocity.z).length(); var ground := _flags & 2 > 0; var gun := _flags & 8 > 0; var w := Bones.REST.duplicate(); var k := 1 - exp(-18 * dt)
	var back := -1.0 if Vector3(velocity.x, 0, velocity.z).dot(-Basis(Vector3.UP, yaw).z) < -.5 else 1.0
	var run := clampf(sp / 6.0, 0, 1) if ground and state == Player.S.NORMAL else 0.0; var wb := _walk; _walk += sp * dt * 1.75 * back; var s := sin(_walk) * run
	if run > .4 and floorf(wb / PI) != floorf(_walk / PI): world.sfx.at("step", global_position, .3)
	w.lean -= .16 * run * back; w.twist = s * .18; w.y = absf(cos(_walk)) * .05 * run + sin(_clock_t * 2.2 + id) * .004; w.head = .06 + pitch * .7
	w.tl = lerpf(.16, .22 + s * .95, run); w.tr = lerpf(.10, .22 - s * .95, run); w.kl = lerpf(.24, .3 + maxf(0, cos(_walk)) * 1.3, run); w.kr = lerpf(.24, .3 + maxf(0, -cos(_walk)) * 1.3, run); w.ls -= s * .7; w.rs += s * .35; w.ear = -.2 * run
	if _flags & 4 and ground and state == Player.S.NORMAL: w.merge({"y": -.20, "tl": w.tl + .75, "tr": w.tr + .55, "kl": w.kl + 1.0, "kr": w.kr + 1.0, "lean": w.lean - .15}, true)
	if not ground and state == Player.S.NORMAL: w.merge({"tl": .75, "tr": -.05, "kl": 1.15, "kr": .85, "ls": 1.0, "lo": .95, "ear": .3 if velocity.y < 0 else -.3}, true)
	match state:
		Player.S.SLIDE: w.merge({"y": -.33, "lean": .55, "tl": 1.55, "tr": 1.25, "kl": .25, "kr": 1.20, "ls": -.6, "lo": .9, "head": -.25 + pitch * .5}, true)
		Player.S.DASH: w.merge({"lean": -.55, "tl": .9, "tr": -.7, "kl": .9, "kr": .7, "ls": -.9, "ear": -.6}, true)
		Player.S.MANTLE: w.merge({"lean": -.4, "ls": 1.9, "tl": 1.2, "kl": 1.5}, true)
		Player.S.RIDE: w.merge({"y": -.10, "tl": .5, "tr": .1, "kl": .9, "kr": .7, "ls": .6, "lo": 1.2, "lean": -.2}, true)
		Player.S.CLIMB: w.merge({"ls": 2.6 + sin(_clock_t * 7) * .25, "lo": .1, "tl": .8, "tr": .7, "kl": 1.4, "kr": 1.3}, true)
	var aim := pitch
	if gun: # both hands on the gun, pointing where they look
		var low := 1.0 if _flags & 16 else 0.0; aim = lerpf(pitch, -.5, low); w.merge({"rs": 1.05 + aim * .9, "ro": .30, "re": .62, "ls": 1.35 + aim * .9 - .3 * low, "lo": -.10, "le": .40 + .5 * low, "twist": w.twist * .3 - .10}, true)
	elif _swing < SWING:
		var hit := .24
		if _swing < hit - .05: k = 1 - exp(-26 * dt); w.merge({"rs": 2.5, "re": 1.1, "ro": .4, "twist": -.55, "lean": .12, "club": 165.0}, true)
		else: k = 1 - exp(-34 * dt); w.merge({"rs": .75 if _heavy else 1.15, "re": .12, "ro": .2 if _heavy else -.35, "twist": .65, "lean": -.40, "club": -28.0 if _heavy else 4.0, "tl": .7, "kl": .7}, true)
	elif _flags & 32: w.merge({"rs": 2.6, "re": 1.1, "ro": .4, "twist": -.6, "club": 170.0}, true)
	if dead: w.merge({"rs": 1.2, "ls": 1.0, "ro": 1.2, "lo": 1.2, "tl": .2, "tr": -.1, "kl": .3, "kr": .5, "lean": .1}, true)
	_b.ease_to(w, k); _b.apply(); _sword.visible = not gun and not dead; _gun.visible = gun and not dead
	if gun: var r := Basis(Vector3.RIGHT, lerpf(_gun.basis.get_euler().x, aim, k) if _gun.basis.determinant() > .5 else aim); _gun.transform = Transform3D(r, _b.grip() + r * Vector3(.0, .035, -.05 + .04 * _kick))
	else: _sword.transform = _b.hold(_b.p.club)
	_fall = move_toward(_fall, 1.0 if dead else 0.0, dt * 3.2); _rig.basis = (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _fall * _fall * 1.45)).scaled_local(Vector3.ONE * TALL); _rig.position.y = .22 * _fall; _tag.visible = not dead
