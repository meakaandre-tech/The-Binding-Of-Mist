extends Node
## Online checks. Run by tests_net.sh, which starts a server and three copies of the game that play together.
static var ran := false
var world
var mode := ""
var p: Player
var n: Net
var who := ""
func ok(nm: String, c: bool, d: Variant = ""): print("%s  [%s] %s   %s" % ["PASS" if c else "FAIL", who, nm, str(d)])
func sec(s: float): await get_tree().create_timer(s, true, false, true).timeout
func until(f: Callable, s: float) -> bool:
	var e := Net.now() + s
	while Net.now() < e:
		if f.call(): return true
		await get_tree().process_frame
	return f.call()
func spot(x: float, z: float): p.teleport(Vector3(x, world.hgt(x, z) + .2, z))
func _ready():
	who = mode.trim_prefix("testnet-").to_upper(); p = world.player; n = world.net
	if ran: await sec(1); ok("Back in your own world after the server closes", n.mode == Net.OFF and world.camps[0].left() == 4 and not p.dead); get_tree().quit(); return
	ran = true; call(mode.trim_prefix("testnet-"))
func other(nm: String) -> Avatar:
	for a in n.avatars.values(): if a.title == nm: return a
	return null
func a():
	ok("Joins the server", await until(func(): return other("Bea") != null, 90)); var b := other("Bea"); if b == null: get_tree().quit(); return
	await until(func(): return b.visible, 5); await sec(1.5)
	var seen := {"aim": false}; watch(b, seen); n._load.rpc_id(1, 0, -3, 50); n._load.rpc_id(1, 0, 2, 2)
	# Bea is walking in a circle: she has to move smoothly on this screen
	var last := b.global_position; var path := 0.0; var worst := 0.0; var e := Net.now() + 4; var lt := Net.now()
	while Net.now() < e: await get_tree().process_frame; var t := Net.now(); var d := b.global_position.distance_to(last); path += d; worst = maxf(worst, d - 6.5 * (t - lt)); last = b.global_position; lt = t
	ok("Sees someone else walk", path > 18 and path < 30, "%.1f m in 4 s" % path); ok("Without jumping about", worst < .45, "worst jump %.2f m" % worst)
	world.weapons.current = 1; for i in 10: world.weapons._fire(); await sec(.13)
	# camp 0: both see the same skeletons die
	var c: Camp = world.camps[0]; var o := c.global_position; spot(o.x + 9, o.z); await sec(1.0); ok("Skeletons wake up", await until(func(): return c.members.any(func(g): return is_instance_valid(g) and g.state != Skeleton.G.IDLE), 6))
	var g: Skeleton = c.members[0]; var h0 := g.hp; g.hit(30, Vector3.ZERO, false); ok("A hit shows at once", g.hp < h0); await sec(1.0); ok("And the server agrees", is_instance_valid(g) and absf(g.hp - 50) < 21, g.hp if is_instance_valid(g) else "gone")
	# cheating: far away, and silly numbers
	var far: Skeleton = world.camps[1].members[0]; n._hit.rpc_id(1, far.gid, 80.0, Vector3.ZERO, true); n._hit.rpc_id(1, 9999, 80.0, Vector3.ZERO, true); n._hit.rpc_id(1, -5, NAN, Vector3(INF, 0, 0), true); n._me.rpc_id(1, PackedByteArray([1, 2, 3])); await sec(1.0); ok("Can't hit a skeleton from across the map", is_instance_valid(far) and not far.dead and far.hp > 79)
	for i in 40:
		p.hp = 100
		for q in c.members: if is_instance_valid(q) and not q.dead: q.hit(45, Vector3.ZERO, false)
		if c.left() == 0: break
		await sec(.3)
	ok("Camp cleared", c.cleared and c.left() == 0); spot(0, 22); p.hp = 100; ok("Sees someone else get hit", await until(func(): return b.hits > 0, 20), "%d times" % b.hits)
	ok("Sees the gun someone else built", await until(func(): return b.gear.has("Stock") and not b.gear.has("Barrel"), 15), b.gear)
	ok("Sees someone else aim", await until(func(): return seen.aim, 15)); ok("And which cells they load", await until(func(): return b._next == [2, 1], 5), b._next)
	ok("Someone can join late", await until(func(): return other("Cal") != null, 60)); ok("And leave", await until(func(): return other("Cal") == null, 25))
	ok("The camp comes back", await until(func(): return world.camps[0].left() == 4 and not world.camps[0].cleared, 20)); print("READY")
	await sec(60); ok("Notices the server closing", false); get_tree().quit()
func watch(x: Avatar, seen: Dictionary):
	while is_instance_valid(x) and not seen.aim: seen.aim = x._flags & 64 > 0; await get_tree().process_frame
