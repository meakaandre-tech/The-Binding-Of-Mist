extends Node
## Dev only: takes pictures of how the gun is held, through your own eyes and from the left, the right and below, to compare before and after a change.
## Run: godot --fixed-fps 60 --resolution 1280x720 --windowed --path . -- testposes     (needs a window)
## Both guns on both bodies, unless you add "core", "rifle", "male" or "female". Add out=/some/folder to choose where the pictures go,
## and only=ready,aiming (say) for just those poses.
## Every picture is saved, and sheets with all of them side by side: one row for each pose, one column for each view.
var t
var world
var p: Player
const Y := 300.0                 # a bare floor high above the land, so nothing is in the way
const WALL := -30.0
const SIDES := {"left": Vector3(-.85, .05, -.05), "right": Vector3(.85, .05, -.05), "below": Vector3(-.10, -.75, -.30)} # from the gun, in metres: right, up, back
const BELOW_UP := Vector3(-.10, -.45, -.75) # looking up, your own head would be in the way
const CELL := Vector2i(960, 540)
const STEP := .25                # the moment in a stride that walking and sprinting are shown at
var out := "/tmp/poses"
var only: PackedStringArray = []
var _cam := Camera3D.new()
var _word := Label.new()
var _who := ""
var _got := {}                  # what has been taken: pose, then view

func run():
	p = world.player; var W: Weapons = world.weapons; var args := OS.get_cmdline_user_args(); for a in args: if a.begins_with("out="): out = a.substr(4)
	for a in args: if a.begins_with("only="): only = a.substr(5).split(",")
	if DirAccess.make_dir_recursive_absolute(out) != OK: printerr("Can't write to ", out); get_tree().quit(1); return
	_draw(false); world.hud.pause(false); world.hud.visible = false; process_mode = Node.PROCESS_MODE_ALWAYS; for c in world.camps: c.queue_free()
	world.camps = []; world.nature.visible = false; world.town.visible = false; world.env.volumetric_fog_enabled = false; for g in world.grass: g.visible = false
	add_child(_cam); _cam.fov = 42; _cam.near = .02; var layer := CanvasLayer.new(); add_child(layer); layer.add_child(_word); _word.position = Vector2(24, 12); _word.add_theme_font_size_override("font_size", 40); _word.add_theme_constant_override("outline_size", 12); _word.add_theme_color_override("font_outline_color", Color(.06, .03, .07))
	_slab(Vector3(120, 1, 120), Vector3(0, Y - .5, 0)); _slab(Vector3(6, 5, 1), Vector3(0, Y + 2.5, WALL))
	for full in [false, true]:
		if "core" in args and full or "rifle" in args and not full: continue
		for girl in [false, true]:
			if "male" in args and girl or "female" in args and not girl: continue
			_who = "%s_%s" % ["rifle" if full else "core", "female" if girl else "male"]; _got = {}; t.wear(full, girl)
			for outside in [false, true]: world.view.toggle(outside); await _routine(W)
			_sheet("holding"); _sheet("loading"); _sheet("swapping")
	print("Saved to ", out); get_tree().quit()

func _slab(size: Vector3, at: Vector3):
	var b := BoxShape3D.new(); b.size = size; world.body(b, Transform3D(Basis(), at)); var m := BoxMesh.new(); m.size = size; var i := MeshInstance3D.new(); i.mesh = m; var s := StandardMaterial3D.new(); s.albedo_color = Color(.52, .54, .60); s.roughness = 1; i.material_override = s; i.position = at; world.add_child(i)

