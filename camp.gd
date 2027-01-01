class_name Camp extends Node3D
## A skeleton camp on normal land. Clear it once and it stays clear.
var world
var ci := -1                    # its place in the world's list
var title := "Skeleton camp"
var members: Array = []
var tokens := 2                 # how many may attack at the same moment
var total := 0
var cleared := false
var buried := false              # everyone starts as a heap of bones
var gently := false             # one skeleton each frame, so a camp can appear while you play without a stutter
var _queue := []
var won := "Camp cleared! This land is safe now."
var awake := false
var _fire: MeshInstance3D
var _light: OmniLight3D
var _snd: AudioStreamPlayer3D
var _smoke: MultiMeshInstance3D
var _heat := 1.0                # 1 burning, fades to 0 once the camp is cleared
var _sm: ShaderMaterial
func _solid(sh: Shape3D, p: Vector3, made_of := "wood"): var b := StaticBody3D.new(); b.set_meta("made_of", made_of); var c := CollisionShape3D.new(); c.shape = sh; b.add_child(c); add_child(b); b.global_position = p # belongs to the camp, so it goes when the camp goes
func build(at: Vector2, who: Array, seed_: int):
	var r := RandomNumberGenerator.new(); r.seed = seed_; global_position = Vector3(at.x, world.hgt(at.x, at.y), at.y); var M: Dictionary = world.mats; total = who.size()
	var place := func(mesh: Mesh, mat, x: float, z: float, y := 0.0, yaw := 0.0) -> void: var i := MeshInstance3D.new(); i.mesh = mesh; i.material_override = mat; add_child(i); i.global_position = Vector3(at.x + x, world.hgt(at.x + x, at.y + z) + y, at.y + z); i.rotation.y = yaw
	# fire ring, tents and a leaning palisade
	var st := []; for x in Kit.around(.62, 9, .05, false): st.append([Kit.rbox(Vector3(.30, .24, .26), .09), x])
	place.call(Kit.merge(st), M.rock, 0, 0); var lg := []; for k in 5: lg.append([Kit.cyl(.07, .95, .02, 10), Transform3D(Basis(Vector3.UP, TAU * k / 5) * Basis(Vector3.RIGHT, .75), Vector3(0, .32, 0))])
	place.call(Kit.merge(lg), M.wood, 0, 0); var fl := MeshInstance3D.new(); fl.mesh = Kit.lathe([[.0, 0], [.30, .10], [.36, .32], [.22, .72], [.07, 1.05], [0, 1.2]], 16); fl.material_override = M.fire; fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(fl); fl.position.y = .15
	var l := OmniLight3D.new(); l.light_color = Color(1, .55, .22); l.light_energy = 1.8; l.omni_range = 9; l.position.y = 1.3; add_child(l); var snd := AudioStreamPlayer3D.new(); snd.stream = world.sfx.shared_loop("fire"); snd.unit_size = 4; snd.max_distance = 28; snd.volume_db = -4; snd.position.y = .5; add_child(snd); snd.play()
	# smoke that can be seen from far away while the camp is alive
	_fire = fl; _light = l; _snd = snd; _sm = world.sh("puff", {"tint": Color(.42, .36, .46), "glow": .25, "size": .62}); var ps := SphereMesh.new(); ps.radius = .5; ps.height = 1; ps.radial_segments = 12; ps.rings = 6; var px := []; var pc := []
	for i in 30: px.append(Transform3D(Basis(), Vector3.ZERO)); pc.append(Color(float(i) / 30, r.randf(), 0))
	_smoke = world.multi(ps, _sm, px, pc, false); _smoke.reparent(self); _smoke.position = Vector3(0, 1.3, 0); _smoke.custom_aabb = AABB(Vector3(-6, -1, -8), Vector3(20, 26, 16))
	# loot pile: crates, a sack and bones
	var cr := []; for q in [[2.6, .28, 1.1, .3], [3.25, .28, .75, 1.0], [2.85, .80, .95, .7]]: cr.append([Kit.rbox(Vector3(.56, .52, .56), .04), Transform3D(Basis(Vector3.UP, q[3]), Vector3(q[0], q[1], q[2]))])
	place.call(Kit.merge(cr), M.wood, 0, 0); var ban := []; for q in [[2.6, .28, 1.1, .3], [3.25, .28, .75, 1.0], [2.85, .80, .95, .7]]: ban.append([Kit.rbox(Vector3(.585, .07, .585), .012), Transform3D(Basis(Vector3.UP, q[3]), Vector3(q[0], q[1] + .12, q[2]))])
	place.call(Kit.merge(ban), M.steel, 0, 0); place.call(Kit.lathe([[0, 0], [.26, .02], [.34, .16], [.30, .36], [.14, .50], [.10, .56], [.17, .64], [.12, .65]], 18), M.cloth, 2.1, 1.75)
	var bo := []; for q in 6: var a := r.randf() * TAU; var d := r.randf_range(1.3, 2.2); bo.append([Kit.lathe([[0, -.20], [.05, -.19], [.052, -.15], [.026, -.11], [.026, .11], [.052, .15], [.05, .19], [0, .20]], 9), Transform3D(Basis(Vector3.UP, r.randf() * 6) * Basis(Vector3.RIGHT, PI / 2), Vector3(cos(a) * d, .06, sin(a) * d))])
	place.call(Kit.merge(bo), M.bone, 0, 0)
	var bx := BoxShape3D.new(); bx.size = Vector3(1.3, 1.05, .95); _solid(bx, Vector3(at.x + 2.92, world.hgt(at.x + 2.92, at.y + .95) + .5, at.y + .95))
	# war banner
	place.call(Kit.merge([[Kit.cyl(.055, 4.4, .01, 10), Kit.X(Vector3(0, 2.0, 0))], [Kit.cyl(.035, 1.3, .01, 8), Kit.X(Vector3(0, 3.95, 0), Vector3.RIGHT)]]), M.wood, -2.6, 1.6); place.call(Kit.lathe([[0, 0], [.10, .03], [.11, .12], [0, .34]], 10), M.steel, -2.6, 1.6, 4.18)
	var fm := SurfaceTool.new(); fm.begin(Mesh.PRIMITIVE_TRIANGLES); for y in 7: for x in 5: var u := x / 4.0; var v := y / 6.0; fm.set_uv(Vector2(u, v)); fm.set_color(Color.WHITE); fm.set_normal(Vector3.BACK); fm.add_vertex(Vector3((u - .5) * 1.1, -v * 1.7 - (.28 * (1 - absf(u - .5) * 2) if y == 6 else 0.0), sin(u * 5) * .03))
	for y in 6: for x in 4: var q := y * 5 + x; for e in [q, q + 1, q + 5, q + 1, q + 6, q + 5]: fm.add_index(e)
	place.call(fm.commit(), world.sh("flag", {"lit": Color(.96, .34, .32), "shade": Color(.44, .10, .30)}), -2.6, 1.6, 3.92)
	for k in 3:
		var a := TAU * k / 3 + r.randf() * .6; var x := cos(a) * 5.2; var z := sin(a) * 5.2; var cl := world.shared("tent", func(): return Kit.lathe([[1.55, 0], [1.50, .12], [1.10, .85], [.62, 1.60], [.20, 2.25], [.12, 2.32]], 7)) as Mesh
		place.call(cl, M.cloth2 if k % 2 == 0 else M.cloth, x, z, -.12, r.randf() * 6); var pol := []; for q in 3: pol.append([Kit.cyl(.045, 1.1, .01, 8), Transform3D(Basis(Vector3.UP, TAU * q / 3) * Basis(Vector3.RIGHT, .35), Vector3(0, 2.45, 0))])
		place.call(Kit.merge(pol), M.wood, x, z, -.12); var cs := CylinderShape3D.new(); cs.radius = 1.15; cs.height = 2.2; _solid(cs, Vector3(at.x + x, world.hgt(at.x + x, at.y + z) + 1.0, at.y + z), "cloth")
	for k in 16:
		var a := TAU * k / 16; if k % 4 == 0: continue
		place.call(world.shared("stake", func(): return Kit.lathe([[.13, -.5], [.12, 1.35], [.0, 1.75]], 9)), M.wood, cos(a) * 8.4 + r.randfn() * .2, sin(a) * 8.4 + r.randfn() * .2, 0, r.randf() * 6); get_child(-1).rotation.z = r.randf_range(-.18, .18); var ss := CylinderShape3D.new(); ss.radius = .16; ss.height = 1.9; _solid(ss, get_child(-1).global_position + Vector3.UP * .7)
	for i in total: var a := TAU * i / total + .5; _queue.append(_spawn.bind(Vector2(at.x + cos(a) * 2.9, at.y + sin(a) * 2.9), who[i], r))
	if not gently: _everyone()