func b():
	ok("Joins the server", await until(func(): return other("Abe") != null, 90)); var m := other("Abe"); spot(0, 26); var gone := Net.now()
	Input.action_press("fwd"); while Net.now() - gone < 9: p.rotation.y += .9 * get_process_delta_time(); await get_tree().process_frame
	Input.action_release("fwd"); ok("Sees and hears shots", await until(func(): return m.shots >= 7, 6), "%d of 10" % m.shots)
	var mine := Guns.rifle(); mine.p.erase("Barrel"); var bag: Bag = world.weapons.bag; bag.add_gun(mine); bag.using = bag.guns.size() - 1; world.weapons.wear() # everyone should see this one now
	var W: Weapons = world.weapons; W.select(1); await sec(.5); Input.action_press("aim"); await sec(1.5); Input.action_release("aim"); W.ammo = (W.st.cells - 1) * W.st.shots; W.reload(); ok("Nobody can load cells that don't fit", m._next.is_empty(), m._next)
	var c: Camp = world.camps[1]; var o := c.global_position; spot(o.x + 7, o.z); p.hp = 100; var rock := [false]
	ok("Skeletons hurt you", await until(func(): rock[0] = rock[0] or get_tree().get_nodes_in_group("shot").size() > 0; return p.hp < 99, 15), p.hp)
	await until(func(): rock[0] = rock[0] or get_tree().get_nodes_in_group("shot").size() > 0; p.hp = maxf(p.hp, 60); return rock[0], 20); ok("Arrows and axes show up", rock[0]); spot(4, 24); p.hp = 100
	ok("Sees the camp someone else cleared", await until(func(): return world.camps[0].cleared or world.camps[0].left() == 0, 60)); ok("The camp comes back", await until(func(): return world.camps[0].left() == 4, 90))
	await sec(60); ok("Notices the server closing", false); get_tree().quit()
func h(): # hosting from inside the game, while playing
	ok("Hosts and a friend joins", n.mode == Net.SERVER and await until(func(): return other("Bea") != null, 90)); var b := other("Bea"); if b == null: get_tree().quit(); return
	await until(func(): return b.visible, 5); await sec(1.5); var last := b.global_position; var path := 0.0; var worst := 0.0; var e := Net.now() + 4; var lt := Net.now()
	while Net.now() < e: await get_tree().process_frame; var t := Net.now(); var d := b.global_position.distance_to(last); path += d; worst = maxf(worst, d - 6.5 * (t - lt)); last = b.global_position; lt = t
	ok("Host sees the friend walk smoothly", path > 18 and path < 30 and worst < .45, "%.1f m, worst jump %.2f m" % [path, worst]); world.weapons.current = 1; for i in 10: world.weapons._fire(); await sec(.13)
	var c: Camp = world.camps[0]; for q in c.members.duplicate(): q.hit(90, Vector3.ZERO, true); await sec(.2)
	ok("Host clears a camp", c.cleared); ok("The menu doesn't stop the world", await menu_check()); ok("The camp comes back", await until(func(): return world.camps[0].left() == 4 and not world.camps[0].cleared, 30)); print("READY"); await sec(25); n.leave("done")
func menu_check() -> bool: world.hud.pause(true); var moving: bool = not get_tree().paused and not Inp.on; await sec(.5); world.hud.pause(false); return moving and Inp.on
func c():
	ok("Joins late", await until(func(): return n.avatars.size() == 2, 60)); await sec(1); ok("Cleared camp is already cleared", world.camps[0].left() == 0 and world.camps[0].cleared, world.camps[0].left()); ok("The others are still there", world.camps[2].left() == 8, world.camps[2].left()); ok("Sees both players", n.avatars.values().all(func(x): return x.visible and x.global_position.length() < 200)); await sec(1); n.leave("bye"); 
func shots(): # pictures: other players in every pose, and the menu
	world.hud.pause(false); world.hud.help.visible = false; world.weapons.visible = false; p.set_physics_process(false); var o := Vector3(4, 0, 30); o.y = world.hgt(o.x, o.z); p.global_position = o + Vector3(0, .1, 0); p.rotation.y = 0; p.head.position.y = 1.5; p.head.rotation.x = -.06
	var P := Player.S; var rows := [["Stand", P.NORMAL, 2, 0.0, 9.0], ["Run", P.NORMAL, 2, 7.0, 9.0], ["Aim", P.NORMAL, 74, 0.0, 9.0], ["Swing", P.NORMAL, 2, 0.0, .30], ["Slide", P.SLIDE, 14, 9.0, 9.0], ["Jump", P.NORMAL, 8, 6.0, 9.0], ["Reload", P.NORMAL, 26, 3.0, 9.0], ["Down", P.NORMAL, 3, 0.0, 9.0]]
	RenderingServer.render_loop_enabled = false # needs --fixed-fps; only the frames before each picture are drawn
	for turn in 2:
		for i in rows.size():
			var r: Array = rows[i]; if turn == 0: n._add(i + 2, r[0])
			var a: Avatar = n.avatars[i + 2]; a.set_process(false); a.visible = true; var x := o.x - 3.9 + i * 1.12; a.global_position = Vector3(x, world.hgt(x, o.z - 5.2), o.z - 5.2) + (Vector3.UP * .5 if r[0] == "Jump" else Vector3.ZERO); a.state = r[1]; a._flags = r[2]; a.dead = r[2] & 1; var yaw: float = PI * .82 if turn == 0 else -PI / 2; a.velocity = -Basis(Vector3.UP, yaw).z * r[3]
			a._tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			for z in 40: a._swing = 9.0 if z < 28 else (z - 28) * .03; a._swing = maxf(a._swing, 9.0 if r[4] > 1 else 0.0); a.pose(.03, yaw); a._tree.advance(.03)
		print("posed", turn); RenderingServer.render_loop_enabled = true; for z in 4: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/av%d.png" % turn); RenderingServer.render_loop_enabled = turn == 1
	n.mode = Net.OFF; world.hud.pause(true); for z in 4: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/menu.png"); get_tree().quit()
