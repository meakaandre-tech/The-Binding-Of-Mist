class_name Shapes
## Placeholder building models. Replace any of them with a Blender model later: only `build` needs to change.
static func _p(par: Node3D, world, mat: String, parts: Array) -> MeshInstance3D: var i := MeshInstance3D.new(); i.mesh = Kit.merge(parts); i.material_override = world.mats[mat]; par.add_child(i); return i
static func _b(x: float, y: float, z: float, r: float, at: Vector3, rot := Basis()) -> Array: return [Kit.rbox(Vector3(x, y, z), r), Transform3D(rot, at)]
static func _sub(par: Node3D, at := Vector3.ZERO) -> Node3D: var n := Node3D.new(); par.add_child(n); n.position = at; return n
static func _socket(par: Node3D, world, h: float): # where spark pipes plug in
	_p(par, world, "brass", [[Kit.lathe([[.30, -.55], [.30, -.18], [.44, -.14], [.44, -.02], [.0, .0]], 24), Transform3D(Basis(), Vector3(0, h, 0))]])
static func _chute(par: Node3D, world, z: float, out: bool): # belt opening, coloured by direction
	var s := signf(z); _p(par, world, "brass" if out else "teal", [_b(1.10, .14, .34, .04, Vector3(0, 1.62, z - s * .12)), _b(.14, .74, .34, .04, Vector3(-.52, 1.30, z - s * .12)), _b(.14, .74, .34, .04, Vector3(.52, 1.30, z - s * .12)), _b(1.10, .16, .40, .04, Vector3(0, .88, z - s * .12))])
	_p(par, world, "navy", [_b(.94, .64, .10, .02, Vector3(0, 1.28, z - s * .22))])

