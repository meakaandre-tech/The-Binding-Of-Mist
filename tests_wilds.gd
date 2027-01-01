extends Node
## Checks of the endless land: godot --headless --fixed-fps 120 --path . wilds.tscn -- seed=7 wildstest
## Pictures: the same without --headless, with wildsshots. A map from above in any seed: wildsmap. They are saved in /tmp
var world
var mode := ""
var p: Player
var fails := 0
func f(n := 1): for i in n: await get_tree().physics_frame
func ok(n: String, c: bool, d: Variant = ""): print(("PASS  " if c else "FAIL  ") + n + "   " + str(d)); if not c: fails += 1
func _ready():
	p = world.player; world.hud.help.visible = false; await f(4)
	if _old >= 0: _again()
	elif "map" in mode: _map(); get_tree().quit()
	elif "shots" in mode: _shots()
	else: _test()
## The closest place to the middle with this kind of land all round
func find(b: int, rugged := false, skip := 0) -> Vector2:
	var L: Wilds = world.land
	for i in 9000:
		var q := Vector2.from_angle(i * 2.4) * sqrt(i) * 30.0
		if [Vector2.ZERO, Vector2(70, 0), Vector2(-70, 0), Vector2(0, 70), Vector2(0, -70)].all(func(o): return L.biome(L.probe(q.x + o.x, q.y + o.y)) == b) and (L.rugged(q.x, q.y) > .8) == rugged: skip -= 1; if skip < 0: return q
	return Vector2.INF
## The spot nearby with the most room around it
func _clear(q: Vector2) -> Vector2:
	var best := q; var most := 0.0; var all := []; for c in world.chunks.values(): if c.fine: for t in c.trees: if t[0].distance_to(q) < 60: all.append(t[0])
	for i in 120:
		var o := q + Vector2.from_angle(i * 2.4) * sqrt(i) * 3; var room := 7.0; for t in all: room = minf(room, o.distance_to(t))
		if room > most + .5: most = room; best = o
	return best
func _map():
	var L: Wilds = world.land; var S := 480; var im := Image.create(S, S, false, Image.FORMAT_RGB8); var share := [0, 0, 0, 0, 0, 0]; var hi := -INF; var lo := INF; var flat := 0; var M := 6.0
	var C := [Color(.45, .78, .35), Color(.12, .45, .42), Color(.95, .60, .22), Color(.80, .52, .90), Color(.52, .44, .52), Color(.97, .78, .46)]
	for y in S: for x in S:
		var w := (Vector2(x, y) - Vector2.ONE * S * .5) * M; var q := L.probe(w.x, w.y); var b := L.biome(q); share[b] += 1; hi = maxf(hi, q.x); lo = minf(lo, q.x); var e := L.height(w.x + M, w.y + M) - q.x; flat += int(L.level(w.x, w.y) > .8) if x % 4 == 0 and y % 4 == 0 else 0
		im.set_pixel(x, y, (C[b] as Color) * clampf(.85 - e * .05, .35, 1.25) if L.trail(w.x, w.y) < .2 else Color(.42, .27, .2))
	im.save_png("/tmp/wilds_map_%d.png" % L.seed_); print("MAP %d  %s  height %.0f to %.0f  walkable %.0f%%" % [L.seed_, range(6).map(func(i): return "%s %d%%" % [Wilds.NAMES[i], share[i] * 100 / (S * S)]), lo, hi, flat * 1600.0 / (S * S)])
