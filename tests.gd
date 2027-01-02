extends Node
## Run: godot --headless --fixed-fps 120 --path . -- test
var world
var mode := "test"
var p: Player
var fails := 0
const Y := 300.0
func f(n := 1): for i in n: await get_tree().physics_frame
func sec(s: float): await f(int(s * 120))
func dn(a): Input.action_press(a)
func up(a): Input.action_release(a)
func tap(a, n := 3): dn(a); await f(n); up(a)
func clear(): for a in ["fwd", "back", "left", "right", "jump", "dash", "crouch", "grab"]: up(a)
func at(v: Vector3, yaw := 0.0): clear(); await f(2); p.teleport(v, yaw); await f(20)
func sprint(): dn("fwd"); await f(6); up("fwd"); await f(6); dn("fwd"); await f(2)
func ok(n: String, c: bool, d: Variant = ""): print(("PASS  " if c else "FAIL  ") + n + "   " + str(d)); if not c: fails += 1
## Puts a gun in your hands, on one of the two bodies: the bare core, or the rifle with everything on it.
func wear(full: bool, girl := false):
	var W: Weapons = world.weapons; W.bag.guns = [Guns.rifle() if full else Guns.first()]; W.bag.using = 0; W.wear(); world.own.id = 5 if girl else 0; world.own.rebuild(); W.current = 1; W.ammo = W.st.mag # 5 wears the same clothes as 0
func _ready():
	p = world.player
	if mode in ["testsmooth", "testposes", "testhands", "testtwin"]: RenderingServer.render_loop_enabled = false; get_viewport().disable_3d = true # the first frames of the whole world are slow to draw, and nobody looks at them
	if mode == "testsmooth": var ts = load("res://tests_smooth.gd").new(); ts.t = self; ts.world = world; add_child(ts); await f(30); ts.run(); return
	if mode == "testtwin": var tt = load("res://tests_twin.gd").new(); tt.t = self; tt.world = world; add_child(tt); await f(30); tt.run(); return
	if mode == "testhands": var th = load("res://tests_hands.gd").new(); th.t = self; th.world = world; add_child(th); await f(30); th.run(); return
	if mode == "testposes": var tp = load("res://tests_poses.gd").new(); tp.t = self; tp.world = world; add_child(tp); await f(30); tp.run(); return
	if mode.begins_with("shots"): _shots(); return
	if mode in ["testbot", "testfuzz"]: var b = load("res://tests_bot.gd").new(); b.t = self; b.world = world; add_child(b); await f(10); b.call(mode.trim_prefix("test")); return
	var cb = load("res://tests_combat.gd").new(); cb.t = self; cb.world = world; add_child(cb)
	if mode.begins_with("fight"): cb.shots(mode); return
	world.weapons.set_physics_process(false)
	var pl := BoxShape3D.new(); pl.size = Vector3(300, 2, 300); world.body(pl, Transform3D(Basis(), Vector3(0, Y - 1, 0)))
	for x in [-2.6, 2.6]: var b := BoxShape3D.new(); b.size = Vector3(1.2, 40, 30); world.body(b, Transform3D(Basis(), Vector3(60 + x, Y + 20, 0)))
	Gym.build(world); await f(10)
	if mode != "testc": await _run()
	clear(); world.weapons.set_physics_process(true)
	if not await cb.run(): ok("Combat checks ran to the end", false)
	clear(); world.weapons.current = 0
	print("FAILED: %d" % fails); get_tree().quit(1 if fails else 0)
