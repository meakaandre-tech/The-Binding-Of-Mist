extends Node
## Combat checks. Started by tests.gd after the movement ones.
var t                            # tests.gd: input helpers and ok()
var world
var p: Player
class FakeCamp: # a camp that hands out turns but never wakes anyone
	extends Node3D
	var members := []; var tokens := 2; var downs := 0
	func take(_g) -> bool:
		if tokens <= 0: return false
		tokens -= 1; return true
	func alert(): pass
	func lost(_g): downs += 1
var c: FakeCamp
const O := Vector3(-60, 300.05, 60)
func gob(d: Vector3, thrower := false, awake := false) -> Goblin:
	var g := Goblin.new(); g.world = world; g.camp = c; g.thrower = thrower; g.size = 1.0; g.position = d; c.add_child(g); c.members.append(g)
	if awake: g._go(Goblin.G.CHASE); g._cool = .05
	else: g.set_physics_process(false)
	return g
func wipe(): for g in c.members: if is_instance_valid(g): g.queue_free()
func fresh(yaw := 0.0): wipe(); c.members = []; c.tokens = 2; c.downs = 0; for a in ["attack", "aim"]: Input.action_release(a)
func at(): fresh(); await t.f(2); world.weapons._swing = {}; world.weapons.reload_t = 0; world.weapons.ammo = 20; p.stamina = 3; await t.at(O); p.head.rotation.x = -.25; p.hp = 100; p._safe = 0; await t.f(4)
func run() -> bool:
	p = world.player; c = FakeCamp.new(); world.add_child(c); var W: Weapons = world.weapons; var F := Vector3(0, 0, -1)
	W.current = 0; await at(); var g := gob(O + F * 1.9); await t.f(3); await t.tap("attack"); await t.f(50); t.ok("Sword light hit", absf(g.hp - 50) < .1, "%.0f left" % g.hp)
	await at(); g = gob(O + F * 1.9); var b := gob(O - F * 1.9); await t.f(3); await t.tap("attack"); await t.f(50); t.ok("Swings only hit in front", g.hp < 80 and b.hp > 79)
	await at(); g = gob(O + F * 5.4); await t.f(3); await t.tap("attack"); await t.f(50); t.ok("Out of reach misses", g.hp > 79)
	await at(); g = gob(O + F * 3.6); g.set_physics_process(true); await t.f(3); t.dn("attack"); await t.sec(.5); t.up("attack"); await t.f(3); var lunge := p.hspeed(); await t.sec(.5); t.ok("Heavy lunges and kills", lunge > 12 and (not is_instance_valid(g) or g.dead), "%.1f m/s" % lunge)
	await at(); g = gob(O + F * 8.5); await t.sprint(); await t.sec(.35); while p.global_position.distance_to(g.global_position) > 3.6: await t.f()
	var was := p.sprinting; await t.tap("attack"); await t.f(32); t.ok("Sprint attack hits hard, then ends the sprint", was and absf(g.hp - 20) < .1 and not p.sprinting, "%.0f left" % g.hp); await t.sec(.4); t.ok("Back to walking speed after it", p.hspeed() < 6.2, "%.1f" % p.hspeed()); t.clear()
	# rifle
	W.current = 1; W._swap = 0; await at(); p.head.rotation.x = -.15; g = gob(O + F * 8); p.head.rotation.x = -atan2(p.cam.global_position.y - (O.y + .48), 8.0); t.dn("aim"); await t.sec(.3); t.dn("attack"); await t.f(3); t.up("attack"); await t.f(3); t.ok("Gun body shot", absf(g.hp - 46) < .1 and W.ammo == 19, "%.0f left" % g.hp)
	p.head.rotation.x = -atan2(p.cam.global_position.y - (O.y + 1.0), 8.0); await t.sec(.3); var h0 := g.hp; await t.tap("attack"); await t.f(3); t.ok("Headshot does more", h0 - g.hp > 35, "%.0f" % (h0 - g.hp)); t.up("aim")
	W.ammo = 5; await t.tap("reload"); await t.sec(1.0); var mid := W.ammo; await t.sec(.7); t.ok("Reload takes 1.5 s", mid == 5 and W.ammo == 20)
	await at(); await t.sprint(); await t.sec(.5); t.dn("crouch"); await t.f(6); t.dn("attack"); await t.f(40); t.up("attack"); t.ok("Sliding shots use no ammo", p.state == Player.S.SLIDE and W.ammo == 20, W.ammo); W.ammo = 0; t.dn("attack"); await t.f(3); t.ok("An empty gun still fires in a slide", W._shot_t > 0 and W.reload_t <= 0 and p.state == Player.S.SLIDE, [W._shot_t, W.reload_t, p.state]); t.clear()
	W.current = 0
	# goblins
	await at(); g = gob(O + F * 6, false, true); var hits := 0; var wind := 0.0; var warned := true; var last := 100.0
	for i in 1200:
		await t.f(); if g.state == Goblin.G.WINDUP: wind = maxf(wind, g._t)
		if p.hp < last - .5: hits += 1; warned = warned and wind > .45; wind = 0
		last = p.hp
	t.ok("Goblin hits, always after a wind-up", hits >= 2 and warned, "%d hits in 10 s" % hits)
	await at(); g = gob(O + F * 1.6, false, true); for i in 400: await t.f(); if g.state == Goblin.G.WINDUP and g._t > .2: break
	var mid_wind := g.state == Goblin.G.WINDUP; g.hit(30, F * 5, false); await t.f(20); t.ok("Hitting one mid wind-up stops the attack", mid_wind and g.state == Goblin.G.STAGGER and p.hp > 99 and c.tokens == 2, "wound up %s, state %d, health %.0f, turns %d" % [mid_wind, g.state, p.hp, c.tokens])
	await at(); for i in 5: gob(O + Vector3(cos(i * 1.2), 0, sin(i * 1.2)) * 5, false, true)
	var most := 0; for i in 900: await t.f(); p.hp = 100; most = maxi(most, c.members.filter(func(x): return x.state in [Goblin.G.WINDUP, Goblin.G.STRIKE]).size())
	t.ok("Never more than two attack at once", most > 0 and most <= 2, most)
	await at(); p.state = Player.S.DASH; p.hurt(20, O + F); var d0 := p.hp; p.state = Player.S.NORMAL; p.hurt(20, O + F); var d1 := p.hp; p.hurt(20, O + F); t.ok("Dash avoids hits, and hits cannot stack", d0 > 99 and absf(d1 - 80) < .1 and p.hp == d1)
	await t.sec(4.0); d0 = p.hp; await t.sec(2.5); t.ok("Health comes back after 5 s", d0 < 80.1 and p.hp > 90, "%.0f" % p.hp)
	await at(); g = gob(O + F * 11, true, true); g._slot = 0; var rock = null
	for i in 900:
		await t.f(); for r in get_tree().get_nodes_in_group("rock"): rock = r
		if rock and is_instance_valid(rock) and rock.global_position.distance_to(p.cam.global_position) < 4.6: break
	p.rotation.y = atan2(-(rock.global_position - p.global_position).x, -(rock.global_position - p.global_position).z) if is_instance_valid(rock) else 0.0; p.head.rotation.x = 0; await t.tap("attack"); await t.sec(.9); t.ok("Knocked a thrown rock back into its thrower", g.hp < 80, "%.0f left" % g.hp)
	# a real camp
	fresh(); var k: Camp = world.camps[0]; var cp := k.global_position; p.hp = 100; await t.at(Vector3(cp.x + 14, world.hgt(cp.x + 14, cp.z) + .3, cp.z), deg_to_rad(90)); await t.sec(3); var near := k.members.filter(func(x): return x.global_position.distance_to(p.global_position) < 5).size(); t.ok("Camp wakes up and swarms", k.awake and near >= 2, "%d close after 3 s" % near)
	var low := 9.9; for x in k.members: low = minf(low, x.global_position.y - world.hgt(x.global_position.x, x.global_position.z))
	t.ok("Goblins stay on the ground", low > -.3, "%.2f" % low)
	for x in k.members: if is_instance_valid(x): x.hit(999, Vector3.UP, true)
	await t.sec(1.6); t.ok("Clearing a camp", k.cleared and k.left() == 0)
	p.hp = 5; p._safe = 0; p.hurt(20, cp); var died := p.dead; await t.sec(2.4); t.ok("Death, then back at the start", died and not p.dead and p.hp > 99 and Vector2(p.global_position.x, p.global_position.z).distance_to(world.SPAWN) < 3); t.ok("Cleared camps stay cleared", k.cleared and k.left() == 0)
	var nb: int = world.find_children("*", "StaticBody3D", true, false).size(); world._make_camps(); await t.f(4); world._make_camps(); await t.f(4); t.ok("Restarting leaves nothing behind", world.find_children("*", "StaticBody3D", true, false).size() == nb and world.camps.size() == 3 and world.camps[0].left() == world.camps[0].total, nb)
	var kinds := {}; for sb0 in world.find_children("*", "StaticBody3D", true, false): var mk: String = sb0.get_meta("made_of", "none"); kinds[mk] = kinds.get(mk, 0) + 1
	t.ok("Trees are wood, ground is ground", kinds.get("wood", 0) > 10 and kinds.get("ground", 0) == 1 and kinds.get("metal", 0) >= 3 and not kinds.has("none"), kinds)
	for mk in ["wood", "metal", "cloth", "ground", "stone"]: var sb := StaticBody3D.new(); sb.set_meta("made_of", mk); world.impact({"collider": sb, "position": p.global_position, "normal": Vector3.UP}); sb.free()
	fresh(); return true
