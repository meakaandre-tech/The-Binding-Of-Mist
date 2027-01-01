class_name Fx extends Node3D
## Short-lived visuals: chips, puffs and tracers. Everything is reused.
var world
var bits: Array = []
var puffs: Array = []
var trail: Array = []
var bursts: Array = []
var spark: Material
var cold: Material
var hot: Material
func setup():
	var bm := Kit.rbox(Vector3.ONE * .09, .03); var pm := SphereMesh.new(); pm.radius = .5; pm.height = 1; pm.radial_segments = 14; pm.rings = 7
	for i in 70: var m := MeshInstance3D.new(); m.mesh = bm; m.visible = false; add_child(m); bits.append({"n": m, "t": 9.0, "v": Vector3.ZERO, "life": .6})
	var mt := StandardMaterial3D.new(); mt.albedo_color = Color(1, .97, .94); mt.emission_enabled = true; mt.emission = Color(.35, .35, .45); mt.roughness = 1
	for i in 40: var m := MeshInstance3D.new(); m.mesh = pm; m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visible = false; add_child(m); puffs.append({"n": m, "t": 9.0, "v": Vector3.ZERO, "s": 1.0})
	# hit burst: a jagged ring of spark, a white core and flying streaks
	var sp := StandardMaterial3D.new(); sp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; sp.albedo_color = Color(.35, 2.1, 2.0); sp.cull_mode = BaseMaterial3D.CULL_DISABLED; spark = sp
	var wh := sp.duplicate(); wh.albedo_color = Color(2.2, 2.6, 2.6)
	for i in 5:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 26; var rr := []
		for k in n: rr.append([randf_range(.74, .98), randf_range(.06, .24)])
		for k in n: var a := TAU * k / n; var b := TAU * (k + 1) / n; var p: Array = rr[k]; var q: Array = rr[(k + 1) % n]; var A := Vector3(cos(a), sin(a), 0); var B := Vector3(cos(b), sin(b), 0); for v in [A * p[0], A * (p[0] + p[1]), B * (q[0] + q[1]), A * p[0], B * (q[0] + q[1]), B * q[0]]: st.add_vertex(v)
		var sn := SurfaceTool.new(); sn.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 9: var a := TAU * k / 9 + randf() * .4; var d := Vector3(cos(a), sin(a), 0) * randf_range(.55, 1.25); var e := Vector3(-sin(a), cos(a), 0) * .09; for v in [d, e, -e]: sn.add_vertex(v)
		var root := Node3D.new(); add_child(root); root.visible = false; var ms := [st.commit(), sn.commit()]; var ns := []
		for k in 2: var m := MeshInstance3D.new(); m.mesh = ms[k]; m.material_override = [sp, wh][k]; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(m); ns.append(m)
		var l := OmniLight3D.new(); l.light_color = Color(.4, 1, .95); l.omni_range = 5; root.add_child(l); bursts.append({"n": root, "ring": ns[0], "star": ns[1], "l": l, "t": 9.0, "s": 1.0})
	var tm := StandardMaterial3D.new(); tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; tm.albedo_color = Color(.55, 1.9, 1.7); cold = tm; hot = tm.duplicate(); hot.albedo_color = Color(2.2, 1.6, .75)
	for i in 24: var m := MeshInstance3D.new(); m.mesh = Kit.cyl(.022, 1.0, .005, 8); m.material_override = tm; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visible = false; add_child(m); trail.append({"n": m, "t": 9.0})
static var _hues := {}
## The glowing material of an effect's colour, see FX in guns.gd.
func hue(k: String) -> Material:
	if not _hues.has(k): var c: Color = Guns.FX[k].c; var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(c.r * 2.1, c.g * 2.1, c.b * 2.1); _hues[k] = m
	return _hues[k]
func blast(p: Vector3): puff(p, 5, 1.1, 3.0); chips(p, Vector3.UP * .6, hue("boom"), 12, 6.5); burst(p, 1.1)
func bolt(a: Vector3, b: Vector3): # lightning: a few crooked pieces
	var last := a
	for i in range(1, 5): var q := a.lerp(b, i / 4.0) + (Vector3(randfn(0, .14), randfn(0, .14), randfn(0, .14)) if i < 4 else Vector3.ZERO); tracer(last, q); last = q
