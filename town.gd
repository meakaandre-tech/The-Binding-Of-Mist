class_name Town extends Node3D
## The first town. Houses are put together from Quaternius's Medieval Village MegaKit by art/town.py.
const AT := Vector2(-32, 44)     # the middle of the square
const FLAT := 21.0               # level ground this far out
# kind, place in the square, turn in degrees, and the solid part: width, wall height, length, roof height
const HOUSES := [["Inn", Vector2(0, -14), 0, [8.0, 6.0, 12.0, 5.6]], ["House", Vector2(-13.5, -1), 90, [6.0, 6.0, 8.0, 4.4]], ["Cottage", Vector2(12.5, -2.5), -90, [6.0, 3.0, 6.0, 4.4]], ["Tower", Vector2(11, 11), 200, [4.0, 9.0, 4.0, 6.4]]]
const PROPS := [["Stall", Vector2(-4, 10.5), 180], ["Wagon", Vector2(-10.5, 9), 35], ["Crate", Vector2(6.2, -7.2), 12], ["Crate", Vector2(7.2, -6.3), 48], ["Crate", Vector2(-8.3, -7.6), 80], ["Fence", Vector2(4.5, 17), 0], ["Fence", Vector2(2.4, 17), 0], ["Fence", Vector2(-2.6, 17.3), -4], ["Fence", Vector2(-4.7, 17.5), -4], ["Fence", Vector2(-17.8, 7.5), 80], ["Fence", Vector2(-17.4, 9.6), 80]]
var world
var _mats := {}
static func footprints() -> Array:
	var o := []
	for h in HOUSES: var s: Array = h[3]; var turned: bool = absi(h[2]) == 90; var w: float = s[2] if turned else s[0]; var l: float = s[0] if turned else s[2]; o.append(Rect2(AT + h[1] - Vector2(w, l) * .5, Vector2(w, l)).grow(.15))
	return o
func mat(n: String) -> Material:
	if _mats.has(n): return _mats[n]
	var m: Material; var k: String = {"MI_WoodTrim": "woodtrim", "MI_WoodTrim_Wear": "woodtrim", "MI_Plaster": "plaster", "MI_UnevenBrick": "unevenbrick", "MI_RoundTiles": "roundtiles", "MI_RockTrim": "rocktrim", "MI_Brick": "brick"}.get(n, "")
	if n == "MI_Vine": m = world.sh("vine", {"tex": load("res://tex/kit/vine.png")})
	elif n == "MI_WindowGlass": var g := StandardMaterial3D.new(); g.albedo_color = Color(.95, .72, .36); g.emission_enabled = true; g.emission = Color(1, .62, .22); g.emission_energy_multiplier = .7; g.roughness = .25; m = g
	elif k == "": m = world.mats.iron
	else: m = world.sh("kit", {"tex": load("res://tex/kit/%s.jpg" % k), "nrm": load("res://tex/kit/%s_n.jpg" % k), "gloss": .35 if k == "roundtiles" else .15, "tint": {"woodtrim": Color(1.12, .96, .86), "roundtiles": Color(1.0, .92, .92), "plaster": Color(1.08, 1.04, .98)}.get(k, Color.WHITE)})
	_mats[n] = m; return m
func build():
	var kit: Node = load("res://models/town.glb").instantiate()
	for h in HOUSES:
		var n := _place(kit, h[0], h[1], h[2]); var s: Array = h[3]; var b := BoxShape3D.new(); b.size = Vector3(s[0], s[1] + 1.0, s[2]); world.body(b, n * Transform3D(Basis(), Vector3(0, s[1] * .5 - .5, 0)), "stone")
		var w: float = s[0] * .5 + (.85 if h[0] != "Tower" else .6); var l: float = s[2] * .5 + .7; var c := ConvexPolygonShape3D.new(); var y: float = s[1] - .45
		c.points = PackedVector3Array([Vector3(-w, y, -l), Vector3(w, y, -l), Vector3(-w, y, l), Vector3(w, y, l), Vector3(0, s[1] + s[3], 0)] if h[0] == "Tower" else [Vector3(-w, y, -l), Vector3(w, y, -l), Vector3(-w, y, l), Vector3(w, y, l), Vector3(0, s[1] + s[3] - .8, -l), Vector3(0, s[1] + s[3] - .8, l)]); world.body(c, n, "wood")
		if h[0] == "Inn": for q in [[Vector3(8.2, .22, 2.1), Vector3(0, 3.0, 7)], [Vector3(8.2, 1.1, .16), Vector3(0, 3.6, 8)]]: var f := BoxShape3D.new(); f.size = q[0]; world.body(f, n * Transform3D(Basis(), q[1]), "wood")
	for p in PROPS:
		var n := _place(kit, p[0], p[1], p[2]); var size: Array = {"Stall": [Vector3(4.2, .25, 3.0), Vector3(0, 2.9, 0)], "Wagon": [Vector3(1.9, 1.0, 2.4), Vector3(0, .5, -.3)], "Crate": [Vector3(1.06, 1.06, 1.06), Vector3(0, .53, 0)], "Fence": [Vector3(2.05, .85, .14), Vector3(0, .4, 0)]}[p[0]]
		var b := BoxShape3D.new(); b.size = size[0]; world.body(b, n * Transform3D(Basis(), size[1]), "wood")
	kit.free()
func _place(kit: Node, kind: String, at: Vector2, deg: float) -> Transform3D:
	var src: MeshInstance3D = kit.find_child(kind, true, false); var m := MeshInstance3D.new(); m.mesh = src.mesh; add_child(m); var p := AT + at
	m.position = Vector3(p.x, world.hgt(p.x, p.y), p.y); m.rotation.y = deg_to_rad(deg)
	for i in m.mesh.get_surface_count(): m.set_surface_override_material(i, mat(m.mesh.surface_get_material(i).resource_name))
	return m.transform
