extends CanvasLayer
## Stamina, speed, move names, course timer, help and settings.
var world
var draw_c: Control
var tip: Label
var move_l: Label
var info: Label
var time_l: Label
var help: Label
var menu: PanelContainer
var ring := 0
var t := 0.0
var best := INF
var last := 0.0
var _ping: AudioStreamPlayer
const CFG := "user://settings3.cfg"
var cfg := ConfigFile.new()

func lab(size: int, preset: int, off := Vector2.ZERO, al := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new(); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_outline_color", Color(.06, .03, .07, .9)); l.add_theme_constant_override("outline_size", 8); l.add_theme_color_override("font_color", Color(1, .95, .84)); l.horizontal_alignment = al
	add_child(l); l.set_anchors_and_offsets_preset(preset); l.grow_horizontal = Control.GROW_DIRECTION_BOTH if al == HORIZONTAL_ALIGNMENT_CENTER else Control.GROW_DIRECTION_END; l.position += off; return l

func _ready():
	layer = 5; process_mode = Node.PROCESS_MODE_ALWAYS
	draw_c = Control.new(); draw_c.set_anchors_preset(Control.PRESET_FULL_RECT); draw_c.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(draw_c); draw_c.draw.connect(_draw_hud)
	move_l = lab(30, Control.PRESET_CENTER_BOTTOM, Vector2(0, -170)); tip = lab(22, Control.PRESET_CENTER_BOTTOM, Vector2(0, -215)); time_l = lab(28, Control.PRESET_CENTER_TOP, Vector2(0, 18)); info = lab(17, Control.PRESET_TOP_LEFT, Vector2(20, 16), HORIZONTAL_ALIGNMENT_LEFT)
	help = lab(18, Control.PRESET_TOP_LEFT, Vector2(20, 52), HORIZONTAL_ALIGNMENT_LEFT)
	help.text = "Move  WASD\nSprint  double-tap W, keep holding\nJump, double jump, wall jump  Space\nDash, air dash  Shift\nDash jump  Space during a dash\nSlide  Ctrl or C at speed\nDown dash  double-tap Ctrl in the air\nClimb a ledge  hold W into it\nRide a pipe, grab a rope  E\nRestart  R\nChange time of day  N\nHide this  H     Settings  Esc"
	world.player.moved.connect(func(s): move_l.text = s; move_l.modulate.a = 1.6)
	var n := 11025; var b := PackedByteArray(); b.resize(n * 2)
	for i in n: var x := float(i) / n; b.encode_s16(i * 2, int((sin(x * 0.5 * TAU * 880) + .5 * sin(x * .5 * TAU * 1320)) * pow(1 - x, 3) * 9000))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = 22050; w.data = b; _ping = AudioStreamPlayer.new(); _ping.stream = w; _ping.volume_db = -8; add_child(_ping)
	_menu(); cfg.load(CFG); best = cfg.get_value("run", "best", INF); _apply()
	if DisplayServer.get_name() != "headless": pause(false)
	reset_run()

func opt(k, d): return cfg.get_value("opt", k, d)
func _menu():
	menu = PanelContainer.new(); add_child(menu); var sb := StyleBoxFlat.new(); sb.bg_color = Color(.17, .20, .36, .97); sb.border_color = Color(.96, .90, .80); sb.set_border_width_all(8); sb.set_corner_radius_all(28); sb.set_content_margin_all(28); menu.add_theme_stylebox_override("panel", sb)
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER); menu.grow_horizontal = Control.GROW_DIRECTION_BOTH; menu.grow_vertical = Control.GROW_DIRECTION_BOTH; menu.visible = false

func _fill_menu():
	for c in menu.get_children(): c.free()
	var v := VBoxContainer.new(); v.custom_minimum_size.x = 460; v.add_theme_constant_override("separation", 12); menu.add_child(v)
	var h := Label.new(); h.text = "Settings"; h.add_theme_font_size_override("font_size", 30); v.add_child(h)
	for s in [["Mouse speed", "sens", .4, 4.0, 1.0], ["Field of view", "fov", 70, 115, 90], ["Grass", "grass", 0.0, 1.0, 1.0], ["Render scale", "scale", .5, 1.0, 1.0]]:
		var r := HBoxContainer.new(); v.add_child(r); var l := Label.new(); l.text = s[0]; l.custom_minimum_size.x = 170; r.add_child(l)
		var sl := HSlider.new(); sl.min_value = s[2]; sl.max_value = s[3]; sl.step = 1.0 if s[3] > 10 else .05; sl.value = opt(s[1], s[4]); sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sl.custom_minimum_size.y = 28; r.add_child(sl)
		var n := Label.new(); n.text = str(sl.value); n.custom_minimum_size.x = 48; r.add_child(n); sl.value_changed.connect(func(x): n.text = str(x); cfg.set_value("opt", s[1], x); _apply())
	for s in [["Camera tilt, bob and speed effects", "fx", true], ["Thick mist and sun rays", "mist", true], ["Contact shadows (slow)", "ao", false], ["Bounce light (slow)", "ssil", false], ["Shadows", "shadow", true], ["Vsync", "vsync", true]]:
		var c := CheckButton.new(); c.text = s[0]; c.button_pressed = opt(s[1], s[2]); v.add_child(c); c.toggled.connect(func(x): cfg.set_value("opt", s[1], x); _apply())
	for s in [["Play", func(): pause(false)], ["Reset best time", func(): best = INF; cfg.set_value("run", "best", INF); cfg.save(CFG)], ["Quit", func(): cfg.save(CFG); get_tree().quit()]]:
		var b := Button.new(); b.text = s[0]; b.custom_minimum_size.y = 44; b.pressed.connect(s[1]); v.add_child(b)

