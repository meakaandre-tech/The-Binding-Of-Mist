class_name Inventory extends CanvasLayer
## The screen behind E: your guns, the parts on them, the loose parts in your bag, and what every change would do.
const CREAM := Color(.96, .90, .80)
const NAVY := Color(.17, .20, .36)
const SOFT := Color(.88, .80, .68)
const TEAL := Color(.10, .70, .66)
const ROWS := [["damage", "Damage", "%.0f", 1, 160.0], ["rate", "Shots a second", "%.1f", 1, 16.0], ["dps", "Damage a second", "%.0f", 1, 420.0], ["size", "Bullet size", "%.1f", 0, 5.0], ["mag", "Rounds", "%.0f", 1, 100.0], ["reload", "Reload, seconds", "%.2f", -1, 3.2], ["range", "Range, metres", "%.0f", 1, 100.0], ["spread", "Spread", "%.2f", -1, 5.0], ["steady", "Steadiness", "%.2f", 1, 1.8], ["melee", "Shove damage", "%.0f", 1, 80.0], ["weight", "Weight, kg", "%.1f", -1, 7.0]]
static var _atlas: Texture2D
static var _where: Dictionary
static var _own: Texture2D       # the same for our own guns
static var _own_at: Dictionary
var world
var bag: Bag
var sel := 0                    # the gun being worked on
var slot := ""                  # show only parts for this place
var _dirty := false
var _list: VBoxContainer
var _slots: HBoxContainer
var _grid: HFlowContainer
var _name: Label
var _sub: Label
var _note: Label
var _powers: VBoxContainer
var _head: Label
var _rows := {}
var _use: Button
var _view: SubViewport
var _turn: Node3D
var _model: Node3D
var _cam: Camera3D
var _spin := .6
var _tilt := .16
var _note_t := 0.0

static func icon(p: Dictionary) -> AtlasTexture:
	if _atlas == null: _atlas = load("res://tex/gun_icons.png"); _where = JSON.parse_string(FileAccess.get_file_as_string("res://tex/gun_icons.json"))
	if _own == null: _own = load("res://tex/spark_icons.png"); _own_at = JSON.parse_string(FileAccess.get_file_as_string("res://tex/spark_icons.json"))
	var mine := Guns.spark(p.g); var a := AtlasTexture.new(); a.atlas = _own if mine else _atlas; var q: Array = (_own_at if mine else _where)["%s_%s" % [p.g, p.s]]; a.region = Rect2(q[0] * 128, q[1] * 96, 128, 96); return a
static func box(c: Color, r := 16, edge := Color.TRANSPARENT, w := 0, pad := 10) -> StyleBoxFlat:
	var b := StyleBoxFlat.new(); b.bg_color = c; b.set_corner_radius_all(r); b.border_color = edge; b.set_border_width_all(w); b.set_content_margin_all(pad); return b
func _label(t: String, size: int, c := NAVY) -> Label: var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", c); return l
func _button(t: String, f: Callable, c := TEAL) -> Button:
	var b := Button.new(); b.text = t; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_size_override("font_size", 20); b.custom_minimum_size.y = 42
	for k in [["normal", c], ["hover", c.lightened(.15)], ["pressed", c.darkened(.15)], ["disabled", Color(c, .35)]]: b.add_theme_stylebox_override(k[0], box(k[1], 14))
	for k in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(k, Color.WHITE)
	b.pressed.connect(f); return b
func _panel(c: Color, pad := 14) -> PanelContainer:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", box(c, 22, Color.TRANSPARENT, 0, pad)); return p