func _shots():
	RenderingServer.render_loop_enabled = false; world.hud.visible = false; world.weapons.process_mode = PROCESS_MODE_DISABLED; for n in p.cam.get_children(): if n is Node3D: n.visible = false
	world.own.process_mode = PROCESS_MODE_DISABLED; world.own.visible = false; p.set_physics_process(false); world.set_physics_process(false)
	var V := [["start", world._start, 0.0, 0]]; for b in 6: V.append([Wilds.NAMES[b].get_slice(" ", 0).to_lower(), find(b), 1.0, 0])
	var near: Array = world.land.camps_near(world._start, 900).filter(func(c): return c.p.distance_to(world._start) > 300); V.append(["camp", near[0].p + Vector2(9, 12), 0.0, 0])
	V.append(["mountain", find(Wilds.PINE, true), 2.0, 0]); V.append(["mesa", find(Wilds.DESERT, true), 2.0, 0]); V.append(["sunset", find(Wilds.AUTUMN, false, 3), 4.0, 1]); V.append(["night", find(Wilds.PINE, false, 3), 4.0, 2])
	for v in V:
		if mode.length() > 10 and not v[0] in mode: continue
		if v[1] == Vector2.INF: print("no ", v[0]); continue
		world.settle(v[1]); world.set_time(v[3]); if v[0] not in ["start", "camp"]: v[1] = _clear(v[1])
		p.global_position = Vector3(v[1].x, world.hgt(v[1].x, v[1].y) + 1.5, v[1].y); p.head.position.y = 1.65
		# look where the view is open: the heading whose ground stays lowest
		var best := INF
		for k in 24:
			var a := k * TAU / 24; var d := Vector2(-sin(a), -cos(a)); var up := -INF
			for s in [8, 20, 40, 80]: up = maxf(up, (world.hgt(v[1].x + d.x * s, v[1].y + d.y * s) - p.global_position.y) / s)
			var bad := absf(up - .02) + absf(angle_difference(a, v[2])) * .03; if bad < best: best = bad; p.rotation.y = a
		if v[0] == "camp": world._watch_camps(v[1], 0); p.rotation.y = atan2(9, 12); await f(60)
		p.head.rotation.x = .03; await get_tree().process_frame; RenderingServer.render_loop_enabled = true; for z in 3: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/wilds_%s.png" % v[0]); print("SHOT %s at %s  k tris %d draws %d" % [v[0], v[1].round(), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]); RenderingServer.render_loop_enabled = false
	get_tree().quit()
