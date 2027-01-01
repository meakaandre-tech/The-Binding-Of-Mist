class_name Inventory extends CanvasLayer
## The screen behind E. In the middle the gun in your hands, pulled apart. Click a part of it, or the dark shape of one that's missing, and everything
## you have for that place is along the top. Your other guns are at the bottom right.
const SIZE := Vector2(1600, 900)
const BENCH := Rect2(300, 206, 836, 456)  # the gun
const SIDE := Rect2(1148, 206, 314, 456)  # its numbers
const EDGE := Color(.42, .43, .44)
const FAINT := Color(.72, .73, .74)
const GREEN := Color(.25, .86, .62)
const RED := Color(.95, .36, .32)
const DARK := Color(.02, .02, .03, .48)
const CARD := 112.0
const SMALL := 64.0
# name in the stats, what it's called, how it's written, 1 if more is better and -1 if less is, and where the bar is full
const ROWS := [["damage", "Damage", "%.0f", 1, 120.0], ["weight", "Weight", "%.1f", -1, 7.0], ["reload", "Reload time", "%.1f", -1, 4.0], ["rate", "Fire rate", "%.1f", 1, 14.0], ["mag", "Shots", "%.0f", 1, 60.0], ["range", "Range", "%.0f", 1, 100.0], ["spread", "Spread", "%.2f", -1, 3.0], ["steady", "Steadiness", "%.2f", 1, 1.8], ["melee", "Shove damage", "%.0f", 1, 80.0]]
# the gun on the bench: how far every part is pulled out, in metres
const PULL := {"Barrel": Vector3(0, 0, -.075), "Foregrip": Vector3(0, -.035, -.075), "Stock": Vector3(0, 0, .075), "Sight": Vector3(0, .045, 0)}
const MIDDLE := Vector3(0, .0, -.03)
const WIDE := 1.04              # metres from one side of the bench to the other
static var _atlas: Texture2D
static var _where: Dictionary
var world
var bag: Bag
var slot := "Chamber"           # the place you are choosing a part for
var _over := ""                 # the place under the mouse
var _dirty := false
var _root: Control
var _row: HBoxContainer
var _guns: HBoxContainer
var _name: Label
var _bars: Control
var _tell: RichTextLabel
var _note: Label
var _note_t := 0.0
var _now := {}                  # the numbers shown, and what they would become
var _then := {}
var _view: SubViewport
var _mask: SubViewport          # only the chosen part, for the line round it
var _cam: Camera3D
var _cam2: Camera3D
var _turn: Node3D
var _model: Node3D
var _top: Control               # names over the gun, and the mouse on it
var _out := 0.0                 # 1 when it is all the way apart
var _swing := Vector2.ZERO      # turned by dragging. It swings back when you let go
var _held := Vector2.INF
var _white: ShaderMaterial

static func icon(p: Dictionary) -> AtlasTexture:
	if _atlas == null: _atlas = load("res://tex/spark_icons.png"); _where = JSON.parse_string(FileAccess.get_file_as_string("res://tex/spark_icons.json"))
	var a := AtlasTexture.new(); a.atlas = _atlas; var q: Array = _where["%s_%s" % [p.g, p.s]]; a.region = Rect2(q[0] * 128, q[1] * 96, 128, 96); return a