func _ready():
	layer = 6; visible = false; process_mode = Node.PROCESS_MODE_ALWAYS; bag = world.weapons.bag
	var dim := ColorRect.new(); dim.color = Color(.06, .07, .16, .62); dim.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(dim)
	var m := MarginContainer.new(); m.set_anchors_preset(Control.PRESET_FULL_RECT); for s in ["left", "right", "top", "bottom"]: m.add_theme_constant_override("margin_" + s, 34)
	add_child(m); var all := VBoxContainer.new(); all.add_theme_constant_override("separation", 14); m.add_child(all); var top := HBoxContainer.new(); top.size_flags_vertical = Control.SIZE_EXPAND_FILL; top.add_theme_constant_override("separation", 14); all.add_child(top)
	# your guns
	var left := _panel(CREAM); left.custom_minimum_size.x = 290; top.add_child(left); var lv := VBoxContainer.new(); lv.add_theme_constant_override("separation", 8); left.add_child(lv); lv.add_child(_label("Guns", 28)); var ls := ScrollContainer.new(); ls.size_flags_vertical = Control.SIZE_EXPAND_FILL; ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; lv.add_child(ls)
	_list = VBoxContainer.new(); _list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _list.add_theme_constant_override("separation", 6); ls.add_child(_list); lv.add_child(_button("Make a random gun", _random, Color(.93, .52, .20)))
	# the gun on the bench
	var mid := _panel(NAVY); mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(mid); var mv := VBoxContainer.new(); mid.add_child(mv); var hr := HBoxContainer.new(); mv.add_child(hr); var nv := VBoxContainer.new(); nv.add_theme_constant_override("separation", -6); nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hr.add_child(nv); _name = _label("", 34, CREAM); _name.clip_text = true; nv.add_child(_name); _sub = _label("", 19, SOFT); nv.add_child(_sub); _powers = VBoxContainer.new(); _powers.add_theme_constant_override("separation", -4); mv.add_child(_powers)
	_use = _button("Use this gun", _wield); _use.size_flags_vertical = Control.SIZE_SHRINK_CENTER; hr.add_child(_use); var ap := _button("Take apart", _apart, Color(.52, .42, .62)); ap.size_flags_vertical = Control.SIZE_SHRINK_CENTER; hr.add_child(ap)
	var vc := SubViewportContainer.new(); vc.stretch = true; vc.size_flags_vertical = Control.SIZE_EXPAND_FILL; vc.custom_minimum_size.y = 120; mv.add_child(vc); vc.gui_input.connect(_drag); vc.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_view = SubViewport.new(); _view.own_world_3d = true; _view.transparent_bg = true; _view.msaa_3d = Viewport.MSAA_4X; _view.render_target_update_mode = SubViewport.UPDATE_DISABLED; vc.add_child(_view); _cam = Camera3D.new(); _cam.fov = 28; _cam.near = .02; _view.add_child(_cam); _turn = Node3D.new(); _view.add_child(_turn)
	for q in [[Vector3(-40, 35, 0), 1.5, Color(1, .93, .82)], [Vector3(-10, -140, 0), .7, Color(.6, .75, 1)]]: var d := DirectionalLight3D.new(); d.rotation_degrees = q[0]; d.light_energy = q[1]; d.light_color = q[2]; _view.add_child(d)
	var we := WorldEnvironment.new(); var en := Environment.new(); en.background_mode = Environment.BG_COLOR; en.background_color = Color(0, 0, 0, 0); en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; en.ambient_light_color = Color(.75, .78, 1); en.ambient_light_energy = .7; we.environment = en; _view.add_child(we)
	_slots = HBoxContainer.new(); _slots.add_theme_constant_override("separation", 8); mv.add_child(_slots)
	# what it does
	var right := _panel(CREAM); right.custom_minimum_size.x = 330; top.add_child(right); var rv := VBoxContainer.new(); rv.add_theme_constant_override("separation", 3); right.add_child(rv); rv.add_child(_label("Stats", 28))
	for q in ROWS:
		var h := HBoxContainer.new(); rv.add_child(h); var a := _label(q[1], 18, Color(.36, .33, .44)); a.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(a); var v := _label("", 20); h.add_child(v); var ch := _label("", 18); ch.custom_minimum_size.x = 62; ch.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; h.add_child(ch)
		var bar := ProgressBar.new(); bar.show_percentage = false; bar.custom_minimum_size.y = 7; bar.max_value = q[4]; bar.step = .001; bar.add_theme_stylebox_override("background", box(SOFT, 4, Color.TRANSPARENT, 0, 0)); bar.add_theme_stylebox_override("fill", box(TEAL, 4, Color.TRANSPARENT, 0, 0)); rv.add_child(bar); _rows[q[0]] = [v, ch, bar]
	# loose parts
	var low := _panel(CREAM); low.custom_minimum_size.y = 250; all.add_child(low); var bv := VBoxContainer.new(); low.add_child(bv); var bh := HBoxContainer.new(); bv.add_child(bh); _head = _label("", 24); _head.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bh.add_child(_head); _note = _label("", 20, Color(.80, .25, .20)); bh.add_child(_note)
	var bs := ScrollContainer.new(); bs.size_flags_vertical = Control.SIZE_EXPAND_FILL; bs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; bv.add_child(bs); _grid = HFlowContainer.new(); _grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _grid.add_theme_constant_override("h_separation", 8); _grid.add_theme_constant_override("v_separation", 8); bs.add_child(_grid)

func _process(dt):
	if Input.is_action_just_pressed("bag") and not world.hud.menu.visible:
		if visible: close()
		elif not world.player.dead: open()
	if not visible: return
	if world.player.dead: close(); return
	_note_t -= dt; _note.visible = _note_t > 0
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): _spin += dt * .25
	_turn.rotation = Vector3(_tilt, _spin, 0)
func open():
	sel = bag.using; slot = ""; _dirty = false; visible = true; Inp.on = false; world.hud.draw_c.visible = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; _view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; world.sfx.play("cloth", .5); refresh()