func _oldest(a: Array) -> Dictionary:
	var b: Dictionary = a[0]
	for x in a: if x.t > b.t: b = x
	return b
func chips(p: Vector3, dir: Vector3, mat: Material, n := 8, sp := 6.0, form := Vector3.ONE):
	for i in n: var b: Dictionary = _oldest(bits); b.t = 0.0; b.n.visible = true; b.n.material_override = mat; b.n.global_position = p; b.n.basis = Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled_local(form * randf_range(.6, 1.5)); b.life = randf_range(.4, .8); b.v = (dir * .8 + Vector3(randfn(0, .6), randf_range(.2, 1.1), randfn(0, .6))) * sp
func burst(p: Vector3, s := 1.0):
	var b := _oldest(bursts); b.t = 0.0; b.s = s; b.n.visible = true; b.n.global_position = p; b.n.look_at(world.player.cam.global_position); b.n.rotate_object_local(Vector3.FORWARD, randf() * TAU); chips(p, (p - world.player.cam.global_position).normalized() * .9, spark, int(9 * s), 5.0)
func puff(p: Vector3, n := 6, s := 1.0, sp := 3.0):
	for i in n: var b: Dictionary = _oldest(puffs); b.t = 0.0; b.n.visible = true; b.n.global_position = p + Vector3(randfn(0, .12), randfn(0, .1), randfn(0, .12)) * s; b.s = s * randf_range(.35, .75); b.v = Vector3(randfn(0, 1), randf_range(.1, 1.0), randfn(0, 1)) * sp; b.n.scale = Vector3.ONE * .01
func ring(p: Vector3, n := 10):
	for i in n: var b := _oldest(puffs); var a := TAU * i / n; var d := Vector3(cos(a), .12, sin(a)); b.t = 0.0; b.n.visible = true; b.n.global_position = p + d * .35; b.s = randf_range(.30, .55); b.v = d * randf_range(4.0, 6.0); b.n.scale = Vector3.ONE * .01
func tracer(a: Vector3, b: Vector3, bullet := false):
	var t := _oldest(trail); t.t = 0.0; var d := b - a; if d.length() < .1: return
	t.n.visible = true; t.n.material_override = hot if bullet else cold; t.n.global_transform = Transform3D(Kit.X(Vector3.ZERO, d).basis.scaled_local(Vector3(1, d.length(), 1)), (a + b) * .5)
func _process(dt):
	for b in bits:
		if b.t > 5: continue
		b.t += dt; b.v.y -= 18 * dt; b.n.global_position += b.v * dt; b.n.rotate_x(9 * dt); b.n.rotate_y(7 * dt)
		var g: float = world.hgt(b.n.global_position.x, b.n.global_position.z) + .04; if b.n.global_position.y < g and b.n.global_position.y > g - 1.0: b.n.global_position.y = g; b.v = Vector3(b.v.x * .5, absf(b.v.y) * .35, b.v.z * .5)
		if b.t > b.life: b.n.visible = false; b.t = 9.0
	for b in puffs:
		if b.t > 5: continue
		b.t += dt; var u: float = b.t / .5; b.n.global_position += b.v * dt * (1 - minf(u, 1)); b.n.scale = Vector3.ONE * maxf(.01, b.s * sin(PI * pow(minf(u, 1), .5))); if u >= 1: b.n.visible = false; b.t = 9.0
	for b in bursts:
		if b.t > 5: continue
		b.t += dt; var u: float = b.t / .26; if u >= 1: b.n.visible = false; b.t = 9.0; continue
		b.ring.scale = Vector3.ONE * b.s * lerpf(.12, .62, 1 - pow(1 - u, 2.4)); b.ring.rotation.z += dt * 5; b.star.visible = u < .34; b.star.scale = Vector3.ONE * b.s * lerpf(.62, .25, u * 2.9); b.ring.scale *= 1.0 if u < .7 or fmod(b.t * 60, 2) < 1 else .001; b.l.light_energy = 5 * (1 - u)
	for t in trail:
		if t.t > 5: continue
		t.t += dt; t.n.scale.x = 1 - t.t / .07; t.n.scale.z = t.n.scale.x; if t.t > .07: t.n.visible = false; t.t = 9.0