func shots(m: String):
	p = world.player; world.hud.pause(false); world.hud.help.visible = false; c = FakeCamp.new(); world.add_child(c); var W: Weapons = world.weapons; var k: Camp = world.camps[1]; var cp := k.global_position
	if m == "fightg": # goblin close-ups against the sky
		world.hud.visible = false; W.visible = false; p.set_physics_process(false); p.global_position = Vector3(0, 60, 0); p.rotation.y = 0; p.head.rotation.x = -.04; p.head.position.y = 1.62
		for j in 6:
			var g := gob(Vector3(-2.5 + j * 1.0, 60.9, -2.9), j == 4); g._yaw = PI + [0, .6, 0, -.5, .3, PI][j]; g.state = [Goblin.G.IDLE, Goblin.G.CHASE, Goblin.G.WINDUP, Goblin.G.STRIKE, Goblin.G.WINDUP, Goblin.G.IDLE][j]; g._dur = .5; g._t = .45; g._walk = 1.1; g.velocity = Vector3(5, 0, 0) if j == 1 else Vector3.ZERO
			for z in 40: g._animate(.03)
		await t.f(6); for z in 3: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/home/claude/fg.png"); get_tree().quit(); return
	if m == "fightcost": # what a camp costs to draw
		var q0 := cp + Vector3(9, 0, 9); q0.y = world.hgt(q0.x, q0.z) + .2; p.teleport(q0, deg_to_rad(45)); await t.f(6)
		for step in ["everything", "no goblins", "no camp props", "no shadows", "no grass"]:
			if step == "no goblins": for q in world.camps: for x in q.members: x.visible = false
			if step == "no camp props": for q in world.camps: q.visible = false
			if step == "no shadows": world.sun.shadow_enabled = false
			if step == "no grass": for g in world.grass: g.visible = false
			for z in 3: await RenderingServer.frame_post_draw
			print("COST %-16s %5d k tris  %4d draws" % [step, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		get_tree().quit(); return
	if m == "fightcamp": # the camp itself, by day and by night
		W.visible = false; for i in 2:
			world.set_time([0, 2][i]); var q1 := cp + Vector3(5.5, 0, 8); q1.y = world.hgt(q1.x, q1.z) + .2; p.teleport(q1, deg_to_rad(38)); p.head.rotation.x = -.12; for x in k.members: x._go(Goblin.G.IDLE); x.set_physics_process(false)
			await t.f(8); for z in 3: await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/home/claude/k%d.png" % i)
		get_tree().quit(); return
	if m == "fightgun": # firing, reloading, sprinting, dying
		for i in 4:
			var q2 := cp + Vector3(9, 0, 9); q2.y = world.hgt(q2.x, q2.z) + .2; p.teleport(q2, deg_to_rad(45)); for x in k.members: x._go(Goblin.G.IDLE); x.set_physics_process(false)
			W.current = 0 if i == 2 else 1; W._swap = 0; p.head.rotation.x = -.10; await t.f(4); p.set_physics_process(false); W.set_physics_process(false)
			if i == 1: W.reload_t = .75
			if i == 2: p.sprinting = true; p.velocity = Vector3(-6, 0, -6); W._shot_t = -1
			if i == 3: p.hp = 0; p.dead = true
			await t.f(40 if i > 1 else 8)
			if i == 0: W._fire(); await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/home/claude/g%d.png" % i); p.set_physics_process(true); W.set_physics_process(true); p.dead = false; W.reload_t = 0
		get_tree().quit(); return
	if m.begins_with("fightswing"): # one attack, frame by frame, against a goblin
		var nm := m.trim_prefix("fightswing"); var q3 := cp + Vector3(9, 0, 9); q3.y = world.hgt(q3.x, q3.z) + .2; for x in k.members: x._go(Goblin.G.IDLE); x.set_physics_process(false)
		p.teleport(q3, deg_to_rad(45)); W.current = 0; p.head.rotation.x = -.12; await t.f(6); p.set_physics_process(false); W.set_physics_process(false)
		var g3 := gob(p.global_position + Basis(Vector3.UP, p.rotation.y) * Vector3(.1, 0, -2.0)); g3._yaw = p.rotation.y + PI; for z in 20: g3._animate(.03)
		W._begin(nm); var T: Array = [0.0, .04, .10, .19, .215, .235, .255, .275, .30, .34, .42, .52, .55, .59, .64, .74] if nm != "heavy" else [0.0, .03, .06, .085, .10, .12, .14, .16, .19, .22, .28, .40, .50, .54, .60, .70]
		for i in 16:
			var was: float = W._st; W._st = T[i]
			if was < W._swing.hit and T[i] >= W._swing.hit: W._strike(); W._stop = 0
			for n in 3: await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/home/claude/w%02d.png" % i)
		get_tree().quit(); return
	if m == "fightwood": # hitting a tree
		var tb: StaticBody3D = null; for x0 in world.find_children("*", "StaticBody3D", true, false): if x0.get_meta("made_of", "") == "wood" and x0.get_parent() == world and x0.position.distance_to(Vector3(0, 0, 40)) < 60: tb = x0; break
		var tp := tb.global_position + Vector3(0, 0, 2.3); tp.y = world.hgt(tp.x, tp.z) + .2; p.teleport(tp, 0); W.current = 0; await t.f(10); p.set_physics_process(false); W.set_physics_process(false); p.head.rotation.x = -.05
		W._begin("light_r"); W._st = .30; W._tl = .30; W._strike(); W._stop = 0; await t.f(9); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/home/claude/tree.png"); get_tree().quit(); return
	if m == "fightaim": # held, aimed, and mid shot
		p.teleport(cp + Vector3(9, 1, 9), deg_to_rad(45)); W.current = 1; p.head.rotation.x = -.10; await t.f(5); p.set_physics_process(false); W.set_physics_process(false)
		for i in 3:
			W.aim = [0.0, 1.0, 0.0][i]
			for n in 5: await get_tree().process_frame
			if i == 2: W._fire()
			await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/home/claude/g%d.png" % i)
		get_tree().quit(); return
	if m == "fightreload":
		var q4 := cp + Vector3(9, 0, 9); q4.y = world.hgt(q4.x, q4.z) + .2; for x in k.members: x._go(Goblin.G.IDLE); x.set_physics_process(false)
		p.teleport(q4, deg_to_rad(45)); W.current = 1; W.ammo = 0; p.head.rotation.x = -.10; await t.f(6); p.set_physics_process(false); W.set_physics_process(false); W._run = 0
		var U := [.0, .08, .16, .22, .27, .32, .50, .57, .62, .67, .72, .78, .83, .87, .90, .96]
		for i in 16:
			W.reload_t = Weapons.RELOAD * (1 - U[i]) if i > 0 else 0.0; RenderingServer.render_loop_enabled = true
			for n in 3: await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/home/claude/w%02d.png" % i)
		get_tree().quit(); return
	if m == "fightrun": # a scripted fight, saved as a strip of frames
		var c0: Vector3 = k.global_position; var st := c0 + Vector3(12, 0, 5); st.y = world.hgt(st.x, st.z) + .3; p.teleport(st, atan2(12, 5)); p.hp = 100; W.current = 0; await t.f(30); t.sprint(); var shot := 0
		for i in 1500:
			await t.f(); p.hp = maxf(p.hp, 40)
			var g: Node3D = null; var bd := 99.0
			for x in k.members: if is_instance_valid(x) and not x.dead and x.global_position.distance_to(p.global_position) < bd: bd = x.global_position.distance_to(p.global_position); g = x
			if g: var d: Vector3 = g.global_position - p.global_position; p.rotation.y = lerp_angle(p.rotation.y, atan2(-d.x, -d.z), .12); p.head.rotation.x = -.16
			if bd < 3.0: t.dn("attack") if i % 40 < 26 else t.up("attack")
			else: t.up("attack")
			if i % 100 < 6 and i > 60 and bd > 4: t.dn("fwd")
			RenderingServer.render_loop_enabled = i % 24 >= 21 and i > 70 # skip drawing between saved frames
			if i % 24 == 23 and i > 70: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/home/claude/r/%02d.png" % shot); shot += 1; if shot >= 15: break
		get_tree().quit(); return
	for i in 6:
		if m.length() > 5 and not str(i) in m: continue
		var q := cp + Vector3(9, 0, 9); q.y = world.hgt(q.x, q.z) + .2; p.teleport(q, deg_to_rad(45)); W.current = 1 if i in [1, 3] else 0; W._swing = {}; Input.action_release("aim"); Input.action_release("attack")
		var gs := []; for x in k.members: x.set_physics_process(false)
		for j in 3: var g := gob(p.global_position + Basis(Vector3.UP, p.rotation.y) * Vector3([-1.1, .15, 1.5][j], 0, [-3.4, -2.6, -4.2][j]), j == 2); g.global_position.y = world.hgt(g.global_position.x, g.global_position.z); g._yaw = p.rotation.y + PI + [.3, -.1, -.4][j]; g._rig.rotation.y = g._yaw; gs.append(g)
		if i in [0, 3]: gs[1].state = Goblin.G.WINDUP; gs[1]._dur = .5; gs[1]._t = .45; gs[0]._walk = 1.2; gs[0].velocity = Vector3(5, 0, 0); gs[0].hurt_at = 0; gs[0].hp = 40
		for g in gs: for z in 30: g._animate(.03)
		p.head.rotation.x = -.10; W.set_physics_process(false)
		if i == 2: W._begin("light_r"); W._st = .262
		if i == 4: W._begin("light_r"); W._st = .19; W._wait = true; W._hold = .5
		if i == 5: W._begin("heavy"); W._st = .12; gs[1]._flash = 1; for g in gs: g._animate(.01)
		W.aim = 1.0 if i == 3 else 0.0
		p.set_physics_process(false); await t.f(14); for z in 3: await RenderingServer.frame_post_draw
		if i == 5: world.fx.chips(gs[1].centre(), Vector3.UP, world.mats.goblin, 14, 5); world.hud.mark(true); await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/home/claude/f%d.png" % i); wipe(); c.members = []; p.set_physics_process(true)
	get_tree().quit()
