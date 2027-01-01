class_name Fx extends Node3D
## Short-lived visuals: chips, puffs and tracers. Everything is reused.
var world
var bits: Array = []
var puffs: Array = []
var trail: Array = []
var bursts: Array = []
var spark: Material
var flames: Array = []
var beams := {}                 # who is firing one: {n, t, life, r}
var cold: Material
var hot: Material
func setup():
	var bm := Kit.rbox(Vector3.ONE * .09, .03); var pm := SphereMesh.new(); pm.radius = .5; pm.height = 1; pm.radial_segments = 14; pm.rings = 7
	for i in 130: var m := MeshInstance3D.new(); m.mesh = bm; m.visible = false; add_child(m); bits.append({"n": m, "t": 9.0, "v": Vector3.ZERO, "life": .6})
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
	for i in 80: var m := MeshInstance3D.new(); m.mesh = Kit.cyl(.030, 1.0, .005, 8); m.material_override = tm; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visible = false; add_child(m); trail.append({"n": m, "t": 9.0})
static var _hues := {}
## The glowing material of an effect's colour, see FX in guns.gd.
func hue(k: String) -> Material:
	if not _hues.has(k): var c: Color = Guns.FX[k].c; var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(c.r * 2.1, c.g * 2.1, c.b * 2.1); _hues[k] = m
	return _hues[k]
func blast(p: Vector3): puff(p, 5, 1.1, 3.0); chips(p, Vector3.UP * .6, hue("boom"), 12, 6.5); burst(p, 1.1)
func bolt(a: Vector3, b: Vector3): # lightning: a few crooked pieces
	var last := a
	var n := clampi(int(a.distance_to(b) * 1.1), 3, 9); var j := .13 + .012 * a.distance_to(b)
	for i in range(1, n + 1): var q := a.lerp(b, float(i) / n) + (Vector3(randfn(0, j), randfn(0, j), randfn(0, j)) if i < n else Vector3.ZERO); tracer(last, q); last = q
## A ball of fire that swells, goes from yellow to red and is gone.
func flame(p: Vector3, v: Vector3, s := 1.0):
	if flames.is_empty():
		var q := SphereMesh.new(); q.radius = .5; q.height = 1; q.radial_segments = 10; q.rings = 5
		for i in 130: var m := MeshInstance3D.new(); m.mesh = q; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visible = false; add_child(m); flames.append({"n": m, "t": 9.0, "v": Vector3.ZERO, "s": 1.0, "life": .4})
	var b := _oldest(flames); b.t = 0.0; b.n.visible = true; b.n.global_position = p; b.v = v; b.s = s * randf_range(.7, 1.25); b.life = randf_range(.30, .48); b.n.scale = Vector3.ONE * .05
static var _heats := []
## The colour of a flame as it ages: white-hot, yellow, orange, red, smoke. See-through, so that flames pile up.
func _heat(u: float) -> Material:
	if _heats.is_empty(): for c in [Color(2.6, 2.2, 1.2, .85), Color(2.3, 1.45, .35, .75), Color(2.1, .85, .16, .66), Color(1.5, .36, .10, .52), Color(.50, .20, .18, .32)]: var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = c; m.disable_receive_shadows = true; _heats.append(m)
	return _heats[clampi(int(u * 5.5), 0, 4)]
func explode(p: Vector3, r: float):
	for i in 26: var d := Vector3(randfn(0, 1), randf_range(-.3, 1.2), randfn(0, 1)).normalized(); flame(p + d * .3, d * r * randf_range(1.0, 3.6), randf_range(1.4, 2.6) * r / 3.6)
	puff(p + Vector3.UP * .4, 4, 1.3, 3.0); ring(p + Vector3.UP * .15, 9); chips(p, Vector3.UP * .8, hue("boom"), 16, 9.0)
