class_name Camp extends Node3D
## A goblin camp on normal land. Clear it once and it stays clear.
var world
var title := "Goblin camp"
var members: Array = []
var tokens := 2                 # how many may attack at the same moment
var total := 0
var cleared := false
var awake := false
func build(at: Vector2, clubs: int, throwers: int, seed_: int):
	var r := RandomNumberGenerator.new(); r.seed = seed_; global_position = Vector3(at.x, world.hgt(at.x, at.y), at.y); var M: Dictionary = world.mats; total = clubs + throwers
	var place := func(mesh: Mesh, mat, x: float, z: float, y := 0.0, yaw := 0.0) -> void: var i := MeshInstance3D.new(); i.mesh = mesh; i.material_override = mat; add_child(i); i.global_position = Vector3(at.x + x, world.hgt(at.x + x, at.y + z) + y, at.y + z); i.rotation.y = yaw
	# fire ring, tents and a leaning palisade
	var st := []; for x in Kit.around(.62, 9, .05, false): st.append([Kit.rbox(Vector3(.30, .24, .26), .09), x])
	place.call(Kit.merge(st), M.rock, 0, 0); var lg := []; for k in 5: lg.append([Kit.cyl(.07, .95, .02, 10), Transform3D(Basis(Vector3.UP, TAU * k / 5) * Basis(Vector3.RIGHT, .75), Vector3(0, .32, 0))])
	place.call(Kit.merge(lg), M.wood, 0, 0); var fl := MeshInstance3D.new(); fl.mesh = Kit.lathe([[.0, 0], [.30, .10], [.36, .32], [.22, .72], [.07, 1.05], [0, 1.2]], 16); fl.material_override = M.fire; fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(fl); fl.position.y = .15
	var l := OmniLight3D.new(); l.light_color = Color(1, .55, .22); l.light_energy = 1.8; l.omni_range = 9; l.position.y = 1.3; add_child(l); var snd := AudioStreamPlayer3D.new(); snd.stream = world.sfx.shared_loop("fire"); snd.unit_size = 4; snd.max_distance = 28; snd.volume_db = -4; snd.position.y = .5; add_child(snd); snd.play()
	for k in 3:
		var a := TAU * k / 3 + r.randf() * .6; var x := cos(a) * 5.2; var z := sin(a) * 5.2; var cl := world.shared("tent", func(): return Kit.lathe([[1.55, 0], [1.50, .12], [1.10, .85], [.62, 1.60], [.20, 2.25], [.12, 2.32]], 7)) as Mesh
		place.call(cl, M.cloth2 if k % 2 == 0 else M.cloth, x, z, -.12, r.randf() * 6); var pol := []; for q in 3: pol.append([Kit.cyl(.045, 1.1, .01, 8), Transform3D(Basis(Vector3.UP, TAU * q / 3) * Basis(Vector3.RIGHT, .35), Vector3(0, 2.45, 0))])
		place.call(Kit.merge(pol), M.wood, x, z, -.12); var cs := CylinderShape3D.new(); cs.radius = 1.15; cs.height = 2.2; world.body(cs, Transform3D(Basis(), Vector3(at.x + x, world.hgt(at.x + x, at.y + z) + 1.0, at.y + z)))
	for k in 16:
		var a := TAU * k / 16; if k % 4 == 0: continue
		place.call(world.shared("stake", func(): return Kit.lathe([[.13, -.5], [.12, 1.35], [.0, 1.75]], 9)), M.wood, cos(a) * 8.4 + r.randfn() * .2, sin(a) * 8.4 + r.randfn() * .2, 0, r.randf() * 6); get_child(-1).rotation.z = r.randf_range(-.18, .18)
	for i in total: var a := TAU * i / total + .5; _spawn(Vector2(at.x + cos(a) * 2.9, at.y + sin(a) * 2.9), i >= clubs, r)
func _spawn(p: Vector2, thrower: bool, r: RandomNumberGenerator):
	var g := Goblin.new(); g.world = world; g.camp = self; g.thrower = thrower; g.size = r.randf_range(.98, 1.18); g.position = Vector3(p.x, world.hgt(p.x, p.y) + .15, p.y) - global_position; members.append(g); add_child(g)
func take(_g) -> bool:
	if tokens <= 0: return false
	tokens -= 1; return true
func alert():
	if not awake: awake = true
	for g in members: if is_instance_valid(g) and not g.dead: g.alert()
func left() -> int:
	var n := 0; for g in members: if is_instance_valid(g) and not g.dead: n += 1
	return n
func lost(_g):
	if left() == 0 and not cleared: cleared = true; world.hud.toast("Camp cleared! This land is safe now."); world.sfx.play("clear", .5)