static func build(kind: String, n: Node3D, world, m = null):
	var S: Vector3 = Factory.KINDS[kind].size; var K: Dictionary = Factory.KINDS[kind]; var BX := Basis(Vector3.RIGHT, PI / 2); var BZ := Basis(Vector3.BACK, PI / 2)
	_p(n, world, "stone", [_b(S.x, 2.6, S.z, .10, Vector3(0, -1.15, 0))]) # plinth, deep enough for sloping ground
	if K.out: _chute(n, world, S.z * .5, true)
	if K["in"]: _chute(n, world, -S.z * .5, false)
	var mv: Array = m.moving if m else []
	match kind:
		"miner":
			var legs := []; for x in [-1.0, 1.0]: for z in [-1.0, 1.0]: legs.append([Kit.cyl(.12, 4.1, .03, 12), Transform3D(Kit.X(Vector3.ZERO, Vector3(-x * .22, 1, -z * .22)).basis, Vector3(x * 1.30, 2.1, z * 1.30))])
			_p(n, world, "iron", legs); _p(n, world, "teal", [_b(2.3, .9, 2.3, .16, Vector3(0, 3.55, 0)), _b(1.2, .9, 1.3, .12, Vector3(0, 1.3, 1.25))]); _p(n, world, "brass", [[Kit.ring(.52, .12, .10, .03), Transform3D(Basis(), Vector3(0, 3.05, 0))], _b(2.5, .14, 2.5, .05, Vector3(0, 3.12, 0)), _b(2.5, .14, 2.5, .05, Vector3(0, 4.0, 0))])
			var d := _sub(n, Vector3(0, 1.6, 0)); _p(d, world, "steel", [[Kit.lathe([[0, -1.5], [.12, -1.2], [.42, -.55], [.50, -.30], [.30, -.22], [.14, -.18], [.14, 1.6]], 16), Transform3D()]]); _p(d, world, "copper", [[Kit.tube(range(28).map(func(i): return Vector3(cos(i * .7) * (.15 + .012 * i), -1.2 + i * .036, sin(i * .7) * (.15 + .012 * i))), .05, 7), Transform3D()]])
			mv.append(func(dt, q): d.rotate_y(9 * dt * q.rate); d.position.y = 1.6 + .16 * sin(Time.get_ticks_msec() * .006) * q.rate); _socket(n, world, S.y)
		"smelter":
			_p(n, world, "iron", [[Kit.lathe([[1.50, .15], [1.56, .3], [1.50, .55], [1.32, .7], [1.30, 2.0], [1.44, 2.08], [1.44, 2.26], [1.16, 2.38], [.78, 3.0], [.46, 3.3], [.0, 3.35]], 28), Transform3D()]]); _p(n, world, "copper", [[Kit.ring(1.44, .14, .10, .03), Transform3D(Basis(), Vector3(0, .85, 0))], [Kit.ring(1.40, .12, .08, .03), Transform3D(Basis(), Vector3(0, 1.75, 0))], [Kit.cyl(.34, 1.0, .04, 18), Transform3D(Basis(), Vector3(0, 3.6, 0))]])
			var g := _sub(n); var gl := StandardMaterial3D.new(); gl.albedo_color = Color(1, .45, .12); gl.emission_enabled = true; gl.emission = Color(1, .42, .10)
			for sx in [-1.0, 1.0]: var w := MeshInstance3D.new(); w.mesh = Kit.rbox(Vector3(.16, .62, .82), .05); w.material_override = gl; w.position = Vector3(sx * 1.28, 1.32, 0); g.add_child(w); _p(n, world, "brass", [_b(.22, .10, 1.02, .03, Vector3(sx * 1.30, 1.70, 0)), _b(.22, .10, 1.02, .03, Vector3(sx * 1.30, .95, 0))])
			mv.append(func(_dt, q): gl.emission_energy_multiplier = .25 + q.rate * (2.2 + .4 * sin(Time.get_ticks_msec() * .009))); _socket(n, world, S.y)
		"workshop":
			_p(n, world, "iron", [_b(.34, 3.3, .7, .08, Vector3(-1.35, 1.8, 0)), _b(.34, 3.3, .7, .08, Vector3(1.35, 1.8, 0)), _b(3.2, .55, .9, .12, Vector3(0, 3.35, 0))]); _p(n, world, "teal", [_b(1.5, .85, 3.0, .12, Vector3(0, .55, 0)), [Kit.cyl(.46, 1.0, .06, 22), Transform3D(Basis(), Vector3(0, 3.1, 0))]])
			_p(n, world, "brass", [_b(1.1, .16, 1.1, .04, Vector3(0, 1.02, 0)), [Kit.ring(.52, .10, .08, .03), Transform3D(Basis(), Vector3(0, 2.62, 0))]])
			var h := _sub(n, Vector3(0, 2.2, 0)); _p(h, world, "steel", [[Kit.cyl(.17, 1.4, .02, 16), Transform3D(Basis(), Vector3(0, .5, 0))], _b(.95, .42, .95, .06, Vector3(0, -.2, 0))])
			var w := _sub(n, Vector3(1.70, 1.9, 0)); _p(w, world, "red", [[Kit.ring(.72, .13, .08, .03), Transform3D(BZ, Vector3.ZERO)]] + range(5).map(func(i): return _b(.07, 1.3, .10, .02, Vector3.ZERO, Basis(Vector3.RIGHT, PI * i / 5))))
			mv.append(func(dt, q): w.rotate_x(4 * dt * q.rate); var u: float = fmod(q.t * 1.0, 1.0); h.position.y = lerpf(h.position.y, 2.2 if q.rate < .01 else (1.42 if u > .90 or u < .06 else 2.2), 1 - exp(-dt * (40 if u > .9 else 7)))); _socket(n, world, S.y)
		"storage":
			_p(n, world, "wood", [_b(2.3, 1.9, 2.2, .08, Vector3(0, 1.1, 0))]); _p(n, world, "iron", [_b(2.42, .16, 2.32, .04, Vector3(0, .35, 0)), _b(2.42, .16, 2.32, .04, Vector3(0, 1.95, 0)), _b(.16, 2.0, 2.34, .04, Vector3(-.85, 1.12, 0)), _b(.16, 2.0, 2.34, .04, Vector3(.85, 1.12, 0))]); _p(n, world, "brass", [_b(.4, .4, .12, .05, Vector3(1.17, 1.2, 0), Basis(Vector3.UP, PI / 2))])
		"burner":
			_p(n, world, "iron", [[Kit.lathe([[.62, .15], [.70, .35], [.86, .75], [.90, 1.2], [.80, 1.7], [.55, 2.0], [.36, 2.1], [.30, 3.1], [.42, 3.18], [.42, 3.3], [.0, 3.3]], 24), Transform3D()]]); _p(n, world, "brass", [[Kit.ring(.92, .10, .07, .02), Transform3D(Basis(), Vector3(0, 1.2, 0))], [Kit.ring(.36, .07, .06, .02), Transform3D(Basis(), Vector3(0, 2.35, 0))]])
			var gm := StandardMaterial3D.new(); gm.albedo_color = Color(1, .5, .14); gm.emission_enabled = true; gm.emission = Color(1, .45, .12); var gw := MeshInstance3D.new(); gw.mesh = Kit.rbox(Vector3(.72, .46, .16), .05); gw.material_override = gm; gw.position = Vector3(0, .98, .80); n.add_child(gw); _p(n, world, "navy", range(4).map(func(i): return _b(.06, .5, .08, .02, Vector3(-.27 + i * .18, .98, .90))))
			mv.append(func(_dt, q): gm.emission_energy_multiplier = .2 + 2.4 * q.heat + .4 * q.heat * sin(Time.get_ticks_msec() * .013)); _socket(n, world, S.y)
		"engine":
			_p(n, world, "copper", [[Kit.cyl(1.15, 3.3, .22, 30), Transform3D(BX, Vector3(0, 1.95, -.4))]]); _p(n, world, "brass", [[Kit.ring(1.22, .12, .10, .03), Transform3D(BX, Vector3(0, 1.95, -1.4))], [Kit.ring(1.22, .12, .10, .03), Transform3D(BX, Vector3(0, 1.95, .6))], [Kit.lathe([[.34, 0], [.34, .5], [.20, .72], [0, .78]], 20), Transform3D(Basis(), Vector3(0, 3.0, -.4))]])
			_p(n, world, "iron", [_b(1.7, .9, 3.2, .10, Vector3(0, .55, -.4)), [Kit.lathe([[.30, 0], [.26, 1.2], [.40, 1.32], [.40, 1.45], [.0, 1.45]], 20), Transform3D(Basis(), Vector3(.0, 2.95, -1.55))], _b(.3, 1.5, .5, .06, Vector3(1.35, 1.0, 1.75)), _b(.3, 1.5, .5, .06, Vector3(-1.35, 1.0, 1.75))])
			var fw := _sub(n, Vector3(0, 1.75, 1.75)); _p(fw, world, "red", [[Kit.ring(1.35, .20, .14, .05), Transform3D(BZ, Vector3.ZERO)]] + range(6).map(func(i): return _b(.10, 2.4, .14, .03, Vector3.ZERO, Basis(Vector3.RIGHT, PI * i / 6)))); _p(fw, world, "steel", [[Kit.cyl(.12, 3.1, .03, 14), Transform3D(BZ, Vector3.ZERO)]])
			mv.append(func(dt, q): fw.rotate_x(-6.5 * dt * q.heat)); _socket(n, world, S.y)
		"forge":
			_p(n, world, "stone", [_b(1.5, 1.1, 1.6, .10, Vector3(-.95, .6, -.3))]); var fm := StandardMaterial3D.new(); fm.albedo_color = Color(1, .4, .1); fm.emission_enabled = true; fm.emission = Color(1, .4, .1); fm.emission_energy_multiplier = 1.8; var c := MeshInstance3D.new(); c.mesh = Kit.rbox(Vector3(1.1, .14, 1.1), .05); c.material_override = fm; c.position = Vector3(-.95, 1.16, -.3); n.add_child(c)
			_p(n, world, "iron", [[Kit.lathe([[.95, 0], [.62, .5], [.30, .8], [.28, 1.5], [0, 1.5]], 18), Transform3D(Basis(), Vector3(-.95, 1.85, -.3))], _b(.10, 1.2, .10, .02, Vector3(-1.60, 1.6, .35)), _b(.10, 1.2, .10, .02, Vector3(-.30, 1.6, .35)), _b(.10, 1.2, .10, .02, Vector3(-1.60, 1.6, -.95)), _b(.10, 1.2, .10, .02, Vector3(-.30, 1.6, -.95))])
			_p(n, world, "wood", [[Kit.cyl(.42, .75, .05, 14), Transform3D(Basis(), Vector3(.95, .5, .3))]]); _p(n, world, "steel", [_b(1.15, .22, .42, .06, Vector3(.95, 1.16, .3)), _b(.44, .24, .30, .05, Vector3(.95, .98, .3)), [Kit.lathe([[.16, 0], [.10, .3], [0, .46]], 12), Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3(1.50, 1.18, .3))]])

