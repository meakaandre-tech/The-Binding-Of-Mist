extends "res://world.gd"
## The endless land to walk in: the same game as world.gd, but the ground and everything that grows is made from a seed while you move.
## Open wilds.tscn and press F6. G makes another land. Start with `-- seed=123` for a certain one.
## The land itself is in wilds.gd, with where the camps are, and what stands on it in wilds_chunk.gd.
const NEAR := 2                # solid ground and small plants this many chunks away
const FINE := 4                # trees and rocks
const FAR := 11                # only the shape of the land
const LAWN := 92.0             # grass, in metres
const JOBS := 4                # at most this many pieces are made at the same moment
const SPEND := 3000            # microseconds of each frame for hanging finished pieces in the world
const BACK := [60.0, 120.0]    # a cleared camp comes back after this many seconds, somewhere in between
const CAMP_IN := 110.0         # metres at which a camp is built, and at which it's taken away again
const CAMP_OUT := 130.0
# who holds a camp: up to how far from the start, how many, and which kinds (see arsenal.gd). The first one on the list always leads
const HOLD := [[260.0, [3, 4], [0, 1, 2, 0]], [600.0, [4, 6], [3, 0, 1, 2, 5, 6]], [INF, [6, 8], [4, 3, 0, 1, 2, 5, 6, 7, 8]]]
static var next := -1          # the seed G picked

var land: Wilds
var parts: WildsChunk.Shared
var chunks := {}
var _jobs := {}                # task -> what to do when it's done
var _rings: Array[Vector2i] = []
var _here := Vector2i(1 << 20, 0)
var _start := Vector2.ZERO

func _zones(): # runs before anything is built
	var s := next if next >= 0 else randi() % 100000
	for a in OS.get_cmdline_user_args(): if a.begins_with("seed=") and next < 0: s = int(a.trim_prefix("seed="))
	land = Wilds.new(s); _start = land.start(); tx.north_mist = 0.0; zone_img = Image.create(1, 1, false, Image.FORMAT_RGB8)
func hgt(x: float, z: float) -> float: return land.surface(x, z)
func desert(x: float, z: float) -> float: return land.probe(x, z).y
func trail(x: float, z: float) -> float: return land.trail(x, z)
func make_camp(_i: int): pass
func _make_camps(): # start over: everyone is back where they belong
	for c in camps: c.queue_free()
	camps = []; _held = {}; _gone = {}
	if _camp_n == 0: for c in land.camps_near(_start, 400).slice(0, 1): _raise(c, false); _drop(c.cell) # loads the skeletons and their weapons now, so the first camp you meet doesn't stutter
func _who(c: Dictionary) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = c.dice; var far: float = c.p.distance_to(_start); var h: Array = HOLD.filter(func(x): return far < x[0])[0]; var o := [h[2][0]]
	while o.size() < r.randi_range(h[1][0], h[1][1]): o.append(h[2][r.randi_range(1, h[2].size() - 1)])
	return o
func _raise(c: Dictionary, again: bool):
	var n := Camp.new(); n.world = self; n.ci = _camp_n; _camp_n += 1; n.buried = again; n.gently = true; n.won = "Camp cleared! They will rise again in a minute or two."
	add_child(n); n.build(c.p, _who(c), c.dice); camps.append(n); _held[c.cell] = n