func close():
	visible = false; Inp.on = true; world.hud.draw_c.visible = true; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; _view.render_target_update_mode = SubViewport.UPDATE_DISABLED; world.sfx.play("cloth", .4)
	if _dirty: world.weapons.wear()
func say(s: String): _note.text = s; _note_t = 3.5; if s != "": world.sfx.play("cloth", .3, .7)
func _drag(e): if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT: _spin += e.relative.x * .01; _tilt = clampf(_tilt + e.relative.y * .008, -.9, .9)

func gun() -> Dictionary: return bag.guns[sel]
func refresh():
	sel = clampi(sel, 0, bag.guns.size() - 1); _use.text = "In your hands" if sel == bag.using else "Use this gun"; _use.disabled = sel == bag.using
	for c in _list.get_children(): c.queue_free()
	for i in bag.guns.size():
		var g: Dictionary = bag.guns[i]; var s := Guns.stats(g); var col: Color = Guns.TINT[Guns.grade(g)]; var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.clip_text = true; b.text = "%s%s\n%s, %.0f a second" % ["» " if i == bag.using else "", g.n, s.kind, s.dps]; b.add_theme_font_size_override("font_size", 18); b.add_theme_constant_override("line_spacing", -6)
		for k in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(k, NAVY)
		for k in [["normal", SOFT], ["hover", SOFT.lightened(.3)], ["pressed", SOFT]]: b.add_theme_stylebox_override(k[0], box(k[1] if i != sel else Color.WHITE, 12, col, 4))
		b.pressed.connect(func(): sel = i; refresh()); _list.add_child(b)
	var G := gun(); var q := Guns.grade(G); _name.text = G.n; _name.add_theme_color_override("font_color", (Guns.TINT[q] as Color).lightened(.35)); _sub.text = "%s %s" % [Guns.QUALITY[q], Guns.stats(G).kind]
	for c in _powers.get_children(): c.queue_free()
	if Guns.MODE.has(G.p.Chamber.g): # a core that does its own thing comes first
		var M: Dictionary = Guns.MODE[G.p.Chamber.g]; var mh := HBoxContainer.new(); mh.add_theme_constant_override("separation", 10); _powers.add_child(mh); mh.add_child(_label(M.n, 18, Color.WHITE)); var md := _label(M.d, 17, SOFT); md.clip_text = true; md.size_flags_horizontal = Control.SIZE_EXPAND_FILL; mh.add_child(md)
	for s in Guns.SLOTS: # what it does, in the colour of each effect
		var p: Dictionary = G.p.get(s, {}); if p.is_empty() or p.x == "": continue
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); _powers.add_child(h); h.add_child(_label(Guns.FX[p.x].n, 18, (Guns.FX[p.x].c as Color).lightened(.25))); var d := _label(Guns.tells(p), 17, SOFT); d.clip_text = true; d.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(d)
	for c in _slots.get_children(): c.queue_free()
	for s in Guns.SLOTS: _slots.add_child(_card(G.p.get(s, {}), s, true))
	for c in _grid.get_children(): c.queue_free()
	var show_ := bag.parts.filter(func(p): return slot == "" or p.s == slot); show_.sort_custom(func(a, b): return Guns.lift(a) + Guns.SLOTS.find(a.s) * -9 > Guns.lift(b) + Guns.SLOTS.find(b.s) * -9)
	if slot != "": show_ = show_.filter(func(p): return Guns.spark(p.g) == Guns.spark(G.p.Chamber.g)) # only what really fits
	for p in show_: _grid.add_child(_card(p, p.s, false))
	_head.text = "Loose parts  %d of %d" % [bag.parts.size(), Bag.ROOM] if slot == "" else "%ss that would fit  %d" % [Guns.TITLE[slot], show_.size()]
	if show_.is_empty(): _grid.add_child(_label("Nothing here yet. Skeletons drop parts, camps leave whole guns, and you can take guns apart.", 20, Color(.45, .42, .50)))
	numbers(); _show_model(G)
func _show_model(G: Dictionary):
	if DisplayServer.get_name() == "headless": return
	if _model: _model.queue_free()
	_model = Gear.gun(world, false, Guns.look(G)); _turn.add_child(_model); var a := AABB(); for i in _model.get_children(): var b: AABB = i.transform * i.mesh.get_aabb(); a = b if a.size == Vector3.ZERO else a.merge(b)
	_model.position = -a.get_center(); _cam.position = Vector3(0, 0, maxf(a.size.z * .5, .26) * 2.75 + .1)
