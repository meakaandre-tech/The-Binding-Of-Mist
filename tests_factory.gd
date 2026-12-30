extends Node
## Factory checks. Started by tests.gd.
var t
var world
var p: Player
var F: Factory
var B: Builder
func at(x: float, z: float, yaw := 0.0) -> Transform3D: return B.spot("smelter", Vector3(x, 0, z), yaw)[0]
func sum(d: Dictionary) -> int:
	var s := 0
	for k in d: s += d[k]
	return s
func click(a: String): await t.tap(a); await t.f(2)
func look_at_point(q: Vector3): var d: Vector3 = q - p.cam.global_position; p.rotation.y = atan2(-d.x, -d.z); p.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
func run() -> bool:
	p = world.player; F = world.factory; B = world.builder; F.wipe(); F.bag = {"plate": 500, "rod": 500, "wood": 60, "coal": 60}; var bag0 := F.bag.duplicate()
	t.ok("Factory yard is level", absf(world.hgt(-8, 37) - world.hgt(9, 28)) < .6)
	var d: Dictionary = F.deposits[0]; var mn := F.place("miner", B.spot("miner", d.pos, 0)[0]); var sm := F.place("smelter", at(-8, 46)); var ws := F.place("workshop", at(0, 46, PI / 2)); var st := F.place("storage", at(8, 46, PI / 2)); var bu := F.place("burner", at(-2, 36))
	F.add_belt(mn, sm); F.add_belt(sm, ws); F.add_belt(ws, st); await t.sec(3)
	t.ok("Nothing runs without spark", mn.state == "No spark" and sum(mn.out) == 0, mn.state)
	F.add_pipe(bu, mn); F.add_pipe(mn, sm); F.add_pipe(sm, ws); await t.sec(1); t.ok("Burner needs wood", bu.state == "Needs wood" and mn.net.made == 0)
	F.use(bu); t.ok("Feeding the burner by hand", bu.n(bu.store, "wood") == 30 and F.bag.wood == 30)
	await t.sec(20); var i0: int = ws.t * 0 + sum(sm.store); await t.sec(100); var plates: int = st.n(st.store, "plate"); t.ok("Ore becomes plates in storage", plates >= 20, "%d plates after 2 min" % plates)
	t.ok("Spark is shared by one network", mn.net == ws.net and absf(mn.net.made - 30) < .1, "%.0f made, %.0f needed" % [mn.net.made, mn.net.used])
	var b0 := plates; await t.sec(60); t.ok("Plates come out at 20 a minute", absi(st.n(st.store, "plate") - b0 - 20) <= 2, st.n(st.store, "plate") - b0)
	t.ok("Wood lasts 12 s each", absi(30 - bu.n(bu.store, "wood") - 15) <= 1, 30 - bu.n(bu.store, "wood"))
	F.next_recipe(ws); var s2 := F.place("smelter", at(-14, 46)); F.add_pipe(sm, s2); s2.store.ore = 8; mn.out = {}; sm.store.ore = 8; ws.store.ingot = 8; await t.sec(1); t.ok("Too little spark slows everything down", mn.net.share < .8 and mn.state.begins_with("Low spark"), "%s" % mn.state); F.remove(s2)
	# belts
	var b: Factory.Belt = F.belts[0]; var gaps := true; for i in range(1, b.items.size()): gaps = gaps and b.items[i - 1][1] - b.items[i][1] > Factory.GAP - .02
	t.ok("Belt items never overlap", gaps, "%d on the belt" % b.items.size())
	# steam engine
	var en := F.place("engine", at(4, 34)); F.bag.coal = 60; F.use(en); F.add_pipe(en, bu); await t.sec(2); var h0 := en.heat; await t.sec(6); t.ok("Steam engine warms up slowly", h0 > .1 and h0 < .6 and en.heat > .95, "%.2f then %.2f" % [h0, en.heat]); t.ok("Engine adds 80 spark", absf(mn.net.made - 110) < 3, mn.net.made)
	# riding a built pipe
	var pp: Factory.Pipe = F.pipes[0]; await t.at(pp.line.curve.sample_baked(pp.line.len * .5) + Vector3(0, .2, 0)); await t.tap("grab"); await t.f(4); t.ok("You can ride pipes you built", p.state == Player.S.RIDE); var n0 := p.lines.size(); F.remove_pipe(pp); await t.f(3); t.ok("Removing a pipe lets go of you", p.state != Player.S.RIDE and p.lines.size() == n0 - 1)
	# save, wipe, load
	var before := [F.machines.size(), F.belts.size(), F.pipes.size(), st.n(st.store, "plate"), ws.recipe]; F.save(); F.wipe(); t.ok("Everything can be removed", F.machines.is_empty() and F.belts.is_empty() and F.pipes.is_empty() and F.deposits[0].used == null)
	F.load_save(); var st2: Factory.Machine = null; var ws2: Factory.Machine = null
	for m in F.machines: if m.kind == "storage": st2 = m
	for m in F.machines: if m.kind == "workshop": ws2 = m
	t.ok("Saving and loading", before == [F.machines.size(), F.belts.size(), F.pipes.size(), st2.n(st2.store, "plate"), ws2.recipe], before); DirAccess.remove_absolute(ProjectSettings.globalize_path(Factory.SAVE))
	F.wipe(); F.bag = {"plate": 100, "rod": 100}; var m1 := F.place("smelter", at(-8, 46)); var m2 := F.place("workshop", at(0, 46, PI / 2)); F.add_belt(m1, m2); F.add_pipe(m1, m2); var spent: int = 200 - F.bag.plate - F.bag.rod; F.wipe(); t.ok("Removing gives every part back", spent > 15 and F.bag.plate == 100 and F.bag.rod == 100, "spent %d" % spent)
	# the same through the controls
	await t.at(Vector3(0, world.hgt(0, 38) + .1, 38)); await t.f(4); await click("build"); t.ok("Build mode puts weapons away", B.on and not world.weapons._sword.visible); B.pick(0); look_at_point(F.deposits[0].pos); await t.f(3); t.ok("Miner snaps to a deposit", B.good and B._at.origin.distance_to(F.deposits[0].pos) < .7, B.hint); await click("attack"); t.ok("Clicking places it", F.machines.size() == 1 and F.machines[0].kind == "miner")
	look_at_point(F.deposits[1].pos + Vector3(-5, 0, 2)); await t.f(3); t.ok("Miners need a deposit", not B.good, B.hint)
	B.pick(2); B.turn = 0; look_at_point(Vector3(-1, world.hgt(-1, 46), 46)); await t.f(3); await click("attack"); t.ok("Smelter placed", F.machines.size() == 2, B.hint); await t.f(3); await click("attack"); t.ok("Can't build inside another building", F.machines.size() == 2, B.hint)
	t.ok("Can't build on top of yourself", B.spot("smelter", p.global_position, 0)[1] == "You are in the way")
	B.pick(1); look_at_point(F.machines[0].node.global_position + Vector3.UP * 1.5); await t.f(3); await click("attack"); look_at_point(F.machines[1].node.global_position + Vector3.UP * 1.5); await t.f(3); await click("attack"); t.ok("Two clicks make a belt", F.belts.size() == 1, B.hint)
	B.pick(7); look_at_point(F.machines[0].node.global_position + Vector3.UP * 1.5); await t.f(3); await click("attack"); look_at_point(F.machines[1].node.global_position + Vector3.UP * 1.5); await t.f(3); await click("attack"); t.ok("Two clicks make a pipe", F.pipes.size() == 1, B.hint)
	look_at_point(F.machines[1].node.global_position + Vector3.UP * 1.5); await t.f(2); await click("remove"); t.ok("X removes a building and what joins it", F.machines.size() == 1 and F.belts.is_empty() and F.pipes.is_empty()); await click("aim"); t.ok("Right click leaves build mode", not B.on)
	# the starting parts must be enough to follow every step
	F.wipe(); F.bag = Factory.START.duplicate(); F.sword = 1; var said := [F.next_step()]; var g1 := F.place("miner", B.spot("miner", d.pos, 0)[0]); said.append(F.next_step()); var g2 := F.place("burner", at(-2, 36)); said.append(F.next_step()); F.use(g2); said.append(F.next_step()); F.add_pipe(g2, g1); said.append(F.next_step()); var g3 := F.place("smelter", at(-8, 46)); said.append(F.next_step()); F.add_belt(g1, g3); said.append(F.next_step()); F.add_pipe(g1, g3); said.append(F.next_step()); var g4 := F.place("workshop", at(0, 46, PI / 2)); F.add_belt(g3, g4); F.add_pipe(g3, g4); said.append(F.next_step()); F.place("forge", at(5, 40)); said.append(F.next_step())
	var uniq := {}
	for q in said: uniq[q] = 1
	t.ok("Starting parts cover the first factory", F.bag.plate >= 0 and F.bag.rod >= 0 and uniq.size() == said.size(), F.bag); t.ok("But not the first upgrade", not F.has(Factory.SWORD[1]))
	await t.sec(100); F.use(g4); F.next_recipe(g4); F.use(g4); await t.sec(60); F.use(g4); t.ok("First upgrade within a few minutes", F.has(Factory.SWORD[1]), "%s, wood left %d" % [F.bag, g2.n(g2.store, "wood")])
	# wood and the forge
	F.wipe(); F.bag = {"plate": 200, "rod": 90}; var tree: StaticBody3D = null
	for x in world.find_children("*", "StaticBody3D", true, false): if x.has_meta("tree"): tree = x; break
	var tp := tree.global_position + Vector3(0, 0, 1.9); await t.at(Vector3(tp.x, world.hgt(tp.x, tp.z) + .2, tp.z)); p.head.rotation.x = -.1; world.weapons.current = 0; world.weapons._swing = {}; await t.f(6); await t.tap("attack"); await t.f(60); t.ok("Hitting a tree gives wood", F.bag.get("wood", 0) == 3, F.bag.get("wood", 0))
	var ok1 := F.upgrade(); var ok2 := F.upgrade(); var ok3 := F.upgrade(); t.ok("Forge upgrades cost parts", ok1 and ok2 and not ok3 and F.sword == 3 and F.bag.plate == 130 and F.bag.rod == 50, F.bag)
	return true