func _apply():
	var p = world.player; p.sens = .0022 * opt("sens", 1.0); p.base_fov = opt("fov", 90.0); p.cam_fx = opt("fx", true)
	world.env.volumetric_fog_enabled = opt("mist", true); world.env.ssao_enabled = opt("ao", false); world.env.ssil_enabled = opt("ssil", false); world.sun.shadow_enabled = opt("shadow", true); get_viewport().scaling_3d_scale = opt("scale", 1.0)
	for g in world.grass: g.multimesh.visible_instance_count = int(g.multimesh.instance_count * opt("grass", 1.0)); g.visible = opt("grass", 1.0) > .01
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if opt("vsync", true) else DisplayServer.VSYNC_DISABLED)

func pause(on: bool):
	get_tree().paused = on; menu.visible = on; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	if on: _fill_menu()
	else: cfg.save(CFG)

func reset_run(): ring = 0; t = 0; _place()
func _place():
	var c: Array = world.course; var m = world.ring_mesh; m.position = c[ring]
	var a: Vector3 = c[ring - 1] if ring > 0 else c[0] + Vector3(0, 0, 6); var d := c[ring] - a as Vector3; d.y = 0
	m.basis = Basis(Quaternion(Vector3.UP, d.normalized()))

func _physics_process(dt):
	if get_tree().paused: return
	if ring > 0: t += dt
	var p: Vector3 = world.player.global_position + Vector3.UP * .9
	if p.distance_to(world.course[ring]) < 2.6:
		ring += 1; _ping.pitch_scale = 1.0 + ring * .05; _ping.play()
		if ring >= world.course.size():
			last = t; if t < best: best = t; cfg.set_value("run", "best", best); cfg.save(CFG)
			ring = 0; t = 0
		_place()

func _process(dt):
	if Input.is_action_just_pressed("pause"): pause(not get_tree().paused)
	if Input.is_action_just_pressed("help"): help.visible = not help.visible
	if Input.is_action_just_pressed("restart") and not get_tree().paused: world.respawn(); reset_run()
	move_l.modulate.a = maxf(0, move_l.modulate.a - dt * 1.4)
	info.text = "%d FPS" % Engine.get_frames_per_second()
	var b := "Best %.2f" % best if best < INF else ""
	time_l.text = ("Ring %d of %d    %.2f\n%s" % [ring, world.course.size(), t, b]) if ring > 0 else ("Finished in %.2f\n%s" % [last, b] if last > 0 else "Go through the glowing ring to start the course")
	tip.text = ""
	for z in world.zones:
		if world.player.global_position.distance_to(z.p) < z.r: tip.text = z.t
	if tip.text == "" and world.player.state == Player.S.NORMAL:
		var n: Dictionary = world.player.nearest_line(); if not n.is_empty(): tip.text = "Press E to climb" if n.l.rope else "Press E to ride"
	draw_c.queue_redraw()

func _draw_hud():
	var s := draw_c.size; var c := s * .5; var p = world.player
	draw_c.draw_arc(c, 11, 0, TAU, 32, Color(.12, .14, .30, .45), 6, true); draw_c.draw_arc(c, 11, 0, TAU, 32, Color(.98, .94, .86, .95), 3, true)
	var cream := Color(.96, .90, .80); var navy := Color(.24, .27, .44); var font: Font = move_l.get_theme_font("font")
	# stamina pill
	var o := Vector2(28, s.y - 96); _pill(Rect2(o + Vector2(24, 8), Vector2(330, 58)), cream); draw_c.draw_circle(o + Vector2(38, 37), 38, cream)
	var hot: bool = p.state == Player.S.DASH and not p._dash_air
	draw_c.draw_circle(o + Vector2(38, 37), 29, Color(.10, .78, .74)); draw_c.draw_colored_polygon([o + Vector2(44, 14), o + Vector2(24, 41), o + Vector2(37, 41), o + Vector2(31, 60), o + Vector2(53, 32), o + Vector2(40, 32)], cream)
	for i in 3:
		var r := Rect2(o + Vector2(82 + i * 87, 18), Vector2(81, 38)); var f := clampf(p.stamina - i, 0, 1); _pill(r, navy)
		if f > .12: _pill(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), Color(1, .86, .35) if hot else (Color(.10, .78, .74) if f > .999 else Color(.38, .55, .72)))
	# speed pill
	var v := "%.0f" % p.velocity.length(); var sq := Rect2(s.x - 188, s.y - 88, 160, 58); _pill(sq, cream); var w := font.get_string_size(v, 0, -1, 38).x
	draw_c.draw_string(font, sq.position + Vector2(64 - w * .5, 43), v, 0, -1, 38, navy); draw_c.draw_string(font, sq.position + Vector2(98, 41), "m/s", 0, -1, 24, Color(.55, .52, .56))
	# arrow to the next ring when it is off screen
	var cam: Camera3D = p.cam; var r: Vector3 = world.course[ring]; var l := cam.global_transform.affine_inverse() * r
	if l.z > -1 or not Rect2(Vector2.ZERO, s).has_point(cam.unproject_position(r)):
		var d := Vector2(l.x, -l.y * .3).normalized(); if d == Vector2.ZERO: d = Vector2.RIGHT
		var q := c + d * 110; var n := d.orthogonal(); draw_c.draw_colored_polygon([q + d * 16, q + n * 10, q - n * 10], Color(.35, 1, .92, .9))

func _pill(r: Rect2, c: Color):
	var sb := StyleBoxFlat.new(); sb.bg_color = c; sb.set_corner_radius_all(int(minf(r.size.y, r.size.x) * .5)); sb.corner_detail = 10; draw_c.draw_style_box(sb, r)