## A part as a button: its picture, its name, and the colour of its quality around it.
func _card(p: Dictionary, s: String, fitted: bool) -> Button:
	var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(132, 104) if not fitted else Vector2(92, 108); if fitted: b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col: Color = Guns.TINT[p.q] if not p.is_empty() else Color(.5, .5, .62); var fill := SOFT if not p.is_empty() else Color(.26, .29, .46); if fitted and slot == s: fill = Color.WHITE
	for k in [["normal", fill], ["hover", fill.lightened(.35)], ["pressed", fill]]: b.add_theme_stylebox_override(k[0], box(k[1], 12, col, 4, 4))
	var fused: bool = s == "Barrel" and fitted and gun().p.Chamber.g in Guns.FUSED or s == "Grip" and fitted and Guns.spark(gun().p.Chamber.g)
	if not p.is_empty(): var t := TextureRect.new(); t.texture = icon(p); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(t); t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8); t.offset_bottom = -38
	var l := _label(Guns.TITLE[s] if p.is_empty() else Guns.LINE[p.g] + " " + (Guns.TITLE[s] as String).to_lower(), 13, NAVY if not p.is_empty() or slot == s and fitted else CREAM); if fused: l.text = "Built in"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; l.clip_text = true; b.add_child(l); l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 5)
	if not p.is_empty(): # under the name: its effect, in a dark version of its colour
		l.offset_top -= 15; l.offset_bottom -= 15; var e := _label(Guns.FX[p.x].n if p.x != "" else (Guns.MODE[p.g].n if s == "Chamber" and Guns.MODE.has(p.g) else Guns.QUALITY[p.q]), 13, (Guns.FX[p.x].c as Color).darkened(.45) if p.x != "" else Color(.45, .42, .50)); e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; e.mouse_filter = Control.MOUSE_FILTER_IGNORE; e.clip_text = true; b.add_child(e); e.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 5)
		b.tooltip_text = Guns.part_name(p) + ("\n%s: %s" % [Guns.MODE[p.g].n, Guns.MODE[p.g].d] if s == "Chamber" and Guns.MODE.has(p.g) else "") + ("\n%s: %s" % [Guns.FX[p.x].n, Guns.tells(p)] if p.x != "" else "") + ("\nHolds a second magazine" if s == "Stock" and p.g in Guns.FED else "") + ("\nClick to see parts that fit here" + ("\nRight click to take it off" if s in ["Stock", "Sight"] else "") if fitted else "\nClick to put it on this gun\nRight click to throw it away")
	if fitted: b.pressed.connect(func(): slot = "" if slot == s else s; refresh())
	else:
		b.pressed.connect(func(): put(p)); b.mouse_entered.connect(func(): numbers(p)); b.mouse_exited.connect(func(): numbers())
	b.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT: (off if fitted else toss).call(s if fitted else p)); return b
## The numbers of this gun, and what they would become with another part.
func numbers(p := {}):
	var a := Guns.stats(gun()); var b := {}
	if not p.is_empty() and Guns.spark(p.g) == Guns.spark(gun().p.Chamber.g) and not (p.s == "Barrel" and gun().p.Chamber.g in Guns.FUSED): var g := {"n": "", "p": gun().p.duplicate()}; g.p[p.s] = p; b = Guns.stats(g)
	for q in ROWS:
		var r: Array = _rows[q[0]]; r[0].text = q[2] % a[q[0]] + (" x%d" % a.pellets if q[0] == "damage" and a.pellets > 1 else ""); r[2].value = minf(a[q[0]], q[4]); r[1].text = ""; if b.is_empty(): continue
		var d: float = b[q[0]] - a[q[0]]; if absf(d) < .006: continue
		r[1].text = "%+.1f" % d if absf(d) >= .1 else "%+.2f" % d; r[1].add_theme_color_override("font_color", Color(.45, .42, .50) if q[3] == 0 else (Color(.10, .56, .30) if d * q[3] > 0 else Color(.80, .22, .20)))
func put(p: Dictionary):
	var e := bag.fit(gun(), p); if e != "": say(e); return
	world.sfx.play("magin", .6); _dirty = _dirty or sel == bag.using; refresh()
func off(s: String):
	var e := bag.take_off(gun(), s); if e != "": say(e); return
	world.sfx.play("magout", .6); _dirty = _dirty or sel == bag.using; refresh()
func toss(p: Dictionary): bag.drop(p); refresh()
func _random():
	var g := Guns.random_gun(bag.r); if not bag.add_gun(g): say("You can carry %d guns. Take one apart first" % Bag.GUNS); return
	sel = bag.guns.size() - 1; world.sfx.play("rack", .7); refresh()
func _wield(): bag.using = sel; bag.save(); _dirty = true; world.sfx.play("rack", .7); refresh()
func _apart():
	var was := sel == bag.using; var e := bag.apart(sel); if e != "": say(e); return
	_dirty = _dirty or was; world.sfx.play("magout", .7); refresh()