func cost(): # what a frame costs in triangles, piece by piece
	world.net.mode = Net.OFF; var c := Vector3(Town.AT.x, world.hgt(Town.AT.x, Town.AT.y), Town.AT.y); p.set_physics_process(false)
	for at in [["field", Vector3(4, 0, 30)], ["town", c + Vector3(2, 1.7, 9)]]:
		var o: Vector3 = at[1]; o.y = maxf(o.y, world.hgt(o.x, o.z) + .1); p.global_position = o; p.rotation.y = 0
		await say(at[0], "all"); world.own.visible = false; world.own.process_mode = Node.PROCESS_MODE_DISABLED; await say(at[0], "no own body"); world.weapons.visible = false; await say(at[0], "no arms")
		for g in world.grass: g.visible = false
		await say(at[0], "no grass"); var hid := []
		for g in get_tree().get_nodes_in_group("enemy"): if g.visible: g.visible = false; hid.append(g)
		await say(at[0], "no skeletons")
		for n in world.get_children(): if n is Town: n.visible = false; hid.append(n)
		await say(at[0], "no town")
		for g in hid: g.visible = true
		for g in world.grass: g.visible = true
		world.own.visible = true; world.own.process_mode = Node.PROCESS_MODE_INHERIT; world.weapons.visible = true
		get_viewport().disable_3d = true; p.set_physics_process(true); await cpu(at[0], "all"); var foes := get_tree().get_nodes_in_group("enemy")
		for g in foes: g.process_mode = Node.PROCESS_MODE_DISABLED
		await cpu(at[0], "no skeletons"); world.own.process_mode = Node.PROCESS_MODE_DISABLED; await cpu(at[0], "no own body"); world.weapons.process_mode = Node.PROCESS_MODE_DISABLED; await cpu(at[0], "no arms"); world.hud.process_mode = Node.PROCESS_MODE_DISABLED; await cpu(at[0], "no hud"); p.set_physics_process(false)
		for g in foes + [world.own, world.weapons, world.hud]: g.process_mode = Node.PROCESS_MODE_INHERIT
		get_viewport().disable_3d = false
	get_tree().quit()
func cpu(at: String, what: String): # the game's own work, without drawing the world
	for z in 10: await get_tree().process_frame
	var a := Time.get_ticks_usec()
	for z in 120: await get_tree().process_frame
	print("CPU ", at, " ", what, " ms a frame ", (Time.get_ticks_usec() - a) / 120000.0)
func say(at: String, what: String):
	for z in 3: await RenderingServer.frame_post_draw
	print("COST ", at, " ", what, " k tris ", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000), " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " view ", RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000, " shadow ", RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000)
func town(): # pictures of the town
	world.hud.visible = false; world.weapons.visible = false; world.net.mode = Net.OFF; p.set_physics_process(false); await sec(.5); var c := Vector3(Town.AT.x, world.hgt(Town.AT.x, Town.AT.y), Town.AT.y)
	for q in [[Vector3(2, 1.7, 9), Vector3(-1, 3, -14)], [Vector3(24, 9, 24), Vector3(0, 2, -2)], [Vector3(-9, 1.7, 14), Vector3(9, 3, -3)], [Vector3(-2, 26, 30), Vector3(0, 0, -2)]]:
		var o: Vector3 = c + q[0]; o.y = maxf(o.y, world.hgt(o.x, o.z) + 1.6); p.global_position = o; p.rotation = Vector3.ZERO; p.head.rotation = Vector3.ZERO; p.head.position = Vector3.ZERO; p.cam.look_at_from_position(o, c + q[1]); world.weapons.set_process(false)
		for z in 3: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/town%d.png" % shot); shot += 1
	get_tree().quit()
var shot := 0