func _run():
	var o := Vector3(0, Y + .05, 60)
	await at(o); dn("fwd"); await sec(1); ok("Walk", absf(p.hspeed() - 6) < .1, "%.1f m/s" % p.hspeed())
	await at(o); await sprint(); await sec(.6); ok("Double-tap sprint", absf(p.hspeed() - 9.5) < .1, "%.1f m/s" % p.hspeed())
	await tap("jump"); await sec(1.2); ok("Sprint survives a jump", p.sprinting and p.hspeed() > 9.3)
	dn("crouch"); await sec(.4); var sl := p.state == Player.S.SLIDE; up("crouch"); await sec(.5); ok("Sprint survives a slide", sl and p.sprinting and absf(p.hspeed() - 9.5) < .3, "%.1f" % p.hspeed())
	up("fwd"); await sec(.5); ok("Letting go stops sprint", not p.sprinting and p.hspeed() < .1)
	await at(o); var y0 := p.global_position.y; var top := 0.0; dn("jump"); for i in 80: await f(); top = maxf(top, p.global_position.y - y0)
	ok("Jump is free", p.stamina > 2.99, "height %.2f m" % top)
	await at(o); await tap("jump"); await f(30); await tap("jump"); ok("Double jump costs 1", absf(p.stamina - 2) < .05 and p.velocity.y > 6, "%.2f" % p.stamina); await f(20); await tap("jump"); ok("No triple jump", p.velocity.y < 6)
	await at(o); var a := p.global_position; await tap("dash"); await sec(.22); ok("Dash costs 1", absf(p.stamina - 2) < .1, "%.1f m" % a.distance_to(p.global_position))
	await at(o); await tap("dash"); await f(5); await tap("jump"); ok("Dash jump costs 2", absf(p.stamina - 1) < .1 and p.hspeed() > 16, "%.2f left" % p.stamina)
	await at(o); await tap("jump"); await f(20); await tap("dash"); await f(40); var s1 := p.stamina; await tap("dash"); await f(5); ok("Air dash costs 1, once per jump", absf(s1 - 2.15) < .12 and p.state != Player.S.DASH, "%.2f" % s1)
	await at(o + Vector3(0, 20, 0)); await tap("crouch"); await f(6); await tap("crouch"); ok("Down dash costs 0.5", p.velocity.y < -25 and p.stamina > 2.45 and p.stamina < 2.6, "%.2f" % p.stamina)
	await at(o); await sprint(); await sec(.5); dn("crouch"); await f(8); var v0 := p.hspeed(); await sec(1); ok("Slide on flat slows down", p.state == Player.S.SLIDE and p.hspeed() < v0 and p.stamina > 2.99, "%.1f to %.1f" % [v0, p.hspeed()])
	v0 = p.hspeed(); await tap("jump"); await f(30); ok("Slide hop keeps speed", p.hspeed() > v0 - .4 and not p.grounded(), "%.1f to %.1f" % [v0, p.hspeed()])
	await at(o); await tap("dash"); dn("crouch"); await f(14); ok("Dash into slide", p.state == Player.S.SLIDE and p.hspeed() > 13, "%.1f" % p.hspeed())
	await at(o); p.stamina = .3; await tap("dash"); await f(4); ok("No dash without stamina", p.state != Player.S.DASH)
	# walls
	await at(Vector3(61.4, Y + .05, 0), deg_to_rad(-90)); dn("fwd"); await tap("jump"); await f(30); up("fwd"); await tap("jump"); var c1 := p.stamina; await f(45); await tap("jump"); ok("Wall jump: first free, then 0.5", c1 > 2.99 and absf(p.stamina - 2.5) < .06, "%.2f then %.2f" % [c1, p.stamina])
	await at(Vector3(61.5, Y + 25, 0), deg_to_rad(-90)); dn("fwd"); await sec(1); ok("Wall slide caps the fall", absf(p.velocity.y + 4) < .3, "%.1f m/s" % p.velocity.y)
	# course
	var W := Gym; var cx := Gym.CX; await at(Vector3(cx, Gym.Y + .1, 5)); dn("fwd")
	for i in 4: await f(20); await tap("jump", 6); await sec(.55); up("fwd"); await sec(.5); dn("fwd")
	up("fwd"); await sec(.5); ok("Climb all four ledges", p.global_position.y > W.T - .3, "%.1f of %.1f m" % [p.global_position.y, W.T])
	await at(Vector3(cx, W.T - 2.5 + .1, -7.5)); await sprint(); await f(1); await tap("jump"); for i in 90: await f(); if p.state == Player.S.MANTLE: break
	dn("crouch"); await f(45); ok("Mantle glide", p.hspeed() > 11, "%.1f m/s" % p.hspeed())
	await at(Vector3(cx, W.T + .1, -12.6)); await sprint(); while p.global_position.z > -15.7: await f()
	await tap("jump"); await sec(1.2); ok("6.5 m gap: sprint jump", p.global_position.y > W.T - .5, "z %.1f" % p.global_position.z)
	await at(Vector3(cx, W.T + .1, -22.8)); await sprint(); while p.global_position.z > -28.1: await f()
	await tap("jump"); await sec(1.3); ok("10 m gap: sprint jump falls short", p.global_position.y < W.T - .5)
	await at(Vector3(cx, W.T + .1, -23.2)); await sprint(); while p.global_position.z > -26.6: await f()
	await tap("dash"); await f(6); await tap("jump"); await sec(1.3); ok("10 m gap: dash jump makes it", p.global_position.y > W.T - .5 and p.global_position.z < -38, "z %.1f" % p.global_position.z)
	await at(Vector3(cx + 1.3, W.T + .1, -47.5), 0); await tap("jump"); await f(20); var n := 0
	for i in 900:
		await f()
		if p.global_position.y > W.P - .1: break
		if p.global_position.y > W.P - 4.5: dn("fwd")
		if p._wall() != Vector3.ZERO and absf(p._wall().x) > .9 and p.velocity.y < 6.5: Input.action_press("jump"); await f(2); up("jump"); n += 1; await f(22)
	await sec(.4); ok("Wall jump alley can be climbed", p.global_position.y > W.P - .3, "%d jumps, %.1f stamina left" % [n, p.stamina])
	# rope and zipline
	await at(Vector3(cx + 6.5, Gym.Y + .4, -56.0), deg_to_rad(90)); await tap("grab"); await f(3); var st := p.state; dn("fwd"); await sec(3.2); up("fwd"); await sec(1)
	ok("Rope reaches the top platform", st == Player.S.CLIMB and p.global_position.y > W.P - .3, "y %.1f of %.1f" % [p.global_position.y, W.P])
	await at(Vector3(cx + 3, W.P + .1, -57.7), deg_to_rad(-75)); await tap("grab"); await sec(1.5); var rv := p._ride_v; var r := p.state; var mx := 0.0
	for i in 1500: await f(); mx = maxf(mx, p.velocity.length()); if p.state != Player.S.RIDE: break
	await sec(1.0); ok("Ride the zipline to the end", r == Player.S.RIDE and Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(cx + 62, -59)) < 14, "%.0f m/s, ends %.0f m from the post" % [mx, Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(cx + 62, -59))])
	var H: Vector2 = world.HILL; await at(Vector3(H.x - 5, world.hgt(H.x - 5, H.y + 5) + .2, H.y + 5), deg_to_rad(122)); await sprint(); await sec(.3); dn("crouch"); mx = 0; for i in 420: await f(); mx = maxf(mx, p.hspeed())
	ok("Slide downhill gets faster", mx > 17, "top %.1f m/s, now at %.0f, %.0f" % [mx, p.global_position.x, p.global_position.z])
	clear()
	await _world()