func _drop(k: Vector2i): var n: Camp = _held[k]; camps.erase(n); n.queue_free(); _held.erase(k)
## Builds the camps you come near, and brings back the ones you cleared. At most one each time, so nothing stutters
func _watch_camps(p: Vector2, dt: float):
	_clock += dt
	for k in _held.keys():
		var n: Camp = _held[k]; if n.cleared and not _gone.has(k): _gone[k] = _clock + randf_range(BACK[0], BACK[1])
		if Vector2(n.global_position.x, n.global_position.z).distance_to(p) > CAMP_OUT: _drop(k)
	for k in _gone.keys():
		if _clock < _gone[k]: continue
		_gone.erase(k); if not _held.has(k): continue
		_drop(k); _raise(land.camp(k), true); sfx.at("bones", camps[-1].global_position + Vector3.UP, .9)
		if camps[-1].global_position.distance_to(player.global_position) < 45: hud.toast("The skeletons rise again!")
		return
	for c in land.camps_near(p, CAMP_IN):
		if _held.has(c.cell) or not [Vector2(-9, -9), Vector2(9, -9), Vector2(-9, 9), Vector2(9, 9)].all(func(o): return _solid(Vector2i(((c.p + o) / Wilds.SIZE).floor()))): continue
		_raise(c, false); if _gone.has(c.cell): camps[-1].catch_up(range(16)) # you cleared it a moment ago
		return
var _held := {}                # square -> the camp that stands there now
var _gone := {}                # square -> when it comes back
var _clock := 0.0
var _camp_n := 0
func _keys(): return super() + [["newland", [KEY_G]]]
func _build():
	nature = Nature.new(); nature.world = self; add_child(nature); nature.library(); parts = WildsChunk.Shared.make(nature, land)
	parts.ground = sh("wilds"); parts.grass = sh("grass"); parts.tuft = _tuft(2, 6, true); parts.tuft_far = _tuft(2, 3, false); parts.paint = (tx.ground_map as Texture2D).get_image(); if parts.paint.is_compressed(): parts.paint.decompress()
	for x in range(-FAR, FAR + 1): for y in range(-FAR, FAR + 1): if Vector2(x, y).length() <= FAR + .5: _rings.append(Vector2i(x, y))
	_rings.sort_custom(func(a, b): return a.length_squared() < b.length_squared())
	_mist_and_light(); settle(_start)
	for a in OS.get_cmdline_user_args(): if a.begins_with("wilds"): var t = load("res://tests_wilds.gd").new(); t.world = self; t.mode = a; add_child.call_deferred(t)
	(func(): env.volumetric_fog_enabled = false; hud.toast("Land %d. Press G for another" % land.seed_)).call_deferred() # the thick mist only hides the north edge of the other world, so it needn't cost anything here
func _mist_and_light():
	super(); for c in get_children(): if c is FogVolume: c.queue_free() # there is no north edge to hide here
func set_time(t: int) -> void: # thick enough to hide where the land stops being drawn, and lying deeper in the valleys
	super(t); env.fog_density = maxf(env.fog_density, .0042); env.fog_aerial_perspective = .55; env.fog_height = -6.0; env.fog_height_density = .035
func respawn(): player.teleport(Vector3(_start.x, hgt(_start.x, _start.y) + .3, _start.y), 0); settle(_start)
func _physics_process(d):
	if Inp.tap("night"): set_time(hour + 1)
	if Inp.tap("newland"): next = randi() % 100000; get_tree().reload_current_scene(); return
	var p := player.global_position; if p.y > 250: return
	var c: WildsChunk = chunks.get(chunk_of(p)); if c == null or c.near == null: settle(Vector2(p.x, p.z), 0)
	var g := hgt(p.x, p.z); if p.y < g - 4: player.teleport(Vector3(p.x, g + .5, p.z), player.rotation.y)
	_watch_camps(Vector2(p.x, p.z), d)
func _process(_d): _stream(Vector2(player.global_position.x, player.global_position.z))
func _exit_tree(): for t in _jobs: WorkerThreadPool.wait_for_task_completion(t); _jobs[t].call(false)