static func box(c: Color, edge := EDGE, w := 1) -> StyleBoxFlat: var b := StyleBoxFlat.new(); b.bg_color = c; b.border_color = edge; b.set_border_width_all(w); b.set_content_margin_all(4); return b
func _label(t: String, size: int, r: Rect2, to: Control, c := Color.WHITE, al := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", c); l.horizontal_alignment = al; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.clip_text = true; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; to.add_child(l); l.position = r.position; l.size = r.size; return l
func _frame(r: Rect2, c := DARK, w := 2) -> Panel: var p := Panel.new(); p.add_theme_stylebox_override("panel", box(c, EDGE, w)); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.add_child(p); p.position = r.position; p.size = r.size; return p
func _line(y: float, a: float, b: float): var l := ColorRect.new(); l.color = EDGE; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.add_child(l); l.position = Vector2(a, y); l.size = Vector2(b - a, 1)
## A square you can click. mark: it is the one in use
func _square(size: float, mark: bool, edge := EDGE) -> Button:
	var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(size, size); var c := Color(.04, .26, .17, .62) if mark else DARK; var e := GREEN if mark else Color(edge, .6)
	for k in [["normal", c, e], ["hover", c.lightened(.16), GREEN if mark else Color.WHITE], ["pressed", c, e], ["disabled", Color(0, 0, 0, .25), Color(EDGE, .45)]]: b.add_theme_stylebox_override(k[0], box(k[1], k[2], 2 if mark else 1))
	return b
func _picture(p: Dictionary, r: Rect2, to: Control): var t := TextureRect.new(); t.texture = icon(p); t.material = _white; t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; to.add_child(t); t.position = r.position; t.size = r.size

func _ready():
	layer = 6; visible = false; process_mode = Node.PROCESS_MODE_ALWAYS; bag = world.weapons.bag; _white = world.sh("stencil")
	var dim := ColorRect.new(); dim.material = world.sh("blur"); dim.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(dim)
	_root = Control.new(); _root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_root); _root.size = SIZE
	# along the top: what fits in the chosen place
	var sc := ScrollContainer.new(); sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; _root.add_child(sc); sc.position = Vector2(80, 40); sc.size = Vector2(1382, CARD + 12); _row = HBoxContainer.new(); _row.add_theme_constant_override("separation", 9); sc.add_child(_row)
	# the bench
	_name = _label("", 27, Rect2(BENCH.position.x, 166, BENCH.size.x, 34), _root); _line(201, BENCH.position.x, BENCH.end.x); _frame(BENCH)
	_view = SubViewport.new(); _view.own_world_3d = true; _view.transparent_bg = true; _view.msaa_3d = Viewport.MSAA_4X; _view.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(_view); _turn = Node3D.new(); _view.add_child(_turn)
	for q in [[Vector3(-38, -60, 0), 1.35, Color(1, .96, .90)], [Vector3(-12, -150, 0), .6, Color(.6, .78, 1)], [Vector3(35, 60, 0), .5, Color(.55, .75, .9)]]: var d := DirectionalLight3D.new(); d.rotation_degrees = q[0]; d.light_energy = q[1]; d.light_color = q[2]; _view.add_child(d)
	var we := WorldEnvironment.new(); var en := Environment.new(); en.background_mode = Environment.BG_COLOR; en.background_color = Color(0, 0, 0, 0); en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; en.ambient_light_color = Color(.80, .84, .95); en.ambient_light_energy = .55; we.environment = en; _view.add_child(we)
	_mask = SubViewport.new(); _mask.transparent_bg = true; _mask.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(_mask); _mask.world_3d = _view.find_world_3d(); _cam = _eye(_view, 1); _cam2 = _eye(_mask, 2)
	for v in [_view, _mask]: var t := TextureRect.new(); t.texture = v.get_texture(); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR; _root.add_child(t); t.position = BENCH.position; t.size = BENCH.size; if v == _mask: t.material = world.sh("outline")
	_top = Control.new(); _root.add_child(_top); _top.position = BENCH.position; _top.size = BENCH.size; _top.draw.connect(_draw_top); _top.gui_input.connect(_mouse); _top.mouse_exited.connect(func(): _over = "")
	# its numbers
	_frame(SIDE, DARK, 1); _bars = Control.new(); _bars.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.add_child(_bars); _bars.position = SIDE.position; _bars.size = Vector2(SIDE.size.x, 24.0 * ROWS.size() + 24); _bars.draw.connect(_draw_bars)
	_tell = RichTextLabel.new(); _tell.bbcode_enabled = true; _tell.mouse_filter = Control.MOUSE_FILTER_IGNORE; _tell.scroll_active = false; _tell.add_theme_font_size_override("normal_font_size", 16); _tell.add_theme_color_override("default_color", FAINT); _root.add_child(_tell); _tell.position = SIDE.position + Vector2(18, _bars.size.y + 4); _tell.size = Vector2(SIDE.size.x - 36, SIDE.size.y - _bars.size.y - 12)
	# under it
	var x := BENCH.position.x
	for q in [["Take apart", _apart], ["Random gun", _random]]:
		var b := Button.new(); b.text = q[0]; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_size_override("font_size", 16); b.pressed.connect(q[1]); _root.add_child(b); b.position = Vector2(x, 672); b.size = Vector2(120, 34); x += 130
		for k in [["normal", DARK, EDGE], ["hover", Color(.2, .2, .22, .7), Color.WHITE], ["pressed", DARK, EDGE]]: b.add_theme_stylebox_override(k[0], box(k[1], k[2]))
	_note = _label("", 18, Rect2(x + 10, 672, BENCH.end.x - x - 10, 34), _root, RED, HORIZONTAL_ALIGNMENT_LEFT)
	_label("Your guns", 24, Rect2(SIDE.end.x - 300, 724, 300, 32), _root, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT); _line(758, SIDE.end.x - Bag.GUNS * (SMALL + 8) + 8, SIDE.end.x)
	_guns = HBoxContainer.new(); _guns.add_theme_constant_override("separation", 8); _root.add_child(_guns); _guns.position = Vector2(SIDE.end.x - Bag.GUNS * (SMALL + 8) + 8, 766)
