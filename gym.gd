class_name Gym extends RefCounted
## High above the world and only there while testing: ledges, gaps, a wall jump alley, a rope and a zipline, all of known size.
const CX := -20.0
const Y := 300.0           # the test floor
const T := Y + 8.7         # height of the middle platforms
const P := T + 9.5         # height of the top platform
static func build(w):
	var block := func(c: Vector3, s: Vector3): var b := BoxShape3D.new(); b.size = s; w.body(b, Transform3D(Basis(), c - Vector3(0, s.y * .5, 0))) # c is the middle of the top
	var y := Y; var i := 0
	for up in [1.8, 2.1, 2.3, 2.5]: y += up; block.call(Vector3(CX, y, -2.0 - 4.0 * i), Vector3(7, y - Y + 6, 4)); i += 1 # ledges: jump and hold forward to climb
	block.call(Vector3(CX, T, -25.5), Vector3(7, 26, 6)); block.call(Vector3(CX, T, -45.5), Vector3(7, 28, 14)) # gaps of 6.5 m and 10 m
	for s in [-1, 1]: block.call(Vector3(CX + s * 2.6, P + 2.0, -47.5), Vector3(1.2, 11.5, 10)) # the alley, 4 m wide
	block.call(Vector3(CX, P, -57.0), Vector3(12, 40, 9))
	w.pipe([Vector3(CX + 6.5, Y + .4, -57), Vector3(CX + 6.5, P + 1.6, -57)], true); w.pipe([Vector3(CX + 3, P + 2.75, -59), Vector3(CX + 30, P - 3, -59), Vector3(CX + 62, Y + 2.75, -59)], false)
