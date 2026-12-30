class_name Kit
## Small modelling kit: rounded boxes, lathed shapes, swept tubes, rivets, merging.
static func rbox(s: Vector3, r := .05) -> ArrayMesh:
	var h := s * .5; r = minf(r, minf(h.x, minf(h.y, h.z)) * .98); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var base := 0
	for ax in 3:
		var u := (ax + 1) % 3; var v := (ax + 2) % 3
		for sg in [-1.0, 1.0]:
			var gu := [-h[u], -h[u] + r * .45, -h[u] + r, h[u] - r, h[u] - r * .45, h[u]]; var gv := [-h[v], -h[v] + r * .45, -h[v] + r, h[v] - r, h[v] - r * .45, h[v]]
			for a in 6:
				for b in 6:
					var p := Vector3(); p[ax] = h[ax] * sg; p[u] = gu[a]; p[v] = gv[b]
					var i := p.clamp(-h + Vector3.ONE * r, h - Vector3.ONE * r); var n := (p - i).normalized(); st.set_color(Color(0 if a in [1, 4] or b in [1, 4] else 1, 1, 1)); st.set_normal(n); st.set_uv(Vector2(p[u], p[v])); st.add_vertex(i + n * r)
			for a in 5:
				for b in 5:
					var q := base + a * 6 + b
					for k in ([q, q + 1, q + 6, q + 1, q + 7, q + 6] if sg > 0 else [q, q + 6, q + 1, q + 1, q + 6, q + 7]): st.add_index(k)
			base += 36
	return st.commit()
static func lathe(pf: Array, seg := 40) -> ArrayMesh:
	## pf: [radius, y] pairs from bottom to top; sharp corners get split normals
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var b := 0; var L := 0.0; var ns := []
	for i in pf.size() - 1: var d := Vector2(pf[i + 1][0] - pf[i][0], pf[i + 1][1] - pf[i][1]).normalized(); ns.append(Vector2(d.y, -d.x))
	for i in pf.size() - 1:
		var n0: Vector2 = ns[i]; var n1: Vector2 = ns[i]
		if i > 0 and ns[i - 1].dot(ns[i]) > .75: n0 = (ns[i - 1] + ns[i]).normalized()
		if i < ns.size() - 1 and ns[i + 1].dot(ns[i]) > .75: n1 = (ns[i + 1] + ns[i]).normalized()
		var dl := Vector2(pf[i + 1][0] - pf[i][0], pf[i + 1][1] - pf[i][1]).length()
		for e in 2:
			var n: Vector2 = n0 if e == 0 else n1; var q = pf[i + e]
			for j in seg + 1: var a := TAU * j / seg; st.set_color(Color(0 if dl < .045 else 1, 1, 1)); st.set_normal(Vector3(cos(a) * n.x, n.y, sin(a) * n.x)); st.set_uv(Vector2(float(j) / seg, (L + dl * e) * .01)); st.add_vertex(Vector3(cos(a) * q[0], q[1], sin(a) * q[0]))
		for j in seg: for k in [b + j, b + j + seg + 1, b + j + 1, b + j + 1, b + j + seg + 1, b + j + seg + 2]: st.add_index(k)
		b += (seg + 1) * 2; L += dl
	return st.commit()
static func tube(pts: Array, r, seg := 12, uvs := .01) -> ArrayMesh:
	## r: one radius, or one per point
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var L := 0.0; var s := Vector3.ZERO; var n := pts.size()
	for i in n:
		var d: Vector3 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if s == Vector3.ZERO: s = d.cross(Vector3.RIGHT if absf(d.y) > .9 else Vector3.UP).normalized()
		s = (s - d * s.dot(d)).normalized(); var u := s.cross(d); var rr: float = r[i] if r is Array else r
		if i > 0: L += pts[i].distance_to(pts[i - 1])
		for j in seg + 1: var a := TAU * j / seg; var nn := s * cos(a) + u * sin(a); st.set_color(Color.WHITE); st.set_normal(nn); st.set_uv(Vector2(float(j) / seg, L * uvs)); st.set_uv2(Vector2(pts[i].y, 0)); st.add_vertex(pts[i] + nn * rr)
	for i in n - 1:
		for j in seg: var a := i * (seg + 1) + j; for k in [a, a + 1, a + seg + 1, a + 1, a + seg + 2, a + seg + 1]: st.add_index(k)
	st.generate_tangents(); return st.commit()
static func curve(ps: Array, n := 24, bend := .3) -> Array:
	var c := Curve3D.new()
	for i in ps.size(): var h: Vector3 = (ps[mini(i + 1, ps.size() - 1)] - ps[maxi(i - 1, 0)]) * bend * .5; c.add_point(ps[i], -h, h)
	var o := []; for i in n + 1: o.append(c.sample_baked(c.get_baked_length() * i / n, true))
	return o
static func ring(R: float, w: float, hh: float, r := .02) -> ArrayMesh: return lathe([[R - w, -hh + r], [R - w + r, -hh], [R - r, -hh], [R, -hh + r], [R, hh - r], [R - r, hh], [R - w + r, hh], [R - w, hh - r], [R - w, -hh + r]], 56)
static func cyl(r: float, h: float, b := .02, seg := 32) -> ArrayMesh: return lathe([[.0, -h / 2], [r - b, -h / 2], [r, -h / 2 + b], [r, h / 2 - b], [r - b, h / 2], [.0, h / 2]], seg)
static func rivet(r := .055) -> ArrayMesh: return lathe([[r, 0], [r * .92, r * .35], [r * .62, r * .62], [0, r * .74]], 8)
static func bolt(r := .07) -> ArrayMesh: return lathe([[r * 1.25, 0], [r * 1.25, r * .25], [r, r * .25], [r, r * .95], [r * .8, r * 1.1], [0, r * 1.1]], 6)
static func X(p: Vector3, up := Vector3.UP, sc := 1.0) -> Transform3D: return Transform3D(Basis(Quaternion(Vector3.UP, up.normalized())) if up.normalized().dot(Vector3.UP) > -.999 else Basis(Vector3.RIGHT, PI), p).scaled_local(Vector3.ONE * sc)
static func around(R: float, n: int, y := 0.0, face := true) -> Array:
	var o := []; for i in n: var a := TAU * i / n; var d := Vector3(cos(a), 0, sin(a)); o.append(X(d * R + Vector3.UP * y, d if face else Vector3.UP))
	return o
static func merge(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); for p in parts: st.append_from(p[0], 0, p[1])
	return st.commit()
