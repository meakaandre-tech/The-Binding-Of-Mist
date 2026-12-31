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
var toast_l: Label
var _feed: Array = []            # small notes about things picked up or used
var _mark := 0.0
var _mark_big := false
var _hits: Array = []
var _red := 0.0
var _dead := 0.0
const CFG := "user://settings3.cfg"
var cfg := ConfigFile.new()

func lab(size: int, preset: int, off := Vector2.ZERO, al := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new(); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_outline_color", Color(.06, .03, .07, .9)); l.add_theme_constant_override("outline_size", 8); l.add_theme_color_override("font_color", Color(1, .95, .84)); l.horizontal_alignment = al
	add_child(l); l.set_anchors_and_offsets_preset(preset); l.grow_horizontal = Control.GROW_DIRECTION_BOTH if al == HORIZONTAL_ALIGNMENT_CENTER else Control.GROW_DIRECTION_END; l.position += off; return l

func _ready():
	layer = 5; process_mode = Node.PROCESS_MODE_ALWAYS
	draw_c = Control.new(); draw_c.set_anchors_preset(Control.PRESET_FULL_RECT); draw_c.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(draw_c); draw_c.draw.connect(_draw_hud)
	move_l = lab(30, Control.PRESET_CENTER_BOTTOM, Vector2(0, -190)); tip = lab(22, Control.PRESET_CENTER_BOTTOM, Vector2(0, -235)); time_l = lab(28, Control.PRESET_CENTER_TOP, Vector2(0, 18)); info = lab(17, Control.PRESET_TOP_LEFT, Vector2(20, 16), HORIZONTAL_ALIGNMENT_LEFT)
	help = lab(18, Control.PRESET_TOP_LEFT, Vector2(20, 52), HORIZONTAL_ALIGNMENT_LEFT)
	help.text = "Build  B     Use a machine  F     Change recipe  G\nIn build mode: choose  1 to 9 or scroll     Place  Left mouse\nTurn  R     Remove  X     Leave  B or right mouse\nSword: tap to swing, hold for a heavy hit  Left mouse\nGun: shoot  Left mouse     Aim  Right mouse     Reload  R\nSwap weapon  Q, 1, 2 or scroll\nSprint attack  swing while sprinting\nMove  WASD\nSprint  double-tap W, keep holding\nJump, double jump, wall jump  Space\nDash, air dash  Shift\nDash jump  Space during a dash\nSlide  Ctrl or C at speed\nDown dash  double-tap Ctrl in the air\nClimb a ledge  hold W into it\nRide a pipe, grab a rope  E\nRestart  T\nChange time of day  N\nHide this  H     Settings  Esc"
	toast_l = lab(40, Control.PRESET_CENTER_TOP, Vector2(0, 130)); toast_l.modulate.a = 0
	world.player.was_hurt.connect(func(from): _hits.append([from, 1.0]); _red = 1.0; world.sfx.play("hurt", .5))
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
	var title := func(s: String): var h := Label.new(); h.text = s; h.add_theme_font_size_override("font_size", 30); v.add_child(h)
	title.call("Play online"); var N: Net = world.net; var row := func() -> HBoxContainer: var q := HBoxContainer.new(); q.add_theme_constant_override("separation", 10); v.add_child(q); return q
	if N.mode == Net.OFF:
		var r1: HBoxContainer = row.call(); var edits := []
		for s in [["name", "Your name", "Player", 1.0], ["address", "Friend's address", "", 1.6]]: var e := LineEdit.new(); e.placeholder_text = s[1]; e.text = opt(s[0], "") as String; e.max_length = 16 if s[0] == "name" else 60; e.size_flags_horizontal = Control.SIZE_EXPAND_FILL; e.size_flags_stretch_ratio = s[3]; e.custom_minimum_size.y = 40; r1.add_child(e); edits.append(e); e.text_changed.connect(func(x): cfg.set_value("opt", s[0], x))
		var r2: HBoxContainer = row.call(); var go := func(f: Callable): N.me = Net.clean(edits[0].text); pause(false); f.call()
		for s in [["Host a game", func(): go.call(func(): N.host())], ["Join", func(): go.call(func(): N.join(edits[1].text))]]: var b := Button.new(); b.text = s[0]; b.custom_minimum_size.y = 40; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.pressed.connect(s[1]); r2.add_child(b)
	else:
		var l := Label.new(); l.text = "Playing: " + ", ".join([N.me] + N.avatars.values().map(func(a): return a.title)); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l)
		if N.mode == Net.SERVER: var a := Label.new(); a.text = "Friends on your wifi can join: " + addresses(); a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(a)
		var b := Button.new(); b.text = "Stop hosting" if N.mode == Net.SERVER else "Leave"; b.custom_minimum_size.y = 40; b.pressed.connect(func(): pause(false); N.leave("Back in your own world")); v.add_child(b)
	title.call("Settings")
	for s in [["Volume", "volume", 0.0, 1.0, .8], ["Mouse speed", "sens", .4, 4.0, 1.0], ["Field of view", "fov", 70, 115, 90], ["Grass", "grass", 0.0, 1.0, 1.0], ["Render scale", "scale", .5, 1.0, 1.0]]:
		var r := HBoxContainer.new(); v.add_child(r); var l := Label.new(); l.text = s[0]; l.custom_minimum_size.x = 170; r.add_child(l)
		var sl := HSlider.new(); sl.min_value = s[2]; sl.max_value = s[3]; sl.step = 1.0 if s[3] > 10 else .05; sl.value = opt(s[1], s[4]); sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sl.custom_minimum_size.y = 28; r.add_child(sl)
		var n := Label.new(); n.text = str(sl.value); n.custom_minimum_size.x = 48; r.add_child(n); sl.value_changed.connect(func(x): n.text = str(x); cfg.set_value("opt", s[1], x); _apply())
	for s in [["Camera tilt, bob and speed effects", "fx", true], ["Thick mist and sun rays", "mist", true], ["Contact shadows (slow)", "ao", false], ["Bounce light (slow)", "ssil", false], ["Shadows", "shadow", true], ["Vsync", "vsync", true]]:
		var c := CheckButton.new(); c.text = s[0]; c.button_pressed = opt(s[1], s[2]); v.add_child(c); c.toggled.connect(func(x): cfg.set_value("opt", s[1], x); _apply())
	var last_row: HBoxContainer = row.call()
	for s in [["Play", func(): pause(false)], ["Reset best time", func(): best = INF; cfg.set_value("run", "best", INF); cfg.save(CFG)], ["Quit", _quit]]:
		var b := Button.new(); b.text = s[0]; b.custom_minimum_size.y = 46; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.pressed.connect(s[1]); last_row.add_child(b)

