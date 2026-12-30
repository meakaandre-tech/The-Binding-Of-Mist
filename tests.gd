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
func _ready():
	p = world.player
	if mode.begins_with("shots") and mode != "shotsfac": _shots(); return
	if mode in ["testbot", "testfuzz"]: var b = load("res://tests_bot.gd").new(); b.t = self; b.world = world; add_child(b); await f(10); b.call(mode.trim_prefix("test")); return
	if mode == "shotsfac": var fs = load("res://tests_factory.gd").new(); fs.t = self; fs.world = world; add_child(fs); await f(6); fs.shots(); return
	var cb = load("res://tests_combat.gd").new(); cb.t = self; cb.world = world; add_child(cb)
	if mode.begins_with("fight"): cb.shots(mode); return
	world.weapons.set_physics_process(false)
	var pl := BoxShape3D.new(); pl.size = Vector3(300, 2, 300); world.body(pl, Transform3D(Basis(), Vector3(0, Y - 1, 0)))
	for x in [-2.6, 2.6]: var b := BoxShape3D.new(); b.size = Vector3(1.2, 40, 30); world.body(b, Transform3D(Basis(), Vector3(60 + x, Y + 20, 0)))
	await f(10)
	if mode not in ["testc", "testf"]: await _run()
	clear(); world.weapons.set_physics_process(true)
	if mode != "testf" and not await cb.run(): ok("Combat checks ran to the end", false)
	clear(); world.weapons.current = 0
	if mode != "testc":
		var fb = load("res://tests_factory.gd").new(); fb.t = self; fb.world = world; add_child(fb)
		if not await fb.run(): ok("Factory checks ran to the end", false)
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
	v0 = p.hspeed(); await tap("jump"); await f(30); ok("Slide hop keeps speed", p.hspeed() > v0 - .4 and not p.is_on_floor(), "%.1f to %.1f" % [v0, p.hspeed()])
	await at(o); await tap("dash"); dn("crouch"); await f(14); ok("Dash into slide", p.state == Player.S.SLIDE and p.hspeed() > 13, "%.1f" % p.hspeed())
	await at(o); p.stamina = .3; await tap("dash"); await f(4); ok("No dash without stamina", p.state != Player.S.DASH)
	# walls
	await at(Vector3(61.4, Y + .05, 0), deg_to_rad(-90)); dn("fwd"); await tap("jump"); await f(30); up("fwd"); await tap("jump"); var c1 := p.stamina; await f(45); await tap("jump"); ok("Wall jump: first free, then 0.5", c1 > 2.99 and absf(p.stamina - 2.5) < .06, "%.2f then %.2f" % [c1, p.stamina])
	await at(Vector3(61.5, Y + 25, 0), deg_to_rad(-90)); dn("fwd"); await sec(1); ok("Wall slide caps the fall", absf(p.velocity.y + 4) < .3, "%.1f m/s" % p.velocity.y)
	# course
	var W = world; var cx: float = W.CX; await at(Vector3(cx, W.hgt(cx, 5) + .3, 5)); dn("fwd")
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
	# rope and pipe
	await at(Vector3(cx + 6.5, W.hgt(cx + 6.5, -56.2) + .4, -56.0), deg_to_rad(90)); await tap("grab"); await f(3); var st := p.state; dn("fwd"); await sec(3.2); up("fwd"); await sec(1)
	ok("Rope reaches the top platform", st == Player.S.CLIMB and p.global_position.y > W.P - .3, "y %.1f of %.1f" % [p.global_position.y, W.P])
	await at(Vector3(cx + 3, W.P + .1, -57.7), deg_to_rad(-75)); await tap("grab"); await sec(1.5); var rv := p._ride_v; var r := p.state; var mx := 0.0
	for i in 1500: await f(); mx = maxf(mx, p.velocity.length()); if p.state != Player.S.RIDE: break
	await sec(1.5); ok("Ride the pipe to the hill", r == Player.S.RIDE and Vector2(p.global_position.x, p.global_position.z).distance_to(W.HILL) < 16, "%.0f m/s, ends %.0f m from the peak" % [mx, Vector2(p.global_position.x, p.global_position.z).distance_to(W.HILL)])
	await at(Vector3(50, W.hgt(50, -4) + .2, -4), deg_to_rad(122)); await sprint(); await sec(.3); dn("crouch"); mx = 0; for i in 420: await f(); mx = maxf(mx, p.hspeed())
	ok("Slide downhill gets faster", mx > 17, "top %.1f m/s, now at %.0f, %.0f" % [mx, p.global_position.x, p.global_position.z])
	clear()
	# rings must float in clear air
	var sp := p.get_world_3d().direct_space_state; var bad := []
	for i in W.course.size(): var q := PhysicsPointQueryParameters3D.new(); q.position = W.course[i]; if not sp.intersect_point(q).is_empty(): bad.append(i)
	ok("Rings are not inside anything", bad.is_empty(), str(bad))
func _shots():
	if mode == "shotsrun":
		world.hud.visible = false; p.set_physics_process(false)
		for i in 44:
			var z := 26.0 - 8.5 * i / 30.0; p.global_position = Vector3(3, world.hgt(3, z), z); p.rotation.y = deg_to_rad(25 - i * .5); p.head.position.y = 1.7 + absf(sin(i / 30.0 * 8)) * .12
			await get_tree().process_frame; await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/home/claude/r/%03d.png" % i)
		get_tree().quit(); return
	var S := [[Vector3(3, 0, 26), 25.0, 5.0], [Vector3(1, 0, -6.5), -30.0, 6.0], [Vector3(-6, 0, 2), -30.0, 5.0], [Vector3(-17, world.P + .1, -57.6), -70.0, 0.0], [Vector3(-33, 0, 20), 100.0, 8.0], [Vector3(19, 0, -66), -13.0, 14.0], [Vector3(88, 0, 60), -125.0, 12.0], [Vector3(0, 0, 60), 160.0, 4.0]]
	RenderingServer.render_loop_enabled = true; world.hud.pause(false)
	for i in S.size():
		if mode.length() > 5 and not str(i) in mode: continue
		world.set_time(2 if i == 2 else 0)
		var v: Vector3 = S[i][0]; if v.y == 0: v.y = world.hgt(v.x, v.z) + .2
		p.teleport(v, deg_to_rad(S[i][1])); p.head.rotation.x = deg_to_rad(S[i][2]); world.hud.help.visible = i == 0
		if i == 3: await f(4); p._try_grab(); await f(80)
		else: await f(6)
		await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/home/claude/s%d.png" % i)
	get_tree().quit()
