extends Node
## Dev only. "bot": plays the camps and reports difficulty. "fuzz": random inputs, looks for breakage.
var t
var world
var p: Player
func aim_at(q: Vector3, k := .2): var d: Vector3 = q - p.cam.global_position; p.rotation.y = lerp_angle(p.rotation.y, atan2(-d.x, -d.z), k); p.head.rotation.x = lerpf(p.head.rotation.x, clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.2, 1.2), k)
func bot():
	p = world.player; var W: Weapons = world.weapons
	for skill in ["never dodges", "dodges half", "rifle only"]:
		for ci in 3:
			world._make_camps(); await t.f(4); var k: Camp = world.camps[ci]; var c := k.global_position; W.current = 1 if skill == "rifle only" else 0; W.ammo = 20; var s := c + Vector3(17, 0, 0); s.y = world.hgt(s.x, s.z) + .3; await t.at(s, PI / 2); p.hp = 100; p._safe = 0; var took := [0]; var f := func(_x): took[0] += 1
			p.was_hurt.connect(f); var time := 0.0; var low := 100.0; var seen := {}
			for i in 120 * 60:
				await t.f(); time += 1 / 120.0; low = minf(low, p.hp); if k.cleared or p.dead: break
				var g: Skeleton = null; var bd := 999.0
				for x in k.members: if is_instance_valid(x) and not x.dead: var d: float = x.global_position.distance_to(p.global_position) + (6.0 if x.K.has("keep") else 0.0); if d < bd: bd = d; g = x
				if g == null: continue
				aim_at(g.centre(), .15); var dist := g.global_position.distance_to(p.global_position)
				if W.current == 0:
					if dist > 2.4: t.dn("fwd")
					else: t.up("fwd")
					if dist < 3.2 and i % 22 == 0: t.dn("attack")
					elif i % 22 == 4: t.up("attack")
				else:
					if dist < 6: t.dn("back"); t.up("fwd")
					elif dist > 16: t.dn("fwd"); t.up("back")
					else: t.up("fwd"); t.up("back")
					if dist < 24 and W.reload_t <= 0: t.dn("attack")
					else: t.up("attack")
				if skill == "dodges half":
					for x in k.members: if is_instance_valid(x) and x.state == Skeleton.G.WINDUP and x._t > x._dur * .8 and not seen.has([x, x._clock - x._t]) and x.global_position.distance_to(p.global_position) < 6: seen[[x, x._clock - x._t]] = 1; if randf() < .5: t.dn("left"); await t.tap("dash"); t.up("left")
			print("BOT %-14s camp %d (%d skeletons): %s in %4.1f s, hit %d times, lowest health %d" % [skill, ci, k.total, "cleared" if k.cleared else ("DIED" if p.dead else "timeout, %d left" % k.left()), time, took[0], low]); t.clear(); t.up("attack"); t.up("back"); p.was_hurt.disconnect(f); await t.sec(2.6)
	get_tree().quit()
func fuzz():
	world.factory.bag = {"plate": 9999, "rod": 9999, "wood": 999, "coal": 99}; p = world.player; var acts := ["fwd", "back", "left", "right", "jump", "dash", "crouch", "grab", "attack", "aim", "reload", "swap", "build", "use", "recipe", "remove", "slot_next", "slot_prev", "attack"]; var worst := 0.0; var falls := 0; var last := p.global_position; var deaths := [0]; p.died.connect(func(): deaths[0] += 1); var jumps := 0
	for i in 120 * 600:
		if i % 9 == 0:
			var a: String = acts.pick_random()
			if Input.is_action_pressed(a): t.up(a)
			else: t.dn(a)
		if i % 5 == 0: p.look(randfn(0, .12), randfn(0, .05))
		if i % 6000 == 0: var c: Vector3 = [Vector3(-4, 0, 28), Vector3(-9, 0, 24), world.camps.pick_random().global_position, Vector3(12, 0, -24), Vector3(-20, 0, 0), Vector3(55, 0, -10)].pick_random(); c += Vector3(9, 0, 9); c.y = world.hgt(c.x, c.z) + 1; p.teleport(c, 0); last = c
		await t.f(); var q := p.global_position
		if not q.is_finite() or not p.velocity.is_finite(): print("FUZZ not finite at step ", i); break
		if q.y < world.hgt(q.x, q.z) - 1.5: 
			falls += 1; print("FUZZ under the ground at ", q, " state ", p.state)
			p.teleport(Vector3(q.x, world.hgt(q.x, q.z) + 1, q.z), 0)
		if q.distance_to(last) > 1.2 and i % 6000 > 3 and not p._safe > .3: 
			jumps += 1; print("FUZZ jumped ", q.distance_to(last), " m at ", q, " state ", p.state)
		last = p.global_position; worst = maxf(worst, p.velocity.length())
	print("FUZZ built %d machines, %d belts, %d pipes" % [world.factory.machines.size(), world.factory.belts.size(), world.factory.pipes.size()])
	print("FUZZ done: top speed %.0f, under ground %d, sudden jumps %d, deaths %d, cleared %d" % [worst, falls, jumps, deaths[0], world.camps.filter(func(c): return c.cleared).size()]); get_tree().quit()