func _everyone(): while not _queue.is_empty(): _queue.pop_front().call()
func _spawn(p: Vector2, kind: int, r: RandomNumberGenerator):
	var g := Skeleton.new(); g.world = world; g.camp = self; g.kind = kind; g.pick = r.randi() % 12; g.asleep = buried or members.size() % 3 == 2; g.size = r.randf_range(.96, 1.06) * (1.12 if Arsenal.KINDS[kind].get("tough", false) else 1.0); g.position = Vector3(p.x, world.hgt(p.x, p.y) + .15, p.y) - global_position; g.gid = ci * 16 + members.size(); g.remote = world.net.mode == Net.CLIENT; members.append(g); add_child(g)
func take(_g) -> bool:
	if tokens <= 0: return false
	tokens -= 1; return true
func alert():
	if not awake: awake = true
	for g in members: if is_instance_valid(g) and not g.dead: g.alert()
func left() -> int:
	var n := _queue.size(); for g in members: if is_instance_valid(g) and not g.dead: n += 1
	return n
func lost(g):
	var online: bool = world.net.mode != Net.OFF; if not world.net.alone and not world.player.dead and world.player.global_position.distance_to(g.global_position) < 45: var got: String = world.weapons.bag.loot(left() == 0 and not cleared); if got != "": world.hud.feed(got) # everyone who was there finds something of their own
	if left() == 0 and not cleared:
		cleared = true; if online and world.player.global_position.distance_to(global_position) > 60: return
		world.hud.toast("Camp cleared!" if online else won); world.sfx.play("clear", .5)
## Someone joined late: take away the skeletons that are already gone.
func catch_up(gone: Array):
	_everyone()
	for i in gone: if i is int and i >= 0 and i < members.size() and is_instance_valid(members[i]): members[i].dead = true; members[i].queue_free()
	if left() == 0: cleared = true; _heat = .02
func _process(dt):
	if not _queue.is_empty(): _queue.pop_front().call(); if awake and not members[-1].dead: members[-1].alert()
	if cleared and _heat <= 0: return
	if cleared: _heat = maxf(0, _heat - dt * .35); _fire.visible = _heat > .05; _fire.scale = Vector3.ONE * maxf(.05, _heat); _sm.set_shader_parameter("amount", _heat); _snd.volume_db = linear_to_db(maxf(.001, .6 * _heat)); _smoke.visible = _heat > 0; if _heat <= 0: _snd.stop()
	var night: bool = world.hour == 2; var t := Time.get_ticks_msec() * .001; _light.light_energy = (6.0 if night else 1.8) * _heat * (1 + .14 * sin(t * 11) + .09 * sin(t * 17.3)); _light.omni_range = 15.0 if night else 9.0
