class_name Wilds extends RefCounted
## The endless land as pure numbers: how high it is, what kind of land it is and where the trails run, for any spot and any seed.
## The same seed always gives the same land, in any order and from any thread.
enum { MEADOW, PINE, AUTUMN, BLOSSOM, DEAD, DESERT }
const NAMES := ["Meadow", "Pine forest", "Autumn wood", "Blossom wood", "Dead wood", "Desert"]
const SIZE := 64.0             # one chunk of land, in metres
const N := 48                  # squares along one side of a chunk, up close
const STEP := SIZE / N
# tune the shape of the land here
const ROLL := 4.5              # small bumps, metres up and down
const HILLS := 30.0            # wide hills and valleys
const PEAKS := 85.0            # the highest mountains, where there are any
const MESA := 13.0             # height of one desert terrace
const COLD := -.13             # below this it is pine country
const HOT := .17               # above this it is desert
const DRY := -.05             # below this, woods turn to autumn
const LUSH := .15              # above this, blossom woods
const BARREN := -.13           # cold and drier than this, trees die
const MARK := 56.0             # one landmark (outcrop, spires, old tree) at most in each square this wide
const GIANT := 250.0           # one giant rock at most in each square this wide
const CAMP := 180.0            # one skeleton camp at most in each square this wide
const CAMP_R := 11.0           # the room a camp takes
var seed_ := 0
var _camps := {}               # the only thing worked out just once, since finding level ground takes a while
var _lock := Mutex.new()
var _roll := _noise(.02, 5)
var _hill := _noise(.0042, 3)
var _mask := _noise(.0017, 2)
var _ridge := _noise(.0034, 3)
var _warm := _noise(.0015, 4)
var _wet := _noise(.0018, 4)
var _path := _noise(.0036, 2)
var _patch := _noise(.034, 3)

func _init(s: int):
	seed_ = s; var k := 0
	for n in [_roll, _hill, _mask, _ridge, _warm, _wet, _path, _patch]: k += 1; n.seed = hash(Vector2i(s, k))
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
static func _noise(freq: float, oct: int) -> FastNoiseLite: var n := FastNoiseLite.new(); n.frequency = freq; n.fractal_octaves = oct; return n
## Dice that always fall the same way for one square of one grid. salt: which grid.
func dice(salt: int, c: Vector2i) -> RandomNumberGenerator: var r := RandomNumberGenerator.new(); r.seed = hash(Vector4i(seed_, salt, c.x, c.y)); return r

## 0 in the lowlands, 1 where mountains (or mesas, in the desert) stand
func rugged(x: float, z: float) -> float: return smoothstep(.06, .30, _mask.get_noise_2d(x, z))
## x: height, y: desert from 0 to 1, z: how warm, w: how wet
func probe(x: float, z: float) -> Vector4:
	var warm := _warm.get_noise_2d(x, z); var wet := _wet.get_noise_2d(x, z); var de := smoothstep(HOT, HOT + .035, warm - wet * .5)
	var roll := _roll.get_noise_2d(x, z); var y := roll * ROLL + _hill.get_noise_2d(x, z) * HILLS; var m := rugged(x, z); var up := 0.0
	if m > 0: up = (_ridge.get_noise_2d(x, z) * .5 + .5); up = up * up * PEAKS * m
	if de > 0:
		var u := (x * .82 + z * .36) * .105 + _roll.get_noise_2d(x * .6 + 90, z * .6) * 2.6; var dune := y * .5 + 2.6 * pow(1.0 - absf(sin(u)), 1.4) * (1 - m) - .4 # dunes, sharp along the crest
		var k := up * .8 / MESA; var mesa := (floorf(k) + smoothstep(.70, 1.0, k - floorf(k))) * MESA; y = lerpf(y + up, dune + mesa, de)
	else: y += up
	return Vector4(y, de, warm, wet)