## A camera that looks at the left side of the gun, muzzle to the left.
func _eye(v: SubViewport, what: int) -> Camera3D: var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = WIDE * BENCH.size.y / BENCH.size.x; c.near = .05; c.far = 6; c.cull_mask = what; v.add_child(c); c.transform = Transform3D(Basis(Vector3.UP, -PI / 2), MIDDLE + Vector3(-3, 0, 0)); return c

func _process(dt):
	if Input.is_action_just_pressed("bag") and not world.hud.menu.visible:
		if visible: close()
		elif not world.player.dead: open()
	if not visible: return
	if world.player.dead: close(); return
	_root.position = (_root.get_viewport_rect().size - SIZE) * .5; _note_t -= dt; _note.visible = _note_t > 0; _out = move_toward(_out, 1, dt * 3.2)
	if not _held.is_finite(): _swing *= exp(-7 * dt)
	_turn.rotation = Vector3(0, _swing.x, _swing.y); _pull(); _top.queue_redraw()
func open():
	_dirty = false; visible = true; Inp.on = false; world.hud.draw_c.visible = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; world.sfx.play("cloth", .5); _out = 0; _swing = Vector2.ZERO; _held = Vector2.INF
	var k := _root.get_viewport().get_final_transform().get_scale().y; for v in [_view, _mask]: v.size = Vector2i(BENCH.size * clampf(k, .5, 3)); v.render_target_update_mode = SubViewport.UPDATE_ALWAYS # as sharp as your screen
	refresh()
func close():
	visible = false; Inp.on = true; world.hud.draw_c.visible = true; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; for v in [_view, _mask]: v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	world.sfx.play("cloth", .4); if _dirty: world.weapons.wear()
func say(s: String): _note.text = s; _note_t = 3.5; world.sfx.play("cloth", .3, .7)

func refresh():
	var G := bag.gun(); _name.text = G.n; _name.add_theme_color_override("font_color", (Guns.TINT[Guns.grade(G)] as Color).lightened(.55)); for c in _row.get_children() + _guns.get_children(): c.queue_free()
	if G.p.has(slot): _row.add_child(_card(G.p[slot], true))
	var loose := _loose(slot); loose.sort_custom(func(a, b): return Guns.lift(a) > Guns.lift(b)); for p in loose: _row.add_child(_card(p, false))
	if _row.get_children().all(func(c): return c.is_queued_for_deletion()): var l := Label.new(); l.text = "You have no %s yet. Skeletons drop them, and every camp leaves a whole gun." % (Guns.TITLE[slot] as String).to_lower(); l.add_theme_font_size_override("font_size", 20); l.add_theme_color_override("font_color", FAINT); l.custom_minimum_size.y = CARD; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; _row.add_child(l)
	for i in Bag.GUNS:
		var has := i < bag.guns.size(); var g: Dictionary = bag.guns[i] if has else {}; var b := _square(SMALL, has and i == bag.using, Guns.TINT[Guns.grade(g)] if has else EDGE); b.disabled = not has; _guns.add_child(b); if not has: continue
		_picture(g.p.Chamber, Rect2(6, 6, SMALL - 12, SMALL - 12), b); b.tooltip_text = "%s\n%s" % [g.n, ", ".join(g.p.keys().map(func(s): return Guns.TITLE[s]))]; b.pressed.connect(func(): use(i))
	numbers(); _show_model(G)