## A flat strip along a curve: the moving surface of a belt, or its collision shape.
static func ribbon(c: Curve3D, half: float, y := 0.0) -> ArrayMesh:
	var L := c.get_baked_length(); var n := maxi(6, int(L / .4)); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n + 1:
		var u := L * i / n; var p := c.sample_baked(u); var d := c.sample_baked(minf(u + .1, L)) - c.sample_baked(maxf(u - .1, 0)); d = d.normalized(); var x := Vector3.UP.cross(d).normalized(); st.set_normal(d.cross(x).normalized())
		st.set_uv(Vector2(0, u)); st.add_vertex(p + x * half + Vector3.UP * y); st.set_uv(Vector2(1, u)); st.add_vertex(p - x * half + Vector3.UP * y)
	for i in n: for k in [0, 2, 1, 1, 2, 3]: st.add_index(i * 2 + k)
	return st.commit()
static func rails(c: Curve3D) -> Array:
	var L := c.get_baked_length(); var n := maxi(6, int(L / .4)); var out := []
	for s in [-1.0, 1.0]:
		var q := []
		for i in n + 1: var u := L * i / n; var d := (c.sample_baked(minf(u + .1, L)) - c.sample_baked(maxf(u - .1, 0))).normalized(); q.append(c.sample_baked(u) + Vector3.UP.cross(d).normalized() * .56 * s + Vector3.UP * .03)
		out.append([Kit.tube(q, .085, 7), Transform3D()])
	return out
static func belt(par: Node3D, c: Curve3D, world):
	var top := MeshInstance3D.new(); top.mesh = ribbon(c, .50, .04); top.material_override = world.sh("belt", {"speed": Factory.BELT_SPEED}); par.add_child(top); _p(par, world, "brass", rails(c))
	var L := c.get_baked_length(); var legs := []; var k := .8
	while k < L:
		var p := c.sample_baked(k); var d := c.sample_baked(minf(k + .1, L)) - c.sample_baked(maxf(k - .1, 0)); var x := Vector3.UP.cross(d).normalized(); var g: float = world.hgt(p.x, p.z)
		if p.y - g > .25: for s in [-1.0, 1.0]: legs.append([Kit.cyl(.07, p.y - g + .5, .01, 8), Transform3D(Basis(), Vector3(p.x, (p.y + g - .5) * .5, p.z) + x * .46 * s)])
		legs.append([Kit.rbox(Vector3(1.10, .12, .14), .03), Transform3D(Basis.looking_at(Vector3(d.x, 0, d.z).normalized()), p - Vector3.UP * .10)]); k += 2.6
	if not legs.is_empty(): _p(par, world, "iron", legs)