func _routine(W: Weapons):
	var o := Vector3(0, Y + .05, 30); await t.at(o); W.reload_t = 0; W.ammo = W.st.mag; await t.sec(.8); await _take("ready")
	t.dn("aim"); await t.sec(.7); await _take("aiming"); t.up("aim"); await t.sec(.4)
	t.dn("attack"); await t.sec(.3); await _take("shooting"); t.up("attack"); await t.sec(.5)
	t.dn("fwd"); await t.sec(.9); await _stride(); await _take("walking"); await t.at(o)
	await t.sprint(); await t.sec(1.1); await _stride(); await _take("sprinting"); await t.at(o)
	p.head.rotation.x = 1.5; await t.sec(.7); await _take("looking up"); p.head.rotation.x = -1.5; await t.sec(.7); await _take("looking down"); p.head.rotation.x = 0
	await t.at(Vector3(0, Y + .05, WALL + 2)); t.dn("fwd"); await t.sec(.8); t.up("fwd"); await t.sec(.6); await _take("near a wall"); await t.at(o)
	W.ammo = 0; await t.sec(.5); W.reload(); var S := Guns.CELL_START; var E := Guns.CELL_EACH; var n := W.load_n
	for q in [["letting go", S * .45], ["cell in hand", S + E * .16], ["cell at the hole", S + E * .45], ["cell home", S + E * (Guns.CELL_IN + .02)], ["next cell", S + E * 1.25], ["back to the gun", S + E * n + Guns.CELL_END * .6]]:
		while W.reload_t > 0 and W.loading() < q[1]: await get_tree().process_frame
		await _take("loading " + q[0])
	while W.reload_t > 0: await get_tree().process_frame
	if not world.view.on or not only.is_empty() and not "swapping" in only: return
	W.select(0); await t.sec(1.0); await _swap(W, 1, "gun"); await t.sec(1.0); await _swap(W, 0, "sword"); await t.sec(1.0); W.select(1); await t.sec(1.0)

## Changing weapons, seen from outside: from the moment you press the key until the new one is ready.
func _swap(W: Weapons, to: int, name_: String):
	W.select(to); for i in 12: await t.f(8); await _take("swapping to %s %02d" % [name_, i + 1])

func _stride():
	var q: Puppet = world.own.puppet; var was := q.wheel
	for i in 240:
		await get_tree().process_frame; if fposmod(q.wheel - STEP, 1) < .5 and fposmod(was - STEP, 1) >= .5: return
		was = q.wheel

func _draw(yes: bool): RenderingServer.render_loop_enabled = yes; get_viewport().disable_3d = not yes # only while taking a picture, or it takes forever
## The world stands still while every view of this moment is taken. Through your own eyes the gun is held a little differently, so that is another go.
func _take(pose: String):
	var swap := pose.begins_with("swapping"); if not only.is_empty() and not (pose in only or swap): return
	get_tree().paused = true; var gun: Vector3 = p.global_position + Vector3.UP * 1.2 if swap else world.own._gun.global_position; var turn := Basis(Vector3.UP, p.rotation.y)
	for v in (["left", "right"] if swap else SIDES.keys() if world.view.on else ["eyes"]):
		if v == "eyes": p.cam.make_current()
		else: _cam.global_position = gun + turn * (BELOW_UP if v == "below" and p.head.rotation.x > .7 else SIDES[v] as Vector3 * (2.6 if swap else 1.0)); _cam.look_at(gun, Vector3.UP if v != "below" else turn * Vector3.FORWARD); _cam.make_current()
		_word.text = "%s, %s" % [pose, v]; _draw(true); for i in 3: await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image(); _draw(false); im.convert(Image.FORMAT_RGB8); im.save_jpg("%s/%s_%s_%s.jpg" % [out, _who, pose.replace(" ", "-"), v], .92); im.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
		if not _got.has(pose): _got[pose] = {}
		_got[pose][v] = im
	get_tree().paused = false
func _sheet(title: String):
	var rows := _got.keys().filter(func(k): return (k.get_slice(" ", 0) if k.get_slice(" ", 0) in ["loading", "swapping"] else "holding") == title); if rows.is_empty(): return
	var views: Array = _got[rows[0]].keys()
	var o := Image.create(CELL.x * views.size(), CELL.y * rows.size(), false, Image.FORMAT_RGB8)
	for y in rows.size(): for x in views.size(): o.blit_rect(_got[rows[y]][views[x]], Rect2i(Vector2i.ZERO, CELL), Vector2i(x * CELL.x, y * CELL.y))
	o.save_jpg("%s/sheet_%s_%s.jpg" % [out, _who, title], .9)
