class_name Fx extends Node3D
## Short-lived visuals: chips, puffs and tracers. Everything is reused.
var world
var bits: Array = []
var puffs: Array = []
var trail: Array = []
func setup():
	var bm := Kit.rbox(Vector3.ONE * .09, .03); var pm := SphereMesh.new(); pm.radius = .5; pm.height = 1; pm.radial_segments = 14; pm.rings = 7
	for i in 70: var m := MeshInstance3D.new(); m.mesh = bm; m.visible = false; add_child(m); bits.append({"n": m, "t": 9.0, "v": Vector3.ZERO, "life": .6})
	var mt := StandardMaterial3D.new(); mt.albedo_color = Color(1, .97, .94); mt.emission_enabled = true; mt.emission = Color(.35, .35, .45); mt.roughness = 1
	for i in 40: var m := MeshInstance3D.new(); m.mesh = pm; m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visible = false; add_child(m); puffs.append({"n": m, "t": 9.0, "v": Vector3.ZERO, "s": 1.0})
	var tm := StandardMaterial3D.new(); tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; tm.albedo_color = Color(.55, 1.9, 1.7)
	for i in 8: var m := MeshInstance3D.new(); m.mesh = Kit.cyl(.022, 1.0, .005, 8); m.material_override = tm; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visible = false; add_child(m); trail.append({"n": m, "t": 9.0})
func _oldest(a: Array) -> Dictionary:
	var b: Dictionary = a[0]
	for x in a: if x.t > b.t: b = x
	return b
func chips(p: Vector3, dir: Vector3, mat: Material, n := 8, sp := 6.0):
	for i in n: var b: Dictionary = _oldest(bits); b.t = 0.0; b.n.visible = true; b.n.material_override = mat; b.n.global_position = p; b.n.scale = Vector3.ONE * randf_range(.6, 1.5); b.life = randf_range(.4, .8); b.v = (dir * .8 + Vector3(randfn(0, .6), randf_range(.2, 1.1), randfn(0, .6))) * sp
func puff(p: Vector3, n := 6, s := 1.0, sp := 3.0):
	for i in n: var b: Dictionary = _oldest(puffs); b.t = 0.0; b.n.visible = true; b.n.global_position = p + Vector3(randfn(0, .12), randfn(0, .1), randfn(0, .12)) * s; b.s = s * randf_range(.35, .75); b.v = Vector3(randfn(0, 1), randf_range(.1, 1.0), randfn(0, 1)) * sp; b.n.scale = Vector3.ONE * .01
func ring(p: Vector3, n := 10):
	for i in n: var b := _oldest(puffs); var a := TAU * i / n; var d := Vector3(cos(a), .12, sin(a)); b.t = 0.0; b.n.visible = true; b.n.global_position = p + d * .35; b.s = randf_range(.30, .55); b.v = d * randf_range(4.0, 6.0); b.n.scale = Vector3.ONE * .01
func tracer(a: Vector3, b: Vector3):
	var t := _oldest(trail); t.t = 0.0; var d := b - a; if d.length() < .5: return
	t.n.visible = true; t.n.global_transform = Transform3D(Kit.X(Vector3.ZERO, d).basis.scaled_local(Vector3(1, d.length(), 1)), (a + b) * .5)
func _process(dt):
	for b in bits:
		if b.t > 5: continue
		b.t += dt; b.v.y -= 18 * dt; b.n.global_position += b.v * dt; b.n.rotate_x(9 * dt); b.n.rotate_y(7 * dt)
		var g: float = world.hgt(b.n.global_position.x, b.n.global_position.z) + .04; if b.n.global_position.y < g and b.n.global_position.y > g - 1.0: b.n.global_position.y = g; b.v = Vector3(b.v.x * .5, absf(b.v.y) * .35, b.v.z * .5)
		if b.t > b.life: b.n.visible = false; b.t = 9.0
	for b in puffs:
		if b.t > 5: continue
		b.t += dt; var u: float = b.t / .5; b.n.global_position += b.v * dt * (1 - minf(u, 1)); b.n.scale = Vector3.ONE * maxf(.01, b.s * sin(PI * pow(minf(u, 1), .5))); if u >= 1: b.n.visible = false; b.t = 9.0
	for t in trail:
		if t.t > 5: continue
		t.t += dt; t.n.scale.x = 1 - t.t / .07; t.n.scale.z = t.n.scale.x; if t.t > .07: t.n.visible = false; t.t = 9.0