func _loose(s: String) -> Array: return bag.parts.filter(func(p): return p.s == s)
## A part you could put on, or the one that's on.
func _card(p: Dictionary, on: bool) -> Button:
	var b := _square(CARD, on, Guns.TINT[p.q]); var full := Rect2(4, 0, CARD - 8, 0); _label("%s %s" % [Guns.SPARK[p.g].line, (Guns.TITLE[p.s] as String).to_lower()], 16, Rect2(full.position + Vector2(0, 5), Vector2(full.size.x, 22)), b); _picture(p, Rect2(8, 24, CARD - 16, 44), b)
	if p.x != "": _label(Guns.FX[p.x].n, 13, Rect2(full.position + Vector2(0, 64), Vector2(full.size.x, 18)), b, (Guns.FX[p.x].c as Color).lightened(.35))
	_label("equipped" if on else Guns.QUALITY[p.q], 17, Rect2(full.position + Vector2(0, 83), Vector2(full.size.x, 24)), b, Color.WHITE if on else (Guns.TINT[p.q] as Color).lightened(.35))
	b.mouse_entered.connect(func(): numbers(p, not on)); b.mouse_exited.connect(func(): numbers()); b.pressed.connect(func(): off(p.s) if on else put(p))
	b.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and not on: toss(p)); return b

# ---- the gun on the bench
func _show_model(G: Dictionary):
	if DisplayServer.get_name() == "headless": return
	if _model: _model.queue_free()
	_model = Gear.gun(world, false, Guns.look(G)); _turn.add_child(_model); _model.position = -MIDDLE; _turn.position = MIDDLE
	for s in Guns.SLOTS: # the shape of what is missing
		if G.p.has(s): continue
		var i := MeshInstance3D.new(); i.name = s; i.mesh = Gear.mesh_of(Guns.pool(s)[0], s); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(.012, .013, .016); i.material_override = m; _model.add_child(i)
	for i in _model.get_children(): i.set_meta("home", i.position); i.set_meta("slot", _place(i.name)); i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pull()
static func _place(n: String) -> String: return n if n in Guns.SLOTS else "Chamber"
func _pull():
	if _model == null: return
	var u := 1 - pow(1 - _out, 3)
	for i in _model.get_children(): i.position = (i.get_meta("home") as Vector3) + PULL.get(String(i.name), Vector3.ZERO) * u; i.layers = 3 if i.get_meta("slot") == slot else 1
## Where every place is on the bench.
func _rects() -> Dictionary:
	var o := {}; if _model == null: return o
	var k := BENCH.size.y / _view.size.y
	for i in _model.get_children():
		if not i.visible or String(i.name).begins_with("Cell") or String(i.name).begins_with("Light"): continue
		var b: AABB = i.mesh.get_aabb(); for c in 8: var q := _cam.unproject_position(i.global_transform * b.get_endpoint(c)) * k; var s: String = i.get_meta("slot"); o[s] = (o[s] as Rect2).expand(q) if o.has(s) else Rect2(q, Vector2.ZERO)
	return o
func _at(p: Vector2) -> String:
	if _model == null: return ""
	# the part itself under the mouse, or else whatever is close by
	var k := _view.size.y / BENCH.size.y; var from := _cam.project_ray_origin(p * k); var way := _cam.project_ray_normal(p * k); var near := INF; var hit := ""
	for i in _model.get_children():
		if not i.visible: continue
		var inv: Transform3D = i.global_transform.affine_inverse(); var q: Dictionary = (i.mesh as Mesh).generate_triangle_mesh().intersect_ray(inv * from, inv.basis * way); if q.is_empty(): continue
		var d := from.distance_to(i.global_transform * (q.position as Vector3)); if d < near: near = d; hit = i.get_meta("slot")
	if hit != "": return hit
	var R := _rects(); for s in ["Sight", "Foregrip", "Barrel", "Stock", "Chamber"]: if R.has(s) and (R[s] as Rect2).grow(8).has_point(p): return s
	return ""