func height(x: float, z: float) -> float: return probe(x, z).x
## The height of the drawn and solid ground, which is flat between the corners of its triangles
func surface(x: float, z: float) -> float:
	var i := floorf(x / STEP); var j := floorf(z / STEP); var u := x / STEP - i; var v := z / STEP - j; var b := height((i + 1) * STEP, j * STEP); var c := height(i * STEP, (j + 1) * STEP)
	if u + v < 1: var a := height(i * STEP, j * STEP); return a + u * (b - a) + v * (c - a)
	var d := height((i + 1) * STEP, (j + 1) * STEP); return d + (1 - u) * (c - d) + (1 - v) * (b - d)
## How level the ground is: 1 flat, .7 is 45 degrees
func level(x: float, z: float) -> float: return Vector3(height(x - 1.5, z) - height(x + 1.5, z), 3.0, height(x, z - 1.5) - height(x, z + 1.5)).normalized().y
## What grows here. blur: shifts the borders a little, so two kinds of land grow into each other
func biome(q: Vector4, blur := 0.0) -> int:
	if q.y > .5 + blur * 8: return DESERT
	var warm := q.z + blur; var wet := q.w - blur
	if warm < COLD: return DEAD if wet < BARREN else PINE
	if wet > LUSH: return BLOSSOM
	return AUTUMN if wet < DRY else MEADOW
## The colour the meadow paint is tinted with (half strength), and in alpha how bare the soil is
func tint(q: Vector4) -> Color:
	var cold := 1 - smoothstep(COLD - .025, COLD + .025, q.z); var c := Color(1, 1, 1, 0)
	c = c.lerp(Color(1.42, .98, .56, .0), 1 - smoothstep(DRY - .025, DRY + .025, q.w)); c = c.lerp(Color(1.12, .90, 1.18, .0), smoothstep(LUSH - .025, LUSH + .025, q.w))
	var n := Color(.74, .94, .92, .0).lerp(Color(.92, .78, .86, .45), 1 - smoothstep(BARREN - .025, BARREN + .025, q.w)); c = c.lerp(n, cold); return Color(c.r * .5, c.g * .5, c.b * .5, c.a)
## 1 in the middle of a trodden trail, 0 off it. Trails wind along a line where slow noise crosses zero, so they never end
func trail(x: float, z: float) -> float:
	var n := _path.get_noise_2d(x, z); if absf(n) > .035: return 0.0
	var g := Vector2(_path.get_noise_2d(x + 1, z) - n, _path.get_noise_2d(x, z + 1) - n).length(); var w := 1.5 + _roll.get_noise_2d(x * 6, z * 6) * .9
	return (1 - smoothstep(w * .55, w * 1.35, absf(n) / maxf(g, .0012))) * (1 - smoothstep(.2, .6, rugged(x, z)))
func patch(x: float, z: float) -> float: return _patch.get_noise_2d(x, z)
func off_trail(p: Vector2, rad: float) -> bool:
	if trail(p.x, p.y) > .1: return false
	for ring: float in [.5, 1.0]: for k in 8: var o := Vector2.from_angle(k * TAU / 8) * rad * ring; if trail(p.x + o.x, p.y + o.y) > .1: return false
	return true

## Giant rocks that can be seen from far away, or {}
func giant(c: Vector2i) -> Dictionary:
	var r := dice(1, c); if r.randf() > .62: return {}
	var p := (Vector2(c) + Vector2(r.randf_range(.2, .8), r.randf_range(.2, .8))) * GIANT; var s := r.randf_range(7.5, 12.5)
	if not off_trail(p, s * 2.0): return {}
	var sand := biome(probe(p.x, p.y)) == DESERT; var spire := sand and r.randf() < .5
	return {"p": p, "kind": "giant", "name": "Spire_%d" % [2, 3, 7][r.randi() % 3] if spire else "Rock_Medium_%d" % r.randi_range(1, 3), "s": s * (.8 if spire else 1.0), "r": s * 2.1 + 2, "sand": sand, "dice": r.randi()}