func _test():
	var L: Wilds = world.land; var M := Wilds.new(L.seed_); var same := true; var other := Wilds.new(L.seed_ + 1); var differs := false
	for i in 200: var q := Vector2.from_angle(i) * i * 40; same = same and M.probe(q.x, q.y) == L.probe(q.x, q.y); differs = differs or absf(other.height(q.x, q.y) - L.height(q.x, q.y)) > 2
	ok("The same seed gives the same land, another seed another", same and differs)
	var seen := {}; var t0 := Time.get_ticks_msec(); var n := 0; var wrong := []; var twice := true
	for v in range(10): # every kind of land, made piece by piece
		var q := find(v % 6 if v < 6 else [Wilds.PINE, Wilds.DESERT, Wilds.DESERT, Wilds.DESERT][v - 6], v in [6, 7], maxi(0, v - 7) * 40); if q == Vector2.INF: wrong.append("no " + str(v)); continue
		for x in 3: for y in 3:
			var at := Vector2i((q / Wilds.SIZE).floor()) + Vector2i(x - 1, y - 1); var c := WildsChunk.new(world.parts, at); var a := c.make_fine(); var b := c.make_near(); n += 1
			for k in c.count: seen[k] = seen.get(k, 0) + c.count[k]
			for t in c.trees: if L.trail(t[0].x, t[0].y) > .3 or L.giant(Vector2i((t[0] / Wilds.GIANT).floor())).get("p", Vector2.INF).distance_to(t[0]) < 8: wrong.append(t)
			if x == 1 and y == 1: var c2 := WildsChunk.new(world.parts, at); c2.make_fine().free(); twice = twice and c2.trees == c.trees and c2.feet == c.feet
			a.free(); b.free()
	for i in 300: # the last few kinds can take some looking for
		if seen.size() == world.nature.info.size(): break
		var q := find([Wilds.BLOSSOM, Wilds.DESERT][i % 2], false, i * 3); if q == Vector2.INF: continue
		var c := WildsChunk.new(world.parts, Vector2i((q / Wilds.SIZE).floor())); c.make_fine().free(); n += 1; for k in c.count: seen[k] = seen.get(k, 0) + c.count[k]
	print("      %d chunks, %.0f ms each on one thread" % [n, float(Time.get_ticks_msec() - t0) / n])
	ok("Trees keep off the trails and out of the giant rocks", wrong.is_empty(), wrong.slice(0, 4)); ok("A chunk grows the same things every time", twice)
	var missing: Array = world.nature.info.keys().filter(func(k): return not seen.has(k)); ok("Every natural model in the game grows somewhere", missing.is_empty(), "%d kinds, %d things, missing %s" % [seen.size(), seen.values().reduce(func(a, b): return a + b, 0), missing])
	# run a long way in a straight line, faster than any sprint, and never leave the ground behind
	var o := p.global_position; var low := 0; var worst := 0; var late := 0; var when := []; var slow := []; var frames := 0
	var dir := Vector2(.8, .6); p.set_physics_process(false)
	for i in 120 * 20: # 20 seconds at 25 m/s, no faster than a real second, or the land would have no time to be made
		var q := Vector2(o.x, o.z) + dir * 25.0 * i / 120.0; p.global_position = Vector3(q.x, world.hgt(q.x, q.y) + .1, q.y); if not world._solid(WildsChunk_at(q)): late += 1; when.append(i)
		var b := Time.get_ticks_usec(); await f(); if i > 10: worst = maxi(worst, Time.get_ticks_usec() - b); slow.append(Time.get_ticks_usec() - b); OS.delay_usec(maxi(0, 8333 - (Time.get_ticks_usec() - b)))
		frames += 1
	slow.sort(); print("      late at %s. Frames: half under %.1f ms, 99%% under %.1f ms, %d over 16 ms" % [when, slow[slow.size() / 2] / 1000.0, slow[slow.size() * 99 / 100] / 1000.0, slow.filter(func(x): return x > 16000).size()])
	ok("The land is there before you are, at 25 m/s", late == 0, "%d late of %d, slowest frame %.0f ms, %d chunks and %d squares of grass kept" % [late, frames, worst / 1000.0, world.chunks.size(), world.grass.size() / 2])
	p.set_physics_process(true); var fell := 0; var tried := 0; var deep := []
	for b in 6:
		var c := find(b); if c == Vector2.INF: continue
		for i in 6:
			var q := c + Vector2.from_angle(i) * 9 * i; world.settle(q, 0); p.teleport(Vector3(q.x, world.hgt(q.x, q.y) + 30, q.y), 0)
			for k in 1500: await f(); if k > 3 and p.grounded(): break # a long slide down a cliff is fine
			tried += 1; var g: Vector3 = p.global_position; if g.y < world.hgt(g.x, g.z) - .3 or not p.grounded(): fell += 1; deep.append([q, "ends %.1f m above the ground, level %.2f, %.1f m/s" % [g.y - world.hgt(g.x, g.z), L.level(g.x, g.z), p.velocity.length()]])
	ok("Solid ground in every kind of land", fell == 0 and tried == 36, "%d spots %s" % [tried, deep])
	p.teleport(Vector3(world._start.x, world.hgt(world._start.x, world._start.y) + .3, world._start.y), 0); await f(30); var from := p.global_position; Input.action_press("fwd"); await f(120 * 4); Input.action_release("fwd"); ok("You can walk about", from.distance_to(p.global_position) > 12 and p.grounded(), "%.0f m in 4 s" % from.distance_to(p.global_position))
	await _camps()
	_fails = fails; _old = L.seed_; Input.action_press("newland"); await get_tree().create_timer(9).timeout; ok("G makes another land", false); get_tree().quit(1) # this node goes with the old land, and a new one picks up in _again