static func chunk_of(p: Vector3) -> Vector2i: return Vector2i(floori(p.x / Wilds.SIZE), floori(p.z / Wilds.SIZE))
func _job(work: Callable, done: Callable): var out := []; _jobs[WorkerThreadPool.add_task(func(): out.append(work.call()))] = func(keep: bool): done.call(out[0], keep)
func _far_away(c: Vector2i, rad: float) -> bool: return Vector2(c - _here).length() > rad
## Makes what should be there and isn't, closest first, and clears away what you left behind.
func _stream(p: Vector2, limit := JOBS, spend := SPEND):
	var t0 := Time.get_ticks_usec()
	for t in _jobs.keys():
		if Time.get_ticks_usec() - t0 > spend: break
		if WorkerThreadPool.is_task_completed(t): WorkerThreadPool.wait_for_task_completion(t); var f: Callable = _jobs[t]; _jobs.erase(t); f.call(true)
	var here := chunk_of(Vector3(p.x, 0, p.y)); if here != _here: _here = here; _tidy()
	if _jobs.size() >= limit: return
	for o in _rings:
		var k := _here + o; var d := o.length(); var c: WildsChunk = chunks.get(k)
		if c == null: c = WildsChunk.new(parts, k); chunks[k] = c
		if c.busy: continue
		if c.fine == null and d <= FINE + .5: _job_for(c, c.make_fine, "fine")
		elif c.far == null: _job_for(c, c.make_far, "far")
		elif c.fine and c.near == null and d <= NEAR + .5: _job_for(c, c.make_near, "near")
		elif c.fine and d <= NEAR + .5: _mow(c, p, limit)
		if _jobs.size() >= limit: return
func _job_for(c: WildsChunk, work: Callable, what: String):
	c.busy = true
	_job(work, func(n: Node3D, keep: bool):
		c.busy = false; if not keep: n.free(); return
		add_child(n)
		if what == "fine" and c.far: c.far.visible = false
		if what == "far" and c.fine: n.visible = false)
func _mow(c: WildsChunk, p: Vector2, limit: int):
	for i in 4: for j in 4:
		var q := Vector2i(i, j); var far := (c.org + (Vector2(q) + Vector2.ONE * .5) * 16).distance_to(p)
		if c.grass.has(q):
			if far > LAWN + 22 and c.grass[q] != null: for m in c.grass[q]: grass.erase(m); m.queue_free()
			if far > LAWN + 22 and c.grass[q] != null: c.grass.erase(q)
			continue
		if far > LAWN or _jobs.size() >= limit: continue
		var stands := []; for x in range(-1, 2): for y in range(-1, 2): var b: WildsChunk = chunks.get(c.at + Vector2i(x, y)); if b and b.fine: stands.append(b.feet)
		c.grass[q] = null
		_job(c.make_grass.bind(q, stands), func(ms: Array, keep: bool):
			if not keep: for m in ms: m.free()
			if not keep: return
			c.grass[q] = ms; var much: float = hud.opt("grass", 1.0) if hud else 1.0
			for m in ms: m.multimesh.visible_instance_count = int(m.multimesh.instance_count * much); m.visible = much > .01; add_child(m); grass.append(m))
func _tidy():
	for k in chunks.keys():
		var c: WildsChunk = chunks[k]; if c.busy or c.grass.values().has(null): continue
		if c.near and _far_away(k, NEAR + 1.5):
			c.drop_near(); for q in c.grass: for m in c.grass[q]: grass.erase(m); m.queue_free()
			c.grass = {}
		if c.fine and _far_away(k, FINE + 1.5) and c.far:
			c.fine.queue_free(); c.far.visible = true; var f := c.far; c = WildsChunk.new(parts, k); c.far = f; chunks[k] = c # the seed will grow the same things again
		if _far_away(k, FAR + 2): if c.far: c.far.queue_free()
		if _far_away(k, FAR + 2): chunks.erase(k)
## Waits until the land around a place is there. rad: how many chunks of solid ground; without it, everything
func settle(p: Vector2, rad := -1):
	while true:
		_stream(p, 16, 1 << 40)
		if _jobs.is_empty() or rad >= 0 and _rings.all(func(o): return o.length() > rad + .5 or _solid(_here + o)): return
		OS.delay_usec(300)
func _solid(k: Vector2i) -> bool: var c: WildsChunk = chunks.get(k); return c != null and c.near != null and c.near.is_inside_tree()