## Skeleton camps, on the most level spot of their square, or {} if there is none
func camp(c: Vector2i) -> Dictionary:
	_lock.lock(); var known = _camps.get(c); _lock.unlock(); if known != null: return known
	var r := dice(7, c); var out := {}; var best := 2.6 # metres the ground may go up and down across a camp
	if r.randf() < .85:
		for i in 24:
			var p := (Vector2(c) + Vector2(r.randf_range(.12, .88), r.randf_range(.12, .88))) * CAMP; if rugged(p.x, p.y) > .25 or not off_trail(p, 7.0): continue
			var lo := height(p.x, p.y); var hi := lo; for k in 8: var o := p + Vector2.from_angle(k * TAU / 8) * 8.5; var h := height(o.x, o.y); lo = minf(lo, h); hi = maxf(hi, h)
			if hi - lo >= best: continue
			var g := Vector2i((p / GIANT).floor()); var clear := true
			for x in range(-1, 2): for y in range(-1, 2): var o := giant(g + Vector2i(x, y)); if o and p.distance_to(o.p) < o.r + CAMP_R: clear = false
			if clear: best = hi - lo; out = {"p": p, "kind": "camp", "r": CAMP_R, "cell": c}
		if out: out.dice = r.randi()
	_lock.lock(); _camps[c] = out; _lock.unlock(); return out
## Every camp whose middle is this close
func camps_near(p: Vector2, rad: float) -> Array:
	var o := []; var a := Vector2i(((p - Vector2.ONE * rad) / CAMP).floor()); var b := Vector2i(((p + Vector2.ONE * rad) / CAMP).floor())
	for x in range(a.x, b.x + 1): for y in range(a.y, b.y + 1): var c := camp(Vector2i(x, y)); if c and p.distance_to(c.p) < rad: o.append(c)
	return o
## Landmarks: rocks to climb, sandstone spires and old twisted trees, or {}
func landmark(c: Vector2i) -> Dictionary:
	var r := dice(2, c); var p := (Vector2(c) + Vector2(r.randf_range(.22, .78), r.randf_range(.22, .78))) * MARK; var b := biome(probe(p.x, p.y)); var k := r.randf(); var kind := ""; var high := rugged(p.x, p.y) > .4
	match b:
		DESERT: kind = "spires" if k < .55 else "rocks" if k < .75 else ""
		BLOSSOM: kind = "tree" if k < .85 else "rocks"
		PINE, DEAD: kind = "rocks" if k < .40 else "tree" if k < .46 else ""
		_: kind = "rocks" if k < .32 else "tree" if k < .55 else ""
	if high and b != DESERT: kind = "rocks" if k < .7 else ""
	if kind == "" or kind != "rocks" and level(p.x, p.y) < .86: return {}
	var s := r.randf_range(.85, 1.2) if kind == "tree" else r.randf_range(2.8, 4.8) if kind == "spires" else r.randf_range(2.4, 5.4); var rad: float = 5.0 * s if kind == "tree" else s * 2.4
	if not off_trail(p, 2.5 if kind == "tree" else s * 1.8): return {}
	var g := Vector2i((p / GIANT).floor()); for x in range(-1, 2): for y in range(-1, 2): var o := giant(g + Vector2i(x, y)); if o and p.distance_to(o.p) < o.r + rad: return {}
	if not camps_near(p, rad + CAMP_R).is_empty(): return {}
	return {"p": p, "kind": kind, "s": s, "r": rad, "biome": b, "sand": b == DESERT, "dice": r.randi()}
## Every giant, landmark and camp that touches a square of land
func marks(at: Rect2) -> Array:
	var o := []; var wide := at.grow(34.0)
	for q in [[GIANT, giant], [MARK, landmark], [CAMP, camp]]:
		var a := Vector2i((wide.position / q[0]).floor()); var b := Vector2i((wide.end / q[0]).floor())
		for x in range(a.x, b.x + 1): for y in range(a.y, b.y + 1): var m: Dictionary = q[1].call(Vector2i(x, y)); if m and at.grow(m.r).has_point(m.p): o.append(m)
	return o

## A good place to begin: level meadow beside a trail, as close to the middle of the map as there is one
func start() -> Vector2:
	for i in 4000:
		var p := Vector2.from_angle(i * 2.4) * sqrt(i) * 14.0; var q := probe(p.x, p.y)
		if biome(q) == MEADOW and trail(p.x, p.y) > .8 and level(p.x, p.y) > .97 and marks(Rect2(p, Vector2.ZERO)).is_empty() and camps_near(p, 50).is_empty(): return p
	return Vector2.ZERO