func _world(): # the land itself
	var N: Nature = world.nature; var bad := []; var P2 := func(v: Vector3) -> Vector2: return Vector2(v.x, v.z)
	for q in N.trees: if (q[0] as Vector2).distance_to(Town.AT) < 21 or world.CAMPS.any(func(c): return (q[0] as Vector2).distance_to(c[0]) < 10) or world.trail(q[0].x, q[0].y) > .3: bad.append(q)
	ok("Trees keep off the trails, the town and the camps", bad.is_empty() and N.trees.size() > 150, "%d trees, wrong: %s" % [N.trees.size(), bad]); var kinds := N.count.size(); ok("Every kind of land has its own plants", ["CommonTree_1", "Pine_1", "DeadTree_1", "TwistedTree_1", "Cactus_1", "Cactus_2", "Cactus_3", "Aloe", "Spire_4", "Rock_Medium_1", "Fern_1", "Bush_Common"].all(func(k): return N.count.get(k, 0) > 0), "%d kinds, %d things" % [kinds, N.count.values().reduce(func(a, b): return a + b, 0)])
	var g := 0; for m in world.grass: if m.visibility_range_begin == 0: g += m.multimesh.instance_count
	ok("The grass is still there, but not on sand", g > 100000 and world.desert(-20, 20) == 0.0 and world.desert(90, 0) == 1.0, "%d tufts" % g)
	# climb the big rock in the pines by its rope, then ride down from the top, all in the real world
	var ls: Array = p.lines.filter(func(l): return l.curve.get_point_position(0).y < 200); var rope: Dictionary = ls.filter(func(l): return l.rope)[0]; var zs := ls.filter(func(l): return not l.rope); var a: Vector3 = rope.curve.sample_baked(1.0)
	await at(a + Vector3(0, .3, .6), 0); await tap("grab"); await f(3); var st := p.state; dn("fwd"); for i in 900: await f(); if p.state != Player.S.CLIMB: break
	up("fwd"); await sec(.6); var top: Vector3 = rope.curve.sample_baked(rope.len); ok("The rope leads to the top of the lookout rock", st == Player.S.CLIMB and p.global_position.y > top.y - 1.2 and p.grounded(), "%.1f m up, rope %.0f m long" % [p.global_position.y - a.y, rope.len])
	for z in zs:
		var s: Vector3 = z.curve.sample_baked(1.2); var e: Vector3 = z.curve.sample_baked(z.len); await at(Vector3(s.x, s.y - 2.6, s.z), atan2(-(e - s).x, -(e - s).z)); await tap("grab"); await f(3); st = p.state; var hit := 0; var sp := p.get_world_3d().direct_space_state; var q := PhysicsShapeQueryParameters3D.new(); var cap := CapsuleShape3D.new(); cap.radius = .3; cap.height = 1.6; q.shape = cap; q.exclude = [p.get_rid()]
		for i in 1800:
			await f(); if p.state != Player.S.RIDE: break
			q.transform = Transform3D(Basis(), p.global_position + Vector3.UP * .95); if p._s > 3 and p._s < z.len - 3 and not sp.intersect_shape(q, 1).is_empty(): hit += 1
		await sec(.8); ok("Zipline ride with clear air all the way", st == Player.S.RIDE and hit == 0 and P2.call(p.global_position).distance_to(P2.call(e)) < 9, "%.0f m long, %d bumps, ends %.0f m from the post" % [z.len, hit, P2.call(p.global_position).distance_to(P2.call(e))])
	# stand in a grid of spots: nobody may start inside a rock or fall through
	var fell := 0; var tried := 0
	for x in range(-100, 101, 25):
		for z in range(-75, 101, 25):
			await at(Vector3(x, world.hgt(x, z) + 45, z))
			for i in 500: await f(); if p.grounded(): break
			tried += 1; if p.global_position.y < world.hgt(p.global_position.x, p.global_position.z) - .5: fell += 1
	ok("Solid ground everywhere", fell == 0, "%d spots" % tried)