func _camps():
	var L: Wilds = world.land; var S: Vector2 = world._start; var all := L.camps_near(S, 900); all.sort_custom(func(a, b): return a.p.distance_to(S) < b.p.distance_to(S)); var bad := []
	for n in 12 * 9:
		var c: Dictionary = all[mini(n / 9, all.size() - 1)]; var ch := n % 9; var w := WildsChunk.new(world.parts, Vector2i((c.p / Wilds.SIZE).floor()) + Vector2i(ch % 3 - 1, ch / 3 - 1)); w.make_fine().free()
		for t in w.trees: if t[0].distance_to(c.p) < 10: bad.append(t)
		for q in w.feet: if Vector2(q.x, q.y).distance_to(c.p) - q.z < 8 and Vector2(q.x, q.y) != c.p: bad.append(q)
	var far: Array = all.filter(func(c): return c.p.distance_to(S) > 600)
	ok("Camps stand on open ground, not on top of the start", bad.is_empty() and all.size() > 8 and all[0].p.distance_to(S) >= 50, "%d within 900 m, the closest at %.0f m, %s" % [all.size(), all[0].p.distance_to(S), bad.slice(0, 3)])
	ok("Further out they are stronger", world._who(all[0]).size() < world._who(far[0]).size(), "%s, then %s" % [world._who(all[0]), world._who(far[0])])
	var P: Vector2 = all[0].p; var key: Vector2i = all[0].cell; var go := func(d: float): var q := P + Vector2(d, 0); world.settle(q, 0); p.teleport(Vector3(q.x, world.hgt(q.x, q.y) + .3, q.y), 0)
	p.set_physics_process(false); go.call(40.0); var slow := 0; for i in 240: var b := Time.get_ticks_usec(); await f(); slow = maxi(slow, Time.get_ticks_usec() - b)
	for i in 2000:
		if world._held.has(key) and world._held[key]._queue.is_empty(): break
		await f()
	var k: Camp = world._held.get(key); ok("A camp is there when you come near", k != null and k.left() == world._who(all[0]).size(), "slowest frame %.0f ms" % (slow / 1000.0)); if k == null: return
	var sunk: Array = k.members.filter(func(g): return g.global_position.y < world.hgt(g.global_position.x, g.global_position.z) - .3); ok("Its skeletons stand on the ground", sunk.is_empty())
	for g in k.members.duplicate(): g.hit(999, Vector3.ZERO, true)
	await f(4); var wait: float = world._gone.get(key, 0.0) - world._clock; ok("Clearing it starts the wait", k.cleared and wait > 59 and wait < 120, "%.0f s" % wait)
	go.call(400.0); await f(30); var away: bool = not world._held.has(key); go.call(40.0); for i in 2000: await f(); if world._held.has(key): break # the far side of the camp may still be on its way
	await f(20); k = world._held.get(key); ok("It stays cleared when you leave and return", away and k != null and k.left() == 0 and k.cleared)
	await f(int((world._gone[key] - world._clock) * 120) - 60); var early: int = world._held[key].left(); await f(90); k = world._held[key]; ok("The skeletons rise again after a minute or two", early == 0 and k.left() == world._who(all[0]).size() and not k.cleared and k.members.all(func(g): return g.asleep))
	go.call(6.0); await f(400); ok("They wake when you walk in", k.awake and k.members.any(func(g): return not g.asleep or g.state != Skeleton.G.IDLE)); world._make_camps(); await f(60); ok("Starting over leaves one of each camp", world.camps.size() == world._held.size() and world._held.has(key)); p.hp = 100; p.set_physics_process(true); go.call(45.0); await f(20)
static var _old := -1
static var _fails := 0
func _again():
	Input.action_release("newland"); fails = _fails; await f(60); ok("G makes another land to stand on", world.land.seed_ != _old and world._solid(world.chunk_of(p.global_position)) and p.grounded(), "%d, then %d" % [_old, world.land.seed_])
	print("FAILED: %d" % fails); get_tree().quit(1 if fails else 0)
func WildsChunk_at(q: Vector2) -> Vector2i: return Vector2i((q / Wilds.SIZE).floor())