func demo(): # a small working factory
	F.wipe(); F.bag = {"plate": 999, "rod": 999, "wood": 90, "coal": 90}
	var mn := F.place("miner", B.spot("miner", F.deposits[0].pos, PI / 2)[0]); var sm := F.place("smelter", at(0, 37, PI / 2)); var ws := F.place("workshop", at(8, 37, PI / 2)); var st := F.place("storage", at(14.5, 33.5, PI)); var bu := F.place("burner", at(-3, 42)); var en := F.place("engine", at(-2, 31, PI / 2)); F.place("forge", at(5, 31.5, PI * .8)); var m2 := F.place("miner", B.spot("miner", F.deposits[2].pos, 0)[0])
	F.add_belt(mn, sm); F.add_belt(sm, ws); F.add_belt(ws, st); F.add_pipe(bu, mn); F.add_pipe(bu, sm); F.add_pipe(sm, ws); F.add_pipe(en, sm); F.add_pipe(bu, m2); F.use(bu); F.use(en); F.bag = {"plate": 46, "rod": 21, "wood": 12, "ore": 8}
func shots():
	p = world.player; F = world.factory; B = world.builder; world.hud.pause(false); world.hud.help.visible = false; demo(); for i in 24 * 120: F._physics_process(1 / 120.0)
	var V := [[Vector3(-7, 0, 47), Vector3(2, 1.6, 36), 0], [Vector3(-12, 0, 32), Vector3(-15, .8, 37), 1], [Vector3(-4, 0, 43.5), Vector3(8, 2, 37), 2], [Vector3(-3.5, 0, 40), Vector3(-1, 1.2, 37), 0]]
	for i in V.size():
		var a: Vector3 = V[i][0]; a.y = world.hgt(a.x, a.z) + .1; p.teleport(a, 0); await t.f(4); look_at_point(V[i][1]); if V[i][2] == 1: B.set_on(true); B.pick(2); B.turn = 1
		if V[i][2] == 2: B.pick(1); B.start = F.machines[1]
		await t.f(3)
		for z in 2: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/home/claude/y%d.png" % i)
	get_tree().quit()