## A straight beam that belongs to someone. Calling it again moves it; left alone it thins out and goes.
func beam(who, a: Vector3, b: Vector3, k: String, r := .030, life := .10):
	if not beams.has(who): var m := MeshInstance3D.new(); m.mesh = Kit.cyl(1.0, 1.0, .01, 10); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); var c := MeshInstance3D.new(); c.mesh = m.mesh; var w := StandardMaterial3D.new(); w.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; w.albedo_color = Color(3, 3, 3); w.render_priority = 1; c.material_override = w; c.scale = Vector3(.36, 1.0, .36); w.no_depth_test = true; m.add_child(c); beams[who] = {"n": m}
	var q: Dictionary = beams[who]; var d := b - a; if d.length() < .05: return
	q.t = 0.0; q.life = life; q.r = r; q.n.visible = true; q.n.material_override = hue(k); q.x = Transform3D(Kit.X(Vector3.ZERO, d).basis.scaled_local(Vector3(1, d.length(), 1)), (a + b) * .5); q.n.global_transform = q.x.scaled_local(Vector3(r, 1, r))
func _oldest(a: Array) -> Dictionary:
	var b: Dictionary = a[0]
	for x in a: if x.t > b.t: b = x
	return b
func chips(p: Vector3, dir: Vector3, mat: Material, n := 8, sp := 6.0, form := Vector3.ONE):
	for i in n: var b: Dictionary = _oldest(bits); b.t = 0.0; b.n.visible = true; b.n.material_override = mat; b.n.global_position = p; b.n.basis = Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled_local(form * randf_range(.6, 1.5)); b.life = randf_range(.4, .8); b.v = (dir * .8 + Vector3(randfn(0, .6), randf_range(.2, 1.1), randfn(0, .6))) * sp
func burst(p: Vector3, s := 1.0):
	var b := _oldest(bursts); b.t = 0.0; b.s = s; b.n.visible = true; b.n.global_position = p; b.n.look_at(world.player.cam.global_position + Vector3(.01, 0, .01)); b.n.rotate_object_local(Vector3.FORWARD, randf() * TAU); chips(p, (p - world.player.cam.global_position).normalized() * .9, spark, int(9 * s), 5.0)
func puff(p: Vector3, n := 6, s := 1.0, sp := 3.0):
	for i in n: var b: Dictionary = _oldest(puffs); b.t = 0.0; b.n.visible = true; b.n.global_position = p + Vector3(randfn(0, .12), randfn(0, .1), randfn(0, .12)) * s; b.s = s * randf_range(.35, .75); b.v = Vector3(randfn(0, 1), randf_range(.1, 1.0), randfn(0, 1)) * sp; b.n.scale = Vector3.ONE * .01
func ring(p: Vector3, n := 10):
	for i in n: var b := _oldest(puffs); var a := TAU * i / n; var d := Vector3(cos(a), .12, sin(a)); b.t = 0.0; b.n.visible = true; b.n.global_position = p + d * .35; b.s = randf_range(.30, .55); b.v = d * randf_range(4.0, 6.0); b.n.scale = Vector3.ONE * .01
func tracer(a: Vector3, b: Vector3, bullet := false):
	var t := _oldest(trail); t.t = 0.0; var d := b - a; if d.length() < .1: return
	t.n.visible = true; t.n.material_override = hot if bullet else cold; t.n.global_transform = Transform3D(Kit.X(Vector3.ZERO, d).basis.scaled_local(Vector3(1, d.length(), 1)), (a + b) * .5)
func _process(dt):
	for b in flames:
		if b.t > 5: continue
		b.t += dt; var u: float = b.t / b.life; if u >= 1: b.n.visible = false; b.t = 9.0; continue
		b.v *= 1 - 2.2 * dt; b.n.global_position += b.v * dt + Vector3.UP * 1.1 * u * dt; b.n.scale = Vector3.ONE * b.s * lerpf(.10, .85, u) * (1 - pow(u, 5)); b.n.material_override = _heat(u)
	for who in beams.keys():
		var q: Dictionary = beams[who]; if not is_instance_valid(who): q.n.queue_free(); beams.erase(who); continue
		if not q.n.visible: continue
		q.t += dt; if q.t > q.life: q.n.visible = false
		else: var w: float = q.r * (1 - pow(q.t / q.life, 2)); q.n.global_transform = (q.x as Transform3D).scaled_local(Vector3(w, 1, w))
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
		t.t += dt; t.n.scale.x = 1 - t.t / .11; t.n.scale.z = t.n.scale.x; if t.t > .11: t.n.visible = false; t.t = 9.0