const VIEWS := [["spawn", Vector2(2, 27), 25, 2], ["meadow", Vector2(-24, 24), 60, 3], ["pines", Vector2(-1, -10), 12, 6], ["lookout", Vector2(4, -16), 14, 14], ["rope", Vector2(3, -25), 25, 20], ["top", Vector2(-3, -40), 160, -8], ["mist", Vector2(-14, -58), 10, 6], ["autumn", Vector2(-2, 56), 215, 5], ["edge", Vector2(18, 4), -80, 3], ["desert", Vector2(38, -2), -60, 4], ["dune", Vector2(50, -9), 60, -8], ["desert2", Vector2(60, 30), -150, 4], ["camp", Vector2(22, 44), -130, 0], ["town", Vector2(-22, 34), 140, 4], ["west", Vector2(-40, 8), 80, 6], ["night", Vector2(-1, -10), 12, 6]]
func _shots(): # pictures of the world. shotsN.. only those
	RenderingServer.render_loop_enabled = false; get_viewport().disable_3d = true; world.hud.pause(false); world.hud.visible = false; world.weapons.visible = false; p.set_physics_process(false); await f(4)
	for i in VIEWS.size():
		if mode.length() > 5 and not VIEWS[i][0] in mode: continue
		var v: Array = VIEWS[i]; world.set_time(2 if v[0] == "night" else 0); p.global_position = Vector3(v[1].x, (world.nature._top.y if v[0] == "top" else world.hgt(v[1].x, v[1].y)) + .1, v[1].y); p.rotation.y = deg_to_rad(v[2]); p.head.position.y = 1.65; p.head.rotation.x = deg_to_rad(v[3]); await get_tree().process_frame; await get_tree().process_frame
		get_viewport().disable_3d = false; RenderingServer.render_loop_enabled = true; for z in 3: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/w_%s.png" % v[0]); print("SHOT %s k tris %d draws %d" % [v[0], Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]); RenderingServer.render_loop_enabled = false; get_viewport().disable_3d = true
	get_tree().quit()