func _apply():
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(.0001, opt("volume", .8))))
	var p = world.player; p.sens = .0022 * opt("sens", 1.0); p.base_fov = opt("fov", 90.0); p.cam_fx = opt("fx", true)
	world.env.volumetric_fog_enabled = opt("mist", true); world.env.ssao_enabled = opt("ao", false); world.env.ssil_enabled = opt("ssil", false); world.sun.shadow_enabled = opt("shadow", true); get_viewport().scaling_3d_scale = opt("scale", 1.0)
	for g in world.grass: g.multimesh.visible_instance_count = int(g.multimesh.instance_count * opt("grass", 1.0)); g.visible = opt("grass", 1.0) > .01
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if opt("vsync", true) else DisplayServer.VSYNC_DISABLED)

## This computer's addresses on the local network.
func addresses() -> String: return " or ".join(Array(IP.get_local_addresses()).filter(func(a): return a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254")).slice(0, 2))
func pause(on: bool):
	var online: bool = world.net and world.net.mode != Net.OFF; Inp.on = not on; get_tree().paused = on and not online; menu.visible = on; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	if on: _fill_menu()
	else: cfg.save(CFG)

var _ht := 0.0
func _clock_help(dt) -> bool: _ht += dt; return _ht > 40.0 and _ht - dt <= 40.0 # the key list tucks itself away once; H brings it back
func feed(s: String):
	_feed.push_front([s, 3.0]); if _feed.size() > 6: _feed.pop_back()
func toast(s: String): toast_l.text = s; toast_l.modulate.a = 3.0
func mark(big: bool): _mark = 1.0; _mark_big = big; world.sfx.play("hit", .22, 1.0 if not big else .75)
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
	if Input.is_action_just_pressed("pause"): pause(not menu.visible)
	if not menu.visible and Input.is_action_just_pressed("help"): help.visible = not help.visible
	if Input.is_action_just_pressed("restart") and not menu.visible:
		world.respawn(); reset_run(); if world.net.mode == Net.OFF: world._make_camps()
	toast_l.modulate.a = maxf(0, toast_l.modulate.a - dt); _mark = maxf(0, _mark - dt * 5); _red = maxf(0, _red - dt * 1.6)
	for x in _hits: x[1] -= dt
	_hits = _hits.filter(func(x): return x[1] > 0)
	for x in _feed: x[1] -= dt
	_feed = _feed.filter(func(x): return x[1] > 0)
	move_l.modulate.a = maxf(0, move_l.modulate.a - dt * 1.4)
	info.text = "%d FPS" % Engine.get_frames_per_second(); var N: Net = world.net
	if N.mode != Net.OFF: info.text += "     %d playing" % N.count() + ("     %d ms" % N.ping if N.mode == Net.CLIENT else "     Hosting")
	var b := "Best %.2f" % best if best < INF else ""
	time_l.text = ("Ring %d of %d    %.2f\n%s" % [ring, world.course.size(), t, b]) if ring > 0 else ("Finished in %.2f\n%s" % [last, b] if last > 0 and world.player.global_position.distance_to(world.course[-1]) < 40 else ("Go through the glowing ring to start the course" if world.player.global_position.distance_to(world.course[0]) < 26 else ""))
	tip.text = ""
	if help.visible and _clock_help(dt): help.visible = false
	for c in world.camps:
		if c.awake and not c.cleared and world.player.global_position.distance_to(c.global_position) < 45: tip.text = "Skeletons left: %d" % c.left()
	for z in world.zones:
		if world.player.global_position.distance_to(z.p) < z.r: tip.text = z.t
	if world.builder.on: tip.text = ""
	if tip.text == "" and not world.builder.on and world.player.state == Player.S.NORMAL:
		var n: Dictionary = world.player.nearest_line(); if not n.is_empty(): tip.text = "Press E to climb" if n.l.rope else "Press E to ride"
	draw_c.queue_redraw()

func _draw_hud():
	var s := draw_c.size; var c := s * .5; var p = world.player; var W = world.weapons
	_dead = move_toward(_dead, 1.0 if p.dead else 0.0, get_process_delta_time() * (.75 if p.dead else 1.6)); if _dead > 0: draw_c.draw_rect(Rect2(Vector2.ZERO, s), Color(.10, .05, .20, _dead * .96))
	# red edges when hurt or low
	var low := clampf(1 - p.hp / 45.0, 0, 1) * (.55 + .2 * sin(Time.get_ticks_msec() * .006)); var ra := maxf(_red * .55, low * .6)
	if ra > .01:
		for i in 14: var g := float(i) / 14; draw_c.draw_rect(Rect2(Vector2.ONE * i * 9, s - Vector2.ONE * i * 18), Color(.85, .08, .20, ra * pow(1 - g, 2.2) * .5), false, 10)
	for x in _hits: # which way the hit came from
		var l: Vector3 = p.global_transform.affine_inverse() * x[0]; var a := atan2(l.z, l.x); draw_c.draw_arc(c, 96, a - .30, a + .30, 16, Color(1, .25, .30, x[1]), 9, true)
	if _mark > 0:
		var r0 := 15.0 + 5 * _mark; var r1 := r0 + (15 if _mark_big else 10)
		for k in 4: var d := Vector2.RIGHT.rotated(PI / 4 + PI / 2 * k); draw_c.draw_line(c + W.cross + d * r0, c + W.cross + d * r1, Color(1, .80, .25, _mark) if _mark_big else Color(1, 1, 1, _mark), 5 if _mark_big else 4, true)
	# health above hurt skeletons
	for g in get_tree().get_nodes_in_group("enemy"):
		if g.dead or g._clock - g.hurt_at > 4: continue
		var hp3: Vector3 = g.global_position + Vector3.UP * 2.02 * g.size; if p.cam.is_position_behind(hp3): continue
		var u: Vector2 = p.cam.unproject_position(hp3) - Vector2(32, 0); _pill(Rect2(u - Vector2(3, 3), Vector2(70, 15)), Color(.96, .90, .80)); _pill(Rect2(u, Vector2(64, 9)), Color(.24, .27, .44)); _pill(Rect2(u, Vector2(maxf(9, 64 * g.hp / g.hp_max), 9)), Color(.95, .28, .38))
	for a in world.net.avatars.values(): # and above hurt players
		var hp3: Vector3 = a.global_position + Vector3.UP * 2.1; if a.dead or a.hp > 99 or p.global_position.distance_to(hp3) > 45 or p.cam.is_position_behind(hp3): continue
		var u: Vector2 = p.cam.unproject_position(hp3) - Vector2(32, 0); _pill(Rect2(u - Vector2(3, 3), Vector2(70, 15)), Color(.96, .90, .80)); _pill(Rect2(u, Vector2(64, 9)), Color(.24, .27, .44)); _pill(Rect2(u, Vector2(maxf(9, 64 * a.hp / Player.HP_MAX), 9)), Color(.30, .86, .52))
	if W.current == 0 and W._wait: draw_c.draw_arc(c, 24, -PI / 2, -PI / 2 + TAU * clampf(W._hold / W.charge(), 0, 1), 32, Color(1, .82, .35) if W._hold >= W.charge() else Color(1, 1, 1, .8), 5, true)
	# crosshair: four lines that open to where the next round can land, and sit where the barrel points
	var hue := Color(1, .30, .28) if W.on_target else Color(1, 1, 1); var dark := Color(.06, .05, .14, .55)
	if W.current == 0 or world.builder.on: draw_c.draw_circle(c, 4.5, dark); draw_c.draw_circle(c, 2.8, hue)
	else:
		var g := tan(deg_to_rad(W.spread())) / tan(deg_to_rad(p.cam.fov * .5)) * s.y * .5 + 3.0; var x: Vector2 = c + W.cross; var fade: float = (1 - smoothstep(.35, .9, W.aim)) * (1 - smoothstep(.35, .8, W.arms.hold.loose))
		for k in 4: var d := Vector2.RIGHT.rotated(PI / 2 * k); draw_c.draw_line(x + d * (g - 1.5), x + d * (g + 14.5), Color(dark, dark.a * fade), 6); draw_c.draw_line(x + d * g, x + d * (g + 13), Color(hue, fade), 3)
		var up: float = 1 - smoothstep(.35, .8, W.arms.hold.loose) # nothing to aim with while the gun is down or being reloaded
		var dot := Color(1, .22, .18) if W.aim > .5 else hue; draw_c.draw_circle(x, 3.8, Color(dark, .55 * up)); draw_c.draw_circle(x, 2.2, Color(dot, up))
	var cream := Color(.96, .90, .80); var navy := Color(.24, .27, .44); var font: Font = move_l.get_theme_font("font")
	# stamina pill
	var o := Vector2(28, s.y - 96); _pill(Rect2(o + Vector2(24, 8), Vector2(330, 58)), cream); draw_c.draw_circle(o + Vector2(38, 37), 38, cream)
	var hot: bool = p.state == Player.S.DASH and not p._dash_air
	draw_c.draw_circle(o + Vector2(38, 37), 29, Color(.10, .78, .74)); draw_c.draw_colored_polygon([o + Vector2(44, 14), o + Vector2(24, 41), o + Vector2(37, 41), o + Vector2(31, 60), o + Vector2(53, 32), o + Vector2(40, 32)], cream)
	for i in 3:
		var r := Rect2(o + Vector2(82 + i * 87, 18), Vector2(81, 38)); var f := clampf(p.stamina - i, 0, 1); _pill(r, navy)
		if f > .12: _pill(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), Color(1, .86, .35) if hot else (Color(.10, .78, .74) if f > .999 else Color(.38, .55, .72)))
	# health pill
	var ho := o - Vector2(0, 74); _pill(Rect2(ho + Vector2(24, 8), Vector2(330, 58)), cream); draw_c.draw_circle(ho + Vector2(38, 37), 38, cream); var pink := Color(.95, .28, .42)
	draw_c.draw_circle(ho + Vector2(28, 30), 12.5, pink); draw_c.draw_circle(ho + Vector2(48, 30), 12.5, pink); draw_c.draw_colored_polygon([ho + Vector2(17, 36), ho + Vector2(38, 26), ho + Vector2(59, 36), ho + Vector2(38, 60)], pink)
	_pill(Rect2(ho + Vector2(82, 18), Vector2(255, 38)), navy); if p.hp > 0: _pill(Rect2(ho + Vector2(82, 18), Vector2(maxf(38, 255 * p.hp / Player.HP_MAX), 38)), pink)
	var ht := "%d" % ceil(p.hp); draw_c.draw_string(font, ho + Vector2(210 - font.get_string_size(ht, 0, -1, 28).x * .5, 47), ht, 0, -1, 28, Color.WHITE)
	_draw_factory(s, cream, navy)
	# weapon pill
	var wr := Rect2(s.x - 268, s.y - 162, 240, 58); _pill(wr, cream); var wt := "Building" if world.builder.on else "Sword" if W.current == 0 else ("Reloading" if W.reload_t > 0 else "%d / %d" % [W.ammo, Weapons.MAG]); draw_c.draw_string(font, wr.position + Vector2(120 - font.get_string_size(wt, 0, -1, 32).x * .5, 40), wt, 0, -1, 32, navy)
	# speed pill
	var v := "%.0f" % p.velocity.length(); var sq := Rect2(s.x - 188, s.y - 88, 160, 58); _pill(sq, cream); var w := font.get_string_size(v, 0, -1, 38).x
	draw_c.draw_string(font, sq.position + Vector2(64 - w * .5, 43), v, 0, -1, 38, navy); draw_c.draw_string(font, sq.position + Vector2(98, 41), "m/s", 0, -1, 24, Color(.55, .52, .56))
	# arrow to the next ring when it is off screen
	var cam: Camera3D = p.cam; var r: Vector3 = world.course[ring]; var l := cam.global_transform.affine_inverse() * r
	if (ring > 0 or p.global_position.distance_to(r) < 26) and (l.z > -1 or not Rect2(Vector2.ZERO, s).has_point(cam.unproject_position(r))):
		var d := Vector2(l.x, -l.y * .3).normalized(); if d == Vector2.ZERO: d = Vector2.RIGHT
		var q := c + d * 110; var n := d.orthogonal(); draw_c.draw_colored_polygon([q + d * 16, q + n * 10, q - n * 10], Color(.35, 1, .92, .9))

func _pill(r: Rect2, c: Color):
	var sb := StyleBoxFlat.new(); sb.bg_color = c; sb.set_corner_radius_all(int(minf(r.size.y, r.size.x) * .5)); sb.corner_detail = 10; draw_c.draw_style_box(sb, r)

func _quit():
	cfg.save(CFG)
	if world.factory.saving: world.factory.save()
	get_tree().quit()

func _draw_factory(s: Vector2, cream: Color, navy: Color):
	var online: bool = world.net.mode != Net.OFF; var font: Font = move_l.get_theme_font("font")
	var F: Factory = world.factory; var B: Builder = world.builder; var y := 24.0
	# what you are carrying, top right
	for k in Factory.ITEMS:
		var n: int = F.bag.get(k, 0); if n <= 0 or online: continue
		var a := str(n); var nm: String = Factory.ITEMS[k]; var w := font.get_string_size(nm, 0, -1, 22).x + font.get_string_size(a, 0, -1, 24).x + 62; var r := Rect2(s.x - w - 24, y, w, 38); _pill(r, cream); draw_c.draw_circle(r.position + Vector2(20, 19), 11, navy); draw_c.draw_circle(r.position + Vector2(20, 19), 8.5, Factory.TINT[k]); draw_c.draw_string(font, r.position + Vector2(36, 27), nm, 0, -1, 22, Color(.45, .42, .50)); draw_c.draw_string(font, r.position + Vector2(w - 14 - font.get_string_size(a, 0, -1, 24).x, 28), a, 0, -1, 24, navy); y += 44
	var fy := s.y * .5 + 60
	for q in _feed: draw_c.draw_string_outline(font, Vector2(s.x * .5 + 60, fy), q[0], 0, -1, 24, 8, Color(.06, .03, .07, .8 * minf(1, q[1]))); draw_c.draw_string(font, Vector2(s.x * .5 + 60, fy), q[0], 0, -1, 24, Color(1, .97, .90, minf(1, q[1]))); fy += 30
	if online: return
	# card for the machine you are looking at
	if B.looking and F.machines.has(B.looking) and (not B.on or not B.start):
		var t: Array = F.about(B.looking); var W := font.get_string_size(t[0], 0, -1, 30).x
		for l in t[1]: W = maxf(W, font.get_string_size(l, 0, -1, 22).x)
		var r := Rect2(s.x * .5 + 70, s.y * .5 - 60 - t[1].size() * 28, W + 44, 56 + t[1].size() * 28); draw_c.draw_style_box(_card, r); draw_c.draw_string(font, r.position + Vector2(22, 38), t[0], 0, -1, 30, navy); var ly := r.position.y + 66
		for l in t[1]: draw_c.draw_string(font, Vector2(r.position.x + 22, ly), l, 0, -1, 22, Color(.05, .50, .50) if l.begins_with("F ") or l.begins_with("G ") else Color(.36, .33, .44)); ly += 28
	if world.player.global_position.distance_to(Vector3(world.YARD.x, 1, world.YARD.y)) < 34:
		var st := F.next_step()
		if st != "": var w := font.get_string_size(st, 0, -1, 26).x; var r := Rect2(s.x * .5 - w * .5 - 24, 74, w + 48, 46); _pill(r, cream); draw_c.draw_string(font, r.position + Vector2(24, 32), st, 0, -1, 26, navy)
	if not B.on: return
	# build bar
	var n := Builder.SLOTS.size(); var cw := 118.0; var x0 := s.x * .5 - n * cw * .5; var by := s.y - (92.0 if s.x > 1960 else 236.0) # sits above the health bar on narrow screens
	for i in n:
		var k: String = Builder.SLOTS[i]; var r := Rect2(x0 + i * cw + 4, by, cw - 8, 60); var sel := i == B.slot; _pill(r, Color(.10, .78, .74) if sel else cream); var nm: String = Factory.KINDS[k].name if Factory.KINDS.has(k) else Builder.NAMES[k]; var c := Color.WHITE if sel else navy
		draw_c.draw_string(font, r.position + Vector2(cw * .5 - 4 - font.get_string_size(str(i + 1), 0, -1, 16).x * .5, 21), str(i + 1), 0, -1, 16, Color(c, .75)); draw_c.draw_string(font, r.position + Vector2(cw * .5 - 4 - font.get_string_size(nm, 0, -1, 18).x * .5, 44), nm, 0, -1, 18, c)
	var k := B.kind(); var K = Factory.KINDS.get(k); var cost: String = F.cost_text(K.cost) if K else ("1 plate for every 5 m" if k == "belt" else "1 rod for every 5 m"); var line: String = "%s    Costs %s" % [K.does if K else Builder.DOES[k], cost]
	for q in [[line, by - 22, 22, Color(1, .97, .90)], [B.hint, by - 54, 28, Color(.45, 1, .85) if B.good or B.hint.begins_with("Click") or B.hint.begins_with("Now") else Color(1, .55, .50)]]: var w := font.get_string_size(q[0], 0, -1, q[2]).x; draw_c.draw_string_outline(font, Vector2(s.x * .5 - w * .5, q[1]), q[0], 0, -1, q[2], 9, Color(.06, .03, .07, .85)); draw_c.draw_string(font, Vector2(s.x * .5 - w * .5, q[1]), q[0], 0, -1, q[2], q[3])
var _card := _make_card()
func _make_card() -> StyleBoxFlat: var b := StyleBoxFlat.new(); b.bg_color = Color(.96, .90, .80, .96); b.set_corner_radius_all(20); return b