func _mouse(e):
	if e is InputEventMouseMotion:
		_over = _at(e.position); _top.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _over != "" else Control.CURSOR_ARROW
		if _held.is_finite(): _swing += Vector2(e.relative.x * .008, e.relative.y * .005); _swing = Vector2(clampf(_swing.x, -1.3, 1.3), clampf(_swing.y, -.6, .6))
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT and e.pressed: _held = e.position
		elif e.button_index == MOUSE_BUTTON_LEFT: var still: bool = _held.is_finite() and _held.distance_to(e.position) < 6; _held = Vector2.INF; if still: pick(_at(e.position))
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed: var s := _at(e.position); if s != "" and bag.gun().p.has(s): off(s)
func pick(s: String): if s != "": slot = s; world.sfx.play("cloth", .3, 1.2); refresh()
func _draw_top():
	var f := _name.get_theme_font("font"); var R := _rects(); var put_ := func(t: String, at: Vector2, size: int, c: Color): _top.draw_string(f, at - Vector2(f.get_string_size(t, 0, -1, size).x * .5, 0), t, 0, -1, size, Color(c, c.a * _out))
	for s in R:
		var r: Rect2 = R[s]; var has: bool = bag.gun().p.has(s); var n := _loose(s).size(); var above: bool = s in ["Sight", "Barrel"]; var at := Vector2(r.get_center().x, r.position.y - 14 if above else r.end.y + 24)
		if not has or s == _over or s == slot: put_.call(Guns.TITLE[s], at, 17, Color.WHITE if s == slot or s == _over else Color(.60, .61, .63))
		if n > 0: put_.call("%d in your bag" % n, at + Vector2(0, -18 if above else 18), 14, GREEN)
	put_.call("Click a part to change it, right click to take it off, drag to turn", Vector2(BENCH.size.x * .5, BENCH.size.y - 12), 14, Color(.55, .56, .58))

# ---- its numbers
## what: the part to tell about. change: also show what the gun would become with it
func numbers(what := {}, change := false):
	var G := bag.gun(); _now = Guns.stats(G); _then = {}; var t := ""
	if change: var g := {"n": "", "p": G.p.duplicate()}; g.p[what.s] = what; _then = Guns.stats(g)
	var line := func(p: Dictionary) -> String: return "[color=#%s]%s[/color]  %s\n" % [(Guns.FX[p.x].c as Color).lightened(.35).to_html(false), Guns.FX[p.x].n, Guns.tells(p)]
	if not what.is_empty(): t = "[color=#%s]%s[/color]\n" % [(Guns.TINT[what.q] as Color).lightened(.35).to_html(false), Guns.part_name(what)] + (line.call(what) if what.x != "" else "") + ("Click to put it on, right click to throw it away" if change else "" if what.s == "Chamber" else "Click to take it off")
	else: for s in Guns.SLOTS: if G.p.has(s) and G.p[s].x != "": t += line.call(G.p[s])
	_tell.text = t; _bars.queue_redraw()
func _draw_bars():
	if _now.is_empty(): return
	var f := _name.get_theme_font("font"); var y := 30.0
	for q in ROWS:
		var a: float = _now[q[0]]; var b: float = _then.get(q[0], a); var new_ := absf(b - a) > .004; var c := Color.WHITE if not new_ else GREEN if (b - a) * q[3] > 0 else RED; var u := clampf(a / q[4], 0, 1) * 130; var v := clampf(b / q[4], 0, 1) * 130
		_bars.draw_string(f, Vector2(0, y), q[1], HORIZONTAL_ALIGNMENT_RIGHT, 112, 16, Color(.90, .90, .90)); _bars.draw_rect(Rect2(122, y - 12, 130, 13), Color(1, 1, 1, .24)); _bars.draw_rect(Rect2(122, y - 12, minf(u, v), 13), Color.WHITE)
		if new_: _bars.draw_rect(Rect2(122 + minf(u, v), y - 12, absf(u - v), 13), c)
		_bars.draw_string(f, Vector2(260, y), q[2] % b + ("x%d" % _now.pellets if q[0] == "damage" and _now.pellets > 1 else ""), 0, -1, 16, c); y += 24

# ---- changing things
func put(p: Dictionary): var e := bag.fit(bag.gun(), p); _done(e, "magin")
func off(s: String): _done(bag.take_off(bag.gun(), s), "magout")
func toss(p: Dictionary): bag.drop(p); _done("", "cloth")
func use(i: int): if i != bag.using: bag.using = i; bag.save(); _out = 0; _done("", "rack")
func _random():
	if bag.add_gun(Guns.random_gun(bag.r)): use(bag.guns.size() - 1)
	else: say("You can carry %d guns. Take one apart first" % Bag.GUNS)
func _apart():
	var e := bag.apart(bag.using); if e == "": _out = 0
	_done(e, "magout")
func _done(wrong: String, sound: String):
	if wrong != "": say(wrong); return
	_dirty = true; world.sfx.play(sound, .6); refresh()
