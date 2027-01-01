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
func gob(d: Vector3, kind := 0, awake := false, pick := 0) -> Skeleton:
	var g := Skeleton.new(); g.world = world; g.camp = c; g.kind = kind; g.pick = pick; g.size = 1.0; g.position = d; c.add_child(g); c.members.append(g)
	if awake: g._go(Skeleton.G.CHASE); g._cool = .05
	else: g.set_physics_process(false)
	return g
func wipe(): for g in c.members: if is_instance_valid(g): g.queue_free()
func fresh(yaw := 0.0): wipe(); c.members = []; c.tokens = 2; c.downs = 0; for a in ["attack", "aim"]: Input.action_release(a)
func at(): fresh(); await t.f(2); world.weapons._swing = {}; world.weapons.reload_t = 0; world.weapons.ammo = 20; p.stamina = 3; await t.at(O); p.head.rotation.x = -.25; p.hp = 100; p._safe = 0; await t.f(4)
func full_bag() -> Bag: var b := Bag.new(); b.guns = [Guns.rifle()]; return b # a rifle with everything on it
func run() -> bool:
	var new_bag: Bag = world.weapons.bag; world.weapons.bag = full_bag(); world.pack.bag = world.weapons.bag; world.weapons.wear(); p = world.player; c = FakeCamp.new(); world.add_child(c); var W: Weapons = world.weapons; var F := Vector3(0, 0, -1)
	W.current = 0; await at(); var g := gob(O + F * 1.9); await t.f(3); await t.tap("attack"); await t.f(50); t.ok("Sword light hit", absf(g.hp - 50) < .1, "%.0f left" % g.hp)
	await at(); g = gob(O + F * 1.9); var b := gob(O - F * 1.9); await t.f(3); await t.tap("attack"); await t.f(50); t.ok("Swings only hit in front", g.hp < 80 and b.hp > 79)
	await at(); g = gob(O + F * 5.4); await t.f(3); await t.tap("attack"); await t.f(50); t.ok("Out of reach misses", g.hp > 79)
	await at(); g = gob(O + F * 3.6); g.set_physics_process(true); await t.f(3); t.dn("attack"); await t.sec(.5); t.up("attack"); await t.f(3); var lunge := p.hspeed(); await t.sec(.5); t.ok("Heavy lunges and kills", lunge > 12 and (not is_instance_valid(g) or g.dead), "%.1f m/s" % lunge)
	await at(); g = gob(O + F * 8.5); await t.sprint(); await t.sec(.35); while p.global_position.distance_to(g.global_position) > 3.6: await t.f()
	var was := p.sprinting; await t.tap("attack"); await t.f(32); t.ok("Sprint attack hits hard, then ends the sprint", was and absf(g.hp - 20) < .1 and not p.sprinting, "%.0f left" % g.hp); await t.sec(.4); t.ok("Back to walking speed after it", p.hspeed() < 6.2, "%.1f" % p.hspeed()); t.clear()
	# rifle
	W.current = 1; W._swap = 0; await at(); p.head.rotation.x = -.15; g = gob(O + F * 8); p.head.rotation.x = -atan2(p.cam.global_position.y - (O.y + 1.15), 8.0); t.dn("aim"); await t.sec(.3); t.dn("attack"); await t.f(3); t.up("attack"); await t.f(12); t.ok("Gun body shot", absf(g.hp - 46) < .1 and W.ammo == 19, "%.0f left" % g.hp)
	p.head.rotation.x = -atan2(p.cam.global_position.y - (O.y + 1.66), 8.0); await t.sec(.3); var h0 := g.hp; await t.tap("attack"); await t.f(12); t.ok("Headshot does more", h0 - g.hp > 35, "%.0f" % (h0 - g.hp)); t.up("aim")
	await at(); await t.sprint(); await t.sec(.5); t.dn("crouch"); await t.f(6); t.dn("attack"); await t.f(40); t.up("attack"); t.ok("Sliding shots use ammo", p.state == Player.S.SLIDE and W.ammo < 20, W.ammo); t.clear()
	W.current = 0
	# skeletons: every attack of every kind, one at a time
	for k in Arsenal.KINDS.size():
		for a in Arsenal.KINDS[k].attacks.size():
			var A: Dictionary = Arsenal.KINDS[k].attacks[a]; await at(); p.teleport(O, 0); var far: float = clampf((A.near + minf(A.far, A.near + 6)) * .5, .9, 11); g = gob(O + F * far, k, true); g._cool = 99; await t.f(4); g._token = true; c.tokens -= 1; g.attack = a; g.A = A; g._foe = p; g._go(Skeleton.G.WINDUP, A.wind); var first := -1.0; var n := 0; var last := 100.0
			for i in 480:
				await t.f(); g._cool = 99; if p.hp < last - .5: n += 1; if first < 0: first = i / 120.0
				last = p.hp; if g.state == Skeleton.G.CHASE and get_tree().get_nodes_in_group("zone").is_empty() and get_tree().get_nodes_in_group("shot").is_empty(): break
			t.ok("%s: %s hits, after a warning" % [Arsenal.KINDS[k].name, A.clip], n >= 1 and first >= .5 and c.tokens == 2, "%d hits, first after %.2f s, health %.0f, from %.1f m, turns %d" % [n, first, p.hp, far, c.tokens])
	# and none of them reaches a player who gets out of the way
	var clean := []; for k in Arsenal.KINDS.size():
		for a in Arsenal.KINDS[k].attacks.size():
			var A: Dictionary = Arsenal.KINDS[k].attacks[a]; if A.clip in ["Staff_Cast"]: continue # that one follows you: it has to be hit or outrun
			await at(); var far: float = clampf((A.near + minf(A.far, A.near + 6)) * .5, .9, 11); g = gob(O + F * far, k, true); g._cool = 99; await t.f(4); g.attack = a; g.A = A; g._foe = p; g._go(Skeleton.G.WINDUP, A.wind); var gone := false
			for i in 480:
				await t.f(); g._cool = 99; if not gone and (g.state == Skeleton.G.WINDUP and g._t > A.wind - .06 and A.get("does", "") not in ["shot", "volley", "erupt"] or g.state == Skeleton.G.STRIKE and g._t > .12): gone = true; p.global_position += Vector3(5.5, 0, 6.5); p.velocity = Vector3.ZERO
				if g.state == Skeleton.G.CHASE and get_tree().get_nodes_in_group("zone").is_empty() and get_tree().get_nodes_in_group("shot").is_empty(): break
			if p.hp < 99: clean.append("%s %.0f" % [A.clip, p.hp])
	t.ok("Getting out of the way always works", clean.is_empty(), clean)
	await at(); g = gob(O + F * 5, Arsenal.HAMMER, true); g._cool = 99; await t.f(3); var A0: Dictionary = g.K.attacks[0]; g.A = A0; g._foe = p; g._go(Skeleton.G.WINDUP, A0.wind); for i in 200: await t.f(); if g.state == Skeleton.G.STRIKE: break
	await t.tap("jump"); await t.sec(.7); t.ok("Jumping clears a hammer's shockwave", p.hp > 99, p.hp)
	await at(); g = gob(O + F * 6, 0, true); var hits := 0; var wind := 0.0; var warned := true; var last := 100.0
	for i in 1200:
		await t.f(); if g.state == Skeleton.G.WINDUP: wind = maxf(wind, g._t)
		if p.hp < last - .5: hits += 1; warned = warned and (wind > .45 or g.state == Skeleton.G.STRIKE); wind = 0
		last = p.hp
	t.ok("Fights on its own, always after a wind-up", hits >= 2 and warned, "%d hits in 10 s" % hits)
	await at(); g = gob(O + F * 1.6, 0, true); for i in 400: await t.f(); if g.state == Skeleton.G.WINDUP and g._t > .2: break
	var mid_wind := g.state == Skeleton.G.WINDUP; g.hit(30, F * 5, false); await t.f(20); t.ok("Hitting one mid wind-up stops the attack", mid_wind and g.state == Skeleton.G.STAGGER and p.hp > 99 and c.tokens == 2, "wound up %s, state %d, health %.0f, turns %d" % [mid_wind, g.state, p.hp, c.tokens])
	await at(); g = gob(O + F * 1.8, Arsenal.AXE, true); for i in 600: await t.f(); if g.state == Skeleton.G.WINDUP and g._t > .1: break
	g.hit(30, F * 5, false); await t.f(2); var on := g.state in [Skeleton.G.WINDUP, Skeleton.G.STRIKE]; g.hit(30, F * 5, true); await t.f(2); t.ok("Big ones shrug off light hits, not heavy ones", on and g.state == Skeleton.G.STAGGER, "%s, then state %d" % [on, g.state])
	await at(); for i in 5: gob(O + Vector3(cos(i * 1.2), 0, sin(i * 1.2)) * 5, i, true)
	var most := 0; for i in 900: await t.f(); p.hp = 100; most = maxi(most, c.members.filter(func(x): return is_instance_valid(x) and x.state in [Skeleton.G.WINDUP, Skeleton.G.STRIKE]).size())
	t.ok("Never more than two attack at once", most > 0 and most <= 2, most)
	await at(); p.state = Player.S.DASH; p.hurt(20, O + F); var d0 := p.hp; p.state = Player.S.NORMAL; p.hurt(20, O + F); var d1 := p.hp; p.hurt(20, O + F); t.ok("Dash avoids hits, and hits cannot stack", d0 > 99 and absf(d1 - 80) < .1 and p.hp == d1)
	if world.own.puppet:
		var u: Puppet = world.own.puppet; u._chest.vel = Vector3.ZERO; await at(); p.state = Player.S.DASH; p.hurt(20, O + F); var missed := u._chest.vel.length(); p.state = Player.S.NORMAL; var see := p.cam.global_basis; p.hurt(20, O + F); t.ok("A hit throws the body back, a dodged one doesn't, and your aim stays put", missed < .01 and u._chest.vel.length() > 3 and (u.global_basis * Vector3(-u._blow.x, 0, -u._blow.z)).dot(-F) > 0 and p.cam.global_basis.is_equal_approx(see), "%.1f" % u._chest.vel.length())
	await t.sec(4.0); d0 = p.hp; await t.sec(2.5); t.ok("Health comes back after 5 s", d0 < 80.1 and p.hp > 90, "%.0f" % p.hp)
	var back := []; for k in [Arsenal.HATCHET, Arsenal.BOW, Arsenal.CROSSBOW, Arsenal.STAFF]:
		await at(); g = gob(O + F * 11, k, true); g._cool = 99; await t.f(3); g.A = g.K.attacks[0]; g._foe = p; g._go(Skeleton.G.WINDUP, g.A.wind); var s: Shot = null
		for i in 900:
			await t.f(); for r in get_tree().get_nodes_in_group("shot"): s = r
			if is_instance_valid(s) and s.global_position.distance_to(p.cam.global_position) < 2.4 + s.vel.length() * .20: break
		if not is_instance_valid(s): continue
		p.rotation.y = atan2(-(s.global_position - p.global_position).x, -(s.global_position - p.global_position).z); p.head.rotation.x = 0; await t.tap("attack"); await t.sec(.9); if g.hp < g.hp_max: back.append(g.K.name)
	t.ok("Every kind of shot can be knocked back", back.size() == 4, back)
	# a real camp
	fresh(); var k: Camp = world.camps[0]; var cp := k.global_position; p.hp = 100; await t.at(Vector3(cp.x + 14, world.hgt(cp.x + 14, cp.z) + .3, cp.z), deg_to_rad(90)); var near := 0; var when := 0.0
	for i in 600: # one of them is asleep and takes longer to get up
		await t.f(); p.hp = 100; var n0 := k.members.filter(func(x): return x.global_position.distance_to(p.global_position) < 5).size()
		if n0 > near: near = n0; when = i / 120.0
	t.ok("Camp wakes up and swarms", k.awake and near >= 3, "%d close, after %.1f s" % [near, when])
	var low := 9.9; for x in k.members: low = minf(low, x.global_position.y - world.hgt(x.global_position.x, x.global_position.z))
	t.ok("Skeletons stay on the ground", low > -.3, "%.2f" % low)
	for x in k.members: if is_instance_valid(x): x.hit(999, Vector3.UP, true)
	await t.sec(1.6); t.ok("Clearing a camp", k.cleared and k.left() == 0)
	world.get_tree().call_group("dropped", "free"); world.own.global_position = p.global_position; p.hp = 5; p._safe = 0; p.hurt(20, cp); var died := p.dead; await t.sec(1.8); var fell: Array = world.get_tree().get_nodes_in_group("dropped"); t.ok("What you held falls to the ground", fell.size() == 1 and fell[0].linear_velocity.length() < .6 and absf(fell[0].global_position.y - world.hgt(fell[0].global_position.x, fell[0].global_position.z)) < .5, fell.map(func(r): return [r.linear_velocity.length(), r.global_position - p.global_position, r.global_position.y - world.hgt(r.global_position.x, r.global_position.z), r.get_child(0).name])); await t.sec(.6); t.ok("Death, then back at the start", died and not p.dead and p.hp > 99 and Vector2(p.global_position.x, p.global_position.z).distance_to(world.SPAWN) < 3); t.ok("Cleared camps stay cleared", k.cleared and k.left() == 0)
	var nb: int = world.find_children("*", "StaticBody3D", true, false).size(); world._make_camps(); await t.f(4); world._make_camps(); await t.f(4); t.ok("Restarting leaves nothing behind", world.find_children("*", "StaticBody3D", true, false).size() == nb and world.camps.size() == 3 and world.camps[0].left() == world.camps[0].total, nb)
	var kinds := {}; for sb0 in world.find_children("*", "StaticBody3D", true, false): var mk: String = sb0.get_meta("made_of", "none"); kinds[mk] = kinds.get(mk, 0) + 1
	W.current = 1; W.reload_t = 0; W.ammo = 20; await t.sec(.2); var h: Transform3D = Gear.fk(W.arms.sk, "Pistol_Aim_Neutral", 0.0)[W.arms.sk.find_bone("hand_r")]; var ahead := (h.basis * W.arms.hold.lv.basis * Vector3(0, 0, -1)).normalized(); t.ok("The gun points where you look", ahead.dot(Vector3(0, 0, 1)) > .999, ahead); W.current = 0
	var names := Avatar.moves().get_animation_list(); var missing := Arms.BASES.filter(func(x): return not x in names) + ["Pistol_Reload", "Pistol_Shoot"].filter(func(x): return not x in names); for k0 in Weapons.SWINGS.values(): if not k0.clip in names or k0.has("after") and not k0.after in names: missing.append(k0.clip)
	for k0 in Arsenal.KINDS: for a0 in k0.attacks: if not a0.clip in names: missing.append(a0.clip)
	var lost := []; var gp: Node = load("res://models/spark_guns.glb").instantiate()
	for g0 in Guns.SPARK: for s0 in Guns.SLOTS: if Guns.SPARK[g0].has(s0) and gp.find_child("%s_%s" % [g0, s0], true, false) == null: lost.append(g0 + " " + s0)
	t.ok("Every gun part has its model", lost.is_empty(), "%d of them, missing %s" % [gp.find_children("*", "MeshInstance3D", true, false).size(), lost]); gp.free()
	var bad := []; var bar := Node3D.new()
	for look in 4:
		var m := Avatar.body(look); var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]; var D := Avatar.dress(world, look); var im: MeshInstance3D = m.find_children("*", "MeshInstance3D", true, false)[0]
		for i in im.mesh.get_surface_count(): if not D.has(im.mesh.surface_get_material(i).resource_name): bad.append([look, im.mesh.surface_get_material(i).resource_name])
		for bg_ in [Guns.first(), Guns.rifle(), {"n": "", "p": {"Chamber": Guns.part("Chamber", "mist_rifle"), "Barrel": Guns.part("Barrel", "mist_rifle")}}]:
			var g_: String = bg_.p.Chamber.g; var n := Gear.gun(world, false, Guns.look(bg_))
			for which in ["right", "left"]: var H := Gear.hold_of(n, sk, which, look); if H.is_empty() or H.bend.size() != 15 or not (H.at as Transform3D).origin.is_finite() or (H.at as Transform3D).origin.length() > .8: bad.append([g_, which])
			n.free()
		m.free()
	bar.free(); t.ok("Both hands have a place on every gun, for every body and outfit", bad.is_empty(), bad)
	W.current = 1; W.aim = 0; W.bloom = 0; await at(); await t.sec(.4); var calm := W.spread(); t.dn("aim"); await t.sec(.4); var aimed := W.spread(); t.up("aim"); await t.sec(.4); W.ammo = 20; t.dn("attack"); await t.sec(.6); var hot := W.spread(); t.up("attack"); await t.sec(1.0); var cool := W.spread()
	t.dn("fwd"); await t.sec(.5); var walk := W.spread(); t.clear(); t.ok("Spread: tight when aiming, wider when moving or firing, and it settles", aimed < calm * .4 and walk > calm + .3 and hot > calm + .3 and absf(cool - calm) < .05, "aimed %.2f, still %.2f, walking %.2f, firing %.2f" % [aimed, calm, walk, hot])
	# building guns
	var rr := RandomNumberGenerator.new(); rr.seed = 5; var odd := []; var lo := {}; var hi := {}; var fam := {}
	for z in 400:
		var g_ := Guns.random_gun(rr); var s_ := Guns.stats(g_); fam[s_.kind] = fam.get(s_.kind, 0) + 1
		for k_ in ["damage", "rate", "mag", "reload", "range", "weight", "melee", "spread", "dps"]: lo[k_] = minf(lo.get(k_, INF), s_[k_]); hi[k_] = maxf(hi.get(k_, -INF), s_[k_])
		if s_.damage * Weapons.HEAD * (1 + s_.fx.get("dead", 0.0)) * (1 + s_.fx.get("first", 0.0)) * (1 + s_.fx.get("last", 0.0)) > Net.MOST_HIT or s_.dps > Net.MOST_RATE * .8 or s_.mag < 1 or s_.range > Guns.MOST_RANGE or g_.n == "": odd.append(g_.n)
		if z < 120:
			var n_ := Gear.gun(world, false, Guns.look(g_))
			for which in ["right", "left", "magazine"]: var H_ := Gear.hold_of(n_, W.arms.sk, which, z % 2); if H_.is_empty() or H_.bend.size() != 15 or (H_.at as Transform3D).origin.length() > .9: odd.append([g_.n, which, Guns.look(g_)])
			n_.free()
	t.ok("Random guns make sense, and hands fit every mix of parts", odd.is_empty() and fam.size() == Guns.SPARK.size(), "%s %s" % [fam, odd.slice(0, 3)]); print("      ranges: ", Array(lo.keys()).map(func(k_): return "%s %.1f-%.1f" % [k_, lo[k_], hi[k_]]))
	var bg := full_bag(); var m0 := bg.gun(); var np := Guns.part("Chamber", "mist_rifle", 3); var ns := Guns.part("Stock", "mist_rifle", 2); bg.add_part(np); bg.add_part(ns); var e1 := bg.fit(m0, np); var e2 := bg.fit(m0, ns); var e3 := bg.take_off(m0, "Chamber"); var e4 := bg.take_off(m0, "Barrel")
	t.ok("Parts swap, and nothing is lost", e1 == "" and e2 == "" and e3 != "" and e4 == "" and m0.p.Chamber.q == 3 and m0.p.Stock.q == 2 and not m0.p.has("Barrel") and bg.parts.map(func(q): return q.s) == ["Chamber", "Stock", "Barrel", "Foregrip"] and bg.fit(m0, bg.parts[3]) != "" and bg.parts.size() == 4 and bg.fit(m0, bg.parts[2]) == "" and bg.fit(m0, bg.parts[2]) == "" and m0.p.size() == 5 - int(not m0.p.has("Sight")), [e1, e2, e3, e4, bg.parts])
	var one := bg.apart(0); bg.add_gun(Guns.random_gun(rr)); var pc: int = bg.guns[1].p.size(); var had := bg.parts.size(); var two := bg.apart(1); t.ok("Taking a gun apart gives its parts back", one != "" and two == "" and bg.parts.size() == had + pc and bg.guns.size() == 1)
	var js = JSON.parse_string(JSON.stringify({"p": bg.parts})); t.ok("Parts survive saving", js.p.map(func(q): return Guns.clean(q)) == bg.parts)
	t.ok("Nonsense from other computers is thrown away", Guns.clean_look({"Chamber": "laser_9"}) == Gear.PARTS and not Guns.clean_look({"Chamber": "mist_rifle", "Barrel": "../x"}).has("Barrel") and Guns.clean_look(7) == Gear.PARTS)
	# a core that fires many at once
	var keep := W.bag; W.bag = full_bag(); W.current = 1; W.wear(); W.reload_t = 0; W.st = W.st.merged({"pellets": 8, "damage": 15.0}, true); await at(); g = gob(O + F * 5); p.head.rotation.x = -atan2(p.cam.global_position.y - (O.y + 1.1), 5.0); await t.sec(.3); W.ammo = W.st.mag; var a0 := W.ammo; await t.tap("attack"); var n0 := get_tree().get_nodes_in_group("bullet").size(); await t.f(14)
	t.ok("A core can fire a cloud", a0 == W.st.mag and W.ammo == a0 - 1 and n0 == 8 and g.hp < 40, "%d pellets, %.0f left, ammo %d then %d of %d" % [n0, g.hp, a0, W.ammo, W.st.mag]); g = gob(O + F * 1.8); await t.sec(.3); var h1: float = g.hp; await t.tap("bash"); await t.sec(.3); t.ok("Shoving with the gun hurts", h1 - g.hp > 20, "%.0f" % (h1 - g.hp))
	# every effect does what it says
	var fxs := {}; var tell := func(n_: String, good: bool, d_): fxs[n_] = good; if not good: print("      ", n_, " ", d_)
	var arm := func(id: String): var g_ := Guns.rifle(); var s_: String = Guns.FX[id].s; g_.p[s_] = Guns.part(s_, "mist_rifle", 4, 0.0, id); W.bag.guns = [g_]; W.bag.using = 0; W.wear(); W.ammo = W.st.mag; W._shot_t = 0; W._fires = {}; W._steam = 0
	var clear_ := func(): for x in get_tree().get_nodes_in_group("enemy"): if x.camp == c: x.dead = true; x.queue_free()
	for id in Guns.FX:
		clear_.call(); await at(); await t.f(3); arm.call(id); var a_ := gob(O + F * 6); var b_ := gob(O + F * 7.5 + F.cross(Vector3.UP) * 1.4); for x in [a_, b_]: x.hp = 500; x.hp_max = 500; x.set_physics_process(false)
		var V: float = W.st.fx[id]; var mid_: Vector3 = a_.centre()
		match id:
			"ember": W.land(a_, 40, Vector3.ZERO, mid_, W.st.fx); var h_ := a_.hp; await t.sec(3.0); tell.call(id, h_ - a_.hp > 40 * V * .8 and h_ - a_.hp < 40 * V + 1, [h_, a_.hp, V])
			"storm": W.land(a_, 40, Vector3.ZERO, mid_, W.st.fx); tell.call(id, absf(500 - b_.hp - 40 * V) < .1, b_.hp)
			"boom": W.land(a_, 40, Vector3.ZERO, mid_, W.st.fx); tell.call(id, absf(500 - b_.hp - 40 * V) < .1, b_.hp)
			"chill": W.land(a_, 40, Vector3.ZERO, mid_, W.st.fx); tell.call(id, a_._slow_t > 1.5 and absf(a_._slow - V) < .01, a_._slow)
			"bounce": var y_ := Bullet.fire(world, p.global_position + Vector3.UP * .5, Vector3(0, -1, 0)); y_.fx = W.st.fx; y_.far = 60; await t.f(40); tell.call(id, a_.hp < 500 or b_.hp < 500, [a_.hp, b_.hp])
			"lance": b_.global_position = a_.global_position + F * 1.5; var y_ := Bullet.fire(world, mid_ - F * 3, F); y_.fx = W.st.fx; await t.f(12); tell.call(id, a_.hp < 500 and b_.hp < 500, [a_.hp, b_.hp])
			"twin":
				for z in 60: W._fire(); W.ammo = W.st.mag
				var r_ := get_tree().get_nodes_in_group("bullet").size(); tell.call(id, r_ > 66 and r_ < 100, r_); for q in get_tree().get_nodes_in_group("bullet"): q.free()
			"last": for w_ in [[W.st.mag, 1.0], [3, 1 + V]]: W.ammo = w_[0]; W._fire(); var q: Bullet = get_tree().get_nodes_in_group("bullet")[-1]; tell.call(id + str(w_[0] == 3), absf(q.boost - w_[1]) < .01, q.boost); q.free()
			"feast": a_.hp = 5; W.ammo = 2; W.land(a_, 40, Vector3.ZERO, mid_, W.st.fx); tell.call(id, W.ammo == 2 + ceili(W.st.mag * V), W.ammo)
			"steam": W._ready_t = 0; t.dn("attack"); await t.sec(1.0); var s1: float = W._steam; t.up("attack"); tell.call(id, s1 > .3, s1)
			"leech": p.hp = 50; a_.hp = 5; W.land(a_, 40, Vector3.ZERO, mid_, W.st.fx); tell.call(id, absf(p.hp - 50 - V) < .1, p.hp); p.hp = 100
			"quake": a_.global_position = O - F * 4; W._shove(); tell.call(id, a_.hp < 500 and b_.hp == 500, [a_.hp, b_.hp])
			"chase": a_.hp = 5; W.land(a_, 40, Vector3.ZERO, mid_, W.st.fx); await t.f(3); tell.call(id, absf(p.heft - 1 - V) < .05, p.heft); W._rush = 0
			"dead", "first": var q := Bullet.fire(world, (mid_ if id == "first" else a_.zones()[0][0]) - F * 2, F); q.fx = W.st.fx; await t.f(8); var w_: float = 34 * (1 + V) * (Weapons.HEAD if id == "dead" else 1.0); tell.call(id, absf(500 - a_.hp - w_) < .5, [500 - a_.hp, w_])
	clear_.call(); t.ok("All 15 gun effects do what they say", Guns.FX.size() == 15 and fxs.size() == 16 and not false in fxs.values(), fxs)
	# cores that don't fire bullets: the rocket launcher, bomb launcher and flamethrower will use these
	var ways := {}
	for md in ["missile", "grenade", "flame"]:
		clear_.call(); for q in get_tree().get_nodes_in_group("payload"): q.free()
		await at(); W.bag.guns = [Guns.rifle()]; W.bag.using = 0; W.wear(); W.st = W.st.merged({"mode": md, "blast": 3.5, "range": 10.5 if md == "flame" else 80.0, "damage": 11.0 if md == "flame" else 95.0}, true); W.ammo = W.st.mag; W.reload_t = 0; W._shot_t = 0; W._fires = {}; W.bloom = 0; var x1 := gob(O + F * 6); var x2 := gob(O + F * 7.3); for x in [x1, x2]: x.hp = 2000; x.hp_max = 2000; x.set_physics_process(false)
		p.velocity = Vector3.ZERO; p.head.rotation.x = -atan2(p.cam.global_position.y - (O.y + 1.05), 6.0); await t.sec(.3); var a1 := W.ammo; t.dn("attack"); await t.sec(.75); t.up("attack"); await t.sec(.9); ways[md] = x1.hp < 1995 - 40 and x2.hp < 2000 and W.ammo < a1
	t.ok("Rockets, bombs and flames work", ways.size() == 3 and not false in ways.values(), ways)
	clear_.call(); await at(); var up0 := p.global_position.y; var rk := Payload.fire(world, "missile", p.global_position + Vector3.UP * .1, Vector3.DOWN * 30, W); await t.f(25); t.ok("A rocket at your feet throws you up and does not hurt", p.global_position.y > up0 + 1.0 and p.hp > 99, "%.1f m, health %.0f" % [p.global_position.y - up0, p.hp]); await t.sec(1.5)
	W.bag = keep; W.wear(); W.ammo = 20; await t.sec(.6); p.head.rotation.x = 0
	Input.action_press("bag"); await t.f(4); Input.action_release("bag"); await t.f(4); var shut_: bool = world.pack.visible and not Inp.on; world.pack._random(); var before_ := W.st; Input.action_press("bag"); await t.f(4); Input.action_release("bag"); await t.f(4)
	t.ok("E opens the bag, and the gun you pick there ends up in your hands", shut_ and not world.pack.visible and Inp.on and W.bag.using == W.bag.guns.size() - 1 and W.st != before_, [shut_, world.pack.visible, Inp.on, W.bag.using, W.bag.guns.size(), W.st.kind]); W.bag = full_bag(); world.pack.bag = W.bag; W.wear(); W.ammo = 20
	await at(); await t.sec(.3); W.ammo = 20; var look0 := p.head.rotation.x; var yaw0 := p.rotation.y; t.dn("attack"); await t.sec(1.0); t.up("attack"); await t.sec(.8); t.ok("Shooting never drags your aim away", absf(p.head.rotation.x - look0) < .0001 and absf(p.rotation.y - yaw0) < .0001 and p.cam.rotation.length() < .001, "%d shots, %.4f off" % [20 - W.ammo, absf(p.head.rotation.x - look0) + p.cam.rotation.length()])
	# blending: change the pose at once, and what is shown must not jump, then arrive. The second change comes in the middle of the first
	var es := Skeleton3D.new(); add_child(es)
	for bi in 3: es.add_bone("b%d" % bi); es.set_bone_rest(bi, Transform3D())
	var ez := Ease.new(); es.add_child(ez); var seen_ := []; ez.modification_processed.connect(func(): seen_.append(es.get_bone_pose_rotation(2).get_angle()))
	for step in [[0.0, 6], [1.0, 12], [-.5, 60]]:
		ez.cut(.2)
		for z in step[1]: es.set_bone_pose_rotation(2, Quaternion(Vector3.UP, step[0] + .0001 * (z % 2))); await t.f()
	var jump_ := 0.0
	for si in range(1, seen_.size()): jump_ = maxf(jump_, absf(seen_[si] - seen_[si - 1]))
	t.ok("Animations flow into each other, even when interrupted", seen_.size() > 20 and jump_ < .16 and absf(seen_[-1] - .5) < .01, "biggest step %.3f of 1.5, ends at %.2f" % [jump_, seen_[-1]]); es.free()
	await at(); await t.sec(.3); for r in get_tree().get_nodes_in_group("bullet"): r.free()
	W.ammo = 20; W._fire(); var rs := get_tree().get_nodes_in_group("bullet"); var br := W.barrel(); t.ok("Rounds leave from the tip of the barrel, the way it points", rs.size() == 1 and rs[0].global_position.distance_to(br[0]) < .02 and rad_to_deg((rs[0].vel as Vector3).angle_to(br[1])) < W.spread() + .3, "%.1f degrees off" % rad_to_deg((rs[0].vel as Vector3).angle_to(br[1])))
	W.ammo = W.st.mag
	t.ok("Every move has its animation", missing.is_empty(), missing)
	t.ok("Trees are wood, ground is ground", kinds.get("wood", 0) > 10 and kinds.get("ground", 0) == 1 and not kinds.has("none"), kinds)
	for mk in ["wood", "metal", "cloth", "ground", "stone"]: var sb := StaticBody3D.new(); sb.set_meta("made_of", mk); world.impact({"collider": sb, "position": p.global_position, "normal": Vector3.UP}); sb.free()
	await spark(); W.bag = new_bag; world.pack.bag = new_bag; W.wear(); fresh(); return true
func spark(): # our own guns: one of them in your hands from the start, loaded by hand
	var W: Weapons = world.weapons; var F := Vector3(0, 0, -1); var b := Bag.new(); W.bag = b; world.pack.bag = b; W.current = 1; W.wear(); W.ammo = W.st.mag; W.reload_t = 0; var S := W.st
	t.ok("You start with the bare spark rifle and nothing else", b.guns.size() == 1 and b.parts.is_empty() and b.gun().p.keys() == ["Chamber"] and b.gun().p.Chamber.g == "mist_rifle" and S.cells == 3 and S.shots == 10 and S.mag == 30 and S.damage == 34 and S.rate == 8 and S.range == 28 and S.kind == "Rifle", "%.0f damage, %.1f kg, %.2f s to fill" % [S.damage, S.weight, S.reload])
	var n: Node3D = world.own._gun; var H := ["right", "left", "magazine"].map(func(w): return Gear.hold_of(n, world.own._sk, w, 0)); t.ok("It has its cells, a place for both hands, and shoots from its own front", not n.has_node("Barrel") and not n.has_node("Stock") and absf((n.get_meta("muzzle") as Vector3).z + .145) < .01 and ["Chamber", "Cell0", "Cell1", "Cell2", "CellHand"].all(func(k): return n.has_node(k)) and not n.get_node("CellHand").visible and H.all(func(h): return h.has("at") and h.bend.size() == 15))
	var q_: Puppet = world.own.puppet
	if q_: # somebody else's shot arrives the same way: nobody holds a button down there, only shot() is called
		var tr: Node3D = q_.gun.get_node("Trigger"); var held := [q_.gun_on, q_.sprint, q_.load_t, q_.away, q_.firing]; q_.gun_on = true; q_.sprint = false; q_.load_t = -1; q_.away = 0; q_.firing = false; q_._blocked = 0; q_._squeeze = 0
		for i in 30: q_._finger(1 / 60.0)
		var rests := tr.rotation.x; q_.shot(1); q_._finger(1 / 60.0); var pulls := tr.rotation.x
		for i in 30: q_._finger(1 / 60.0)
		var back := tr.rotation.x; q_.sprint = true
		for i in 30: q_._finger(1 / 60.0)
		t.ok("The trigger goes back with the shot, on the same frame, and nobody touches it while sprinting", pulls < rests - .1 and is_equal_approx(back, rests) and absf(tr.rotation.x) < .001, [rests, pulls, back, tr.rotation.x]); q_.gun_on = held[0]; q_.sprint = held[1]; q_.load_t = held[2]; q_.away = held[3]; q_.firing = held[4]
	await at(); W.ammo = 30; var g := gob(O + F * 8); p.head.rotation.x = -atan2(p.cam.global_position.y - (O.y + 1.15), 8.0); t.dn("aim"); await t.sec(.4); await t.tap("attack"); t.up("aim"); await t.f(20); t.ok("It shoots what you aim at", g.hp < 80 - 30 and W.ammo == 29, "%.0f left, %d shots" % [g.hp, W.ammo])
	var R := Guns.stats(Guns.rifle()); var rn := Gear.gun(world, false, Guns.look(Guns.rifle())); t.ok("With a barrel, stock and sight on it, it gets better", R.range == 44 and R.spread < S.spread and R.melee > S.melee and R.steady > S.steady and rn.has_node("Foregrip") and (rn.get_meta("muzzle") as Vector3).z < -.4, "%.0f m, %.1f kg" % [R.range, R.weight]); rn.free()
	var drops := {}; var none := 0; var db := Bag.new(); db.r.seed = 5; var odd_ := []
	for i in 4000:
		db.parts = []; db.loot(false); if db.parts.is_empty(): none += 1; continue
		var d: Dictionary = db.parts[0]; var k: String = d.s; drops[k] = drops.get(k, 0) + 1
		var dg := Guns.first(); if k == "Foregrip": dg.p.Barrel = Guns.part("Barrel", "mist_rifle")
		if db.fit(dg, d) != "" or Guns.clean(d) != d or Guns.stats(dg).mag != 30: odd_.append(d)
	t.ok("Skeletons drop parts at the set rate, and they fit your rifle", absf((4000 - none) / 4000.0 - Bag.PART_DROP) < .03 and ["Barrel", "Stock", "Sight", "Foregrip"].all(func(k): return drops.get(k, 0) > 200) and not drops.has("Chamber") and odd_.is_empty(), drops)
	var I: Inventory = world.pack; var ib := Bag.new(); I.bag = ib; W.bag = ib; var nb_ := Guns.part("Barrel", "mist_rifle", 2, 0.0, "twin"); ib.parts = [nb_, Guns.part("Barrel", "mist_rifle")]; W.wear(); I.open(); var c1 := I._row.get_children().filter(func(x): return not x.is_queued_for_deletion()).size(); I.pick("Barrel"); var c2 := I._row.get_children().filter(func(x): return not x.is_queued_for_deletion()).size(); I.numbers(nb_, true); var more: bool = I._then.range > I._now.range
	I.put(nb_); var on_: bool = ib.gun().p.Barrel == nb_ and ib.parts.size() == 1; I.off("Chamber"); var kept_: bool = ib.gun().p.has("Chamber") and I._note.text != ""; I._random(); var two_: bool = ib.guns.size() == 2 and ib.using == 1; I.use(0); I.close(); await t.f(2); var held_: bool = world.own._gun.has_node("Barrel"); W.bag = b; I.bag = b; W.wear()
	t.ok("The gun screen: pick a place, see what a part would do, put it on, change guns", c1 == 1 and c2 == 2 and more and on_ and kept_ and two_ and held_ and not I.visible and Inp.on, [c1, c2, more, on_, kept_, two_, held_])
	# every cell counts on its own
	var got := []; W.ammo = 0; W._shot_t = 0; await t.tap("reload"); var t0 := 0.0
	for i in 600:
		if got.is_empty() or got[-1][0] != W.ammo: got.append([W.ammo, snappedf(t0, .01)])
		if W.reload_t <= 0: break
		await t.f(); t0 += 1 / 120.0
	t.ok("An empty rifle takes three cells, one at a time", got.map(func(q): return q[0]) == [0, 10, 20, 30] and absf(t0 - Guns.cell_time(3) / S.swap) < .06, got)
	W.ammo = 14; await t.tap("reload"); var two := W.load_n; await t.sec(Guns.cell_time(2) + .05); var full_ := W.ammo; W.ammo = 30; await t.tap("reload"); t.ok("It only takes the cells it needs", two == 2 and full_ == 30 and W.reload_t <= 0, [two, full_])
	W.ammo = 0; await t.tap("reload"); await t.sec(Guns.CELL_START + Guns.CELL_EACH * 1.2); var had := W.ammo; W._shot_t = 0; await t.tap("attack", 2); await t.f(4); t.ok("Shooting stops the loading, with what is in by then", had == 10 and W.reload_t <= 0 and W.ammo == 9, [had, W.ammo]); await t.f(10)
	db = Bag.new(); db.r.seed = 8; for i in 10: db.loot(true)
	t.ok("The last of a camp leaves a whole gun", db.guns.size() == 11 and db.guns.all(func(q): return q.p.has("Chamber") and q.n != ""), db.guns.map(func(q): return q.n))
	t.ok("Others see it, and nonsense is thrown out", Guns.clean_look(Guns.look(Guns.rifle())).Foregrip == "mist_rifle" and Guns.clean_look({"Chamber": "mist_rifle", "Barrel": "rifle_1"}) == {"Chamber": "mist_rifle"} and Guns.clean_look({"Chamber": "mist_rifle", "Sight": "mist_nothing"}) == {"Chamber": "mist_rifle"} and Guns.reach(Guns.look(Guns.rifle())) >= 44)
	var keep = FileAccess.get_file_as_string(Bag.FILE) if FileAccess.file_exists(Bag.FILE) else null; var old_gun := {"n": "Old Faithful", "p": {"Chamber": {"s": "Chamber", "g": "smg_6", "q": 0, "r": 0, "x": ""}, "Barrel": {"s": "Barrel", "g": "smg_6", "q": 0, "r": 0, "x": ""}}}; var mine := Guns.rifle(); mine.n = "Mine"; var mixed := {"n": "Mixed", "p": mine.p.merged({"Grip": old_gun.p.Barrel})}; var outs := []
	for sv in [{"guns": [old_gun, old_gun], "parts": [old_gun.p.Barrel], "using": 1, "v": 2}, {"guns": [old_gun, Guns.first(), old_gun, mine], "parts": [old_gun.p.Barrel, mine.p.Stock], "using": 3, "v": 3}, {"guns": [mixed], "parts": [], "using": 0, "v": 3}]:
		var w := FileAccess.open(Bag.FILE, FileAccess.WRITE); w.store_string(JSON.stringify(sv)); w.close(); var nb := Bag.new(); nb.load_save(); outs.append([nb.guns.size(), nb.gun().n, nb.parts.size(), nb.gun().p.size()])
	t.ok("Old guns are gone from your bag, and the rest is still there", outs == [[1, "Spark Rifle", 0, 1], [2, "Mine", 1, 5], [1, "Mixed", 0, 5]], outs)
	var bare_ := Guns.rifle(); bare_.p.erase("Foregrip"); var kinds_ := []
	for v_ in [4, 5]: # barrels used to bring a foregrip, so everyone who had one keeps it
		var w := FileAccess.open(Bag.FILE, FileAccess.WRITE); w.store_string(JSON.stringify({"guns": [bare_], "parts": [bare_.p.Barrel], "using": 0, "v": v_})); w.close(); var nb := Bag.new(); nb.load_save(); kinds_.append([nb.gun().p.has("Foregrip"), nb.parts.size()])
	t.ok("Nobody loses the foregrip their barrel came with", kinds_ == [[true, 2], [false, 1]], kinds_)
	if keep == null: DirAccess.remove_absolute(Bag.FILE)
	else: var w := FileAccess.open(Bag.FILE, FileAccess.WRITE); w.store_string(keep); w.close()
	# on screen it loads the same way for someone else
	var a := Avatar.new(); a.id = 3; a.title = "Friend"; a.gear = Guns.look(Guns.rifle()); a.world = world; world.add_child(a); var q := a.puppet; q.gun_on = true; q.load_from = 0; q.load_n = 3; q.leg = Hero.TALL; var bad := 0.0; var seen_ := 0; var was := Vector3.INF
	for i in range(-120, 400): # first it takes hold of the gun
		q.load_t = i / 120.0 if i >= 0 and i < int(Guns.cell_time(3) * 120) else -1.0; q.update(1 / 120.0); var hand: Vector3 = ((a._sk.get_bone_global_pose(a._sk.find_bone("hand_r")) * a._gun.transform).affine_inverse() * a._sk.get_bone_global_pose(a._sk.find_bone("hand_l"))).origin; if i > 0:
			bad = maxf(bad, hand.distance_to(was))
		was = hand; seen_ += int(a._gun.get_node("CellHand").visible)
	t.ok("The left hand carries the cells without jumping", bad < .05 and seen_ > 60 and not a._gun.get_node("CellHand").visible, "fastest %.1f cm in a tick, %d ticks with a cell" % [bad * 100, seen_]); a.free()
	# holding, sprinting, aiming and back: the hands find a new grip, no wrist breaks, and neither the hands nor the gun jump
	for g_ in [Guns.first(), Guns.rifle(), bare_]:
		a = Avatar.new(); a.id = 3; a.title = "Friend"; a.gear = Guns.look(g_); a.world = world; world.add_child(a); q = a.puppet; q.gun_on = true; q.leg = Hero.TALL; var worst := {}; var jump := 0.0; var drift := 0.0; was = Vector3.INF; var clock_ := Time.get_ticks_usec()
		for i in 720:
			q.sprint = i >= 180 and i < 420; q.speed = Vector3(0, 0, -9.5) if q.sprint else Vector3.ZERO; q.aim = clampf((i - 540) / 20.0, 0, 1); q.update(1 / 120.0); var how := "sprint" if q.sprint else "aim" if q.aim > .5 else "hold"
			if i % 180 > 90 and not (i >= 420 and i < 540): for x_ in ["r", "l"]: if x_ == "r" or g_.p.size() > 1: var bent := q.wrist(x_); var k_: String = how + " " + x_; worst[k_] = Vector2(absf(bent.x), absf(bent.y)).max(worst.get(k_, Vector2.ZERO))
			var hr: Transform3D = a._sk.global_transform * a._sk.get_bone_global_pose(a._sk.find_bone("hand_r")); var gt: Transform3D = hr * q.gun.transform; var on_gun := gt.affine_inverse() * hr.origin; if was.is_finite() and i > 60: jump = maxf(jump, on_gun.distance_to(was))
			was = on_gun; drift = maxf(drift, absf(q.gun.transform.basis.determinant() - 1))
		var each := (Time.get_ticks_usec() - clock_) / 720.0; t.ok("Wrists stay whole with %s" % ("the bare core" if g_.p.size() == 1 else "no foregrip" if g_ == bare_ else "a finished rifle"), worst.values().all(func(v): return v.x < 75 and v.y < 58) and jump < .02 and drift < .001, "%s, hand slides %.1f mm in a tick at most, %.2f ms each" % [worst.keys().map(func(k_): return "%s %.0f/%.0f" % [k_, worst[k_].x, worst[k_].y]), jump * 1000, each / 1000]); a.free()
func lambda_(v: Vector3) -> String: return "(%.2f %.2f %.2f)" % [-v.x, v.y, v.z] # right, up, forward
func shots(m: String):
	p = world.player; world.hud.pause(false); world.hud.help.visible = false; c = FakeCamp.new(); world.add_child(c); var W: Weapons = world.weapons; var k: Camp = world.camps[1]; var cp := k.global_position
	if m == "fightsparkbag": # the gun screen: the bare core, hovering over a part you could put on, and a finished gun
		world.hud.help.visible = false; RenderingServer.render_loop_enabled = false; get_viewport().disable_3d = true; for g0 in world.grass: g0.visible = false
		var I := world.pack as Inventory; var P := func(a, b_, c_, d_ := ""): return Guns.part(a, "mist_rifle", b_, c_, d_)
		W.current = 1; var full := Guns.rifle(); full.n = "Burning Spark Rifle"; full.p.Chamber = P.call("Chamber", 3, .0, "ember"); full.p.Barrel = P.call("Barrel", 2, .0, "twin")
		W.bag.guns = [Guns.first(), full, Guns.random_gun(W.bag.r)]; W.bag.using = 0; W.bag.parts = [P.call("Barrel", 1, .0, "twin"), P.call("Barrel", 0, .02), P.call("Barrel", 3, .01, "lance"), P.call("Stock", 2, .0, "leech"), P.call("Stock", 0, .0), P.call("Foregrip", 1, .02), P.call("Foregrip", 3, .0)]; W.wear(); await t.sec(.8)
		for z in 5:
			if z == 4: # a real click in the middle of every part
				I._held = Vector2.INF; I._swing = Vector2.ZERO; await t.sec(1.2); var hits := []; var kk := Inventory.BENCH.size.y / I._view.size.y
				for nm_ in I._model.get_children().filter(func(x): return x.visible and not String(x.name).begins_with("Light")).map(func(x): return String(x.name)):
					var i: MeshInstance3D = I._model.get_node(nm_)
					var ab: AABB = i.mesh.get_aabb(); var mid := I._cam.unproject_position(i.global_transform * ab.get_center()) * kk; if i.name == "Chamber": mid = I._cam.unproject_position(i.global_transform * Vector3(0, -.106, .102)) * kk # its handle
					for down in [true, false]: var ev := InputEventMouseButton.new(); ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = down; ev.position = I._root.get_viewport().get_final_transform() * (I._top.global_position + mid); Input.parse_input_event(ev); await t.f(2)
					hits.append([nm_, I.slot]); await t.f(3)
				print("CLICKS ", hits); I.pick("Foregrip")
			if z == 0: I.open()
			if z == 1: I.pick("Barrel"); I.numbers(W.bag.parts[2], true)
			if z == 2: I.use(1); I.pick("Chamber")
			if z == 3: I.pick("Sight"); I._swing = Vector2(.7, -.2); I._held = Vector2.ZERO
			await t.sec(.6); print("SCREEN ", z); get_viewport().disable_3d = false; RenderingServer.render_loop_enabled = true; for y in 2: await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/gunscreen%d.png" % z); RenderingServer.render_loop_enabled = false; get_viewport().disable_3d = true
		get_tree().quit(); return
	if m == "fightfilm": # the hands at work, 24 pictures a second into /tmp/film. In your own eyes, then from in front
		RenderingServer.render_loop_enabled = false; get_viewport().disable_3d = true; for n0 in world.get_children(): if n0 is VisualInstance3D and not n0 is Light3D or n0 in [world.nature, world.town] or n0 is Camp: n0.visible = false
		world.env.volumetric_fog_enabled = false; world.sun.shadow_enabled = false; world.hud.visible = false; DirAccess.make_dir_recursive_absolute("/tmp/film"); var n_ := [0]; var fc := Camera3D.new(); p.add_child(fc); fc.position = Vector3(-.85, 1.62, -1.35); fc.fov = 48; fc.look_at(p.global_position + Vector3(0, 1.32, -.2)); var home_ := p.global_position; var yaw_ := p.rotation.y
		var film := func(s_: float):
			for z in int(s_ * 24):
				await t.f(5); get_viewport().disable_3d = false; RenderingServer.render_loop_enabled = true; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/tmp/film/%04d.png" % n_[0]); n_[0] += 1; RenderingServer.render_loop_enabled = false; get_viewport().disable_3d = true
		for shot_ in [[Guns.rifle(), false], [Guns.first(), false], [Guns.rifle(), true]]:
			W.bag.guns = [shot_[0]]; W.current = 1; W.wear(); W.ammo = W.st.mag; if world.view.on != shot_[1]: world.view.toggle(shot_[1])
			if shot_[1]: fc.make_current()
			await t.at(home_, yaw_); p.head.rotation.x = 0; await t.sec(.8); await film.call(.4)
			if not shot_[1]: t.dn("fwd"); await film.call(1.0); t.up("fwd")
			await t.sprint(); await film.call(1.3); t.clear(); await film.call(.4); W.ammo = 0; W.reload(); await film.call(2.9)
			if not shot_[1]: t.dn("aim"); await film.call(.5); W._fire(); await film.call(.3); W._fire(); await film.call(.4); t.up("aim"); await film.call(.3); W.select(0); await film.call(.5); W.select(1); await film.call(.9)
		get_tree().quit(); return
	if m.begins_with("fightgrip"): # the hands close up: holding, sprinting, loading, for the bare core and a finished gun. Prints how far each wrist is bent
		RenderingServer.render_loop_enabled = false; get_viewport().disable_3d = true; for n0 in world.get_children(): if n0 is VisualInstance3D and not n0 is Light3D or n0 in [world.nature, world.town] or n0 is Camp: n0.visible = false
		world.env.volumetric_fog_enabled = false; world.sun.shadow_enabled = false; world.hud.visible = false; W.current = 1; var pics := []; var q := world.own.puppet as Puppet; var fc := Camera3D.new(); p.add_child(fc); fc.near = .02; var from := p.global_position; var yaw_ := p.rotation.y
		var bare_ := Guns.rifle(); bare_.p.erase("Foregrip")
		for g_ in [bare_] if "nogrip" in m else [Guns.first(), Guns.rifle()]: for out_ in [false, true]:
			W.bag.guns = [g_]; W.wear(); q = world.own.puppet; if world.view.on != out_: world.view.toggle(out_)
			for what in ["hold", "aim", "run", "run2", "away", "draw", "load0.2", "load0.55", "load0.68", "load0.78", "load0.95", "load2.35"] if not "nogrip" in m else ["hold", "aim", "run", "load0.55", "load0.78", "load2.35"]:
				t.clear(); t.up("aim"); W.reload_t = 0; W.ammo = 30; await t.at(from, yaw_); p.head.rotation.x = 0; await t.sec(.7)
				if what == "aim": t.dn("aim"); await t.sec(.6)
				if what.begins_with("run"): await t.sprint(); await t.sec(1.2 if what == "run" else 1.38)
				if what in ["away", "draw"]: W._swap = 1.0 if what == "away" else .5; await t.sec(.15 / 1.0 if what == "away" else .12)
				if what.begins_with("load"): W.ammo = 0; W.reload(); while W.loading() < float(what.substr(4)) and W.reload_t > 0: await t.f()
				print("GRIP %-8s %-7s %-8s right %s left %s" % ["core" if g_.p.size() == 1 else "rifle", "outside" if out_ else "inside", what, q.wrist("r").round(), q.wrist("l").round()], " slid ", (q._slide.r as Vector2).snappedf(.01), (q._slide.l as Vector2).snappedf(.01))
				if "pics" in m:
					if out_: var at_: Vector3 = (world.own._gun.global_transform * Vector3(0, -.05, .05)); var B: Basis = p.global_basis; fc.fov = 40; fc.global_position = at_ + B * Vector3(-.60, .22, -.80); fc.look_at(at_); fc.make_current()
					get_viewport().disable_3d = false; RenderingServer.render_loop_enabled = true; for y in 2: await RenderingServer.frame_post_draw
					var im: Image = get_viewport().get_texture().get_image(); im.resize(640, 360); im.convert(Image.FORMAT_RGB8); pics.append(im); RenderingServer.render_loop_enabled = false; get_viewport().disable_3d = true
		if not pics.is_empty(): var img := Image.create(3840, 360 * (pics.size() / 6), false, Image.FORMAT_RGB8); for z in pics.size(): img.blit_rect(pics[z], Rect2i(0, 0, 640, 360), Vector2i(640 * (z % 6), 360 * (z / 6))); img.save_png("/tmp/grip.png")
		get_tree().quit(); return
	if m.begins_with("fightspark"): # the spark rifle: held, aimed, fired, every moment of loading it, and from outside
		RenderingServer.render_loop_enabled = false; get_viewport().disable_3d = true; for g0 in world.grass: g0.visible = false
		W.bag.guns = [Guns.rifle() if "full" in m else Guns.first()]; W.bag.using = 0; W.current = 1; W.wear(); W.ammo = 30; world.hud.visible = false
		if "bare" in m: for n0 in world.get_children(): if n0 is VisualInstance3D and not n0 is Light3D or n0 in [world.nature, world.town] or n0 is Camp: n0.visible = false
		if "bare" in m: world.env.volumetric_fog_enabled = false; world.sun.shadow_enabled = false
		await t.sec(.9); var shots_ := []; var out_ := m.ends_with("out"); if out_: world.view.toggle(true); await t.sec(.3); var fc := Camera3D.new(); p.add_child(fc); fc.position = Vector3(-1.1, 1.6, -1.5); fc.fov = 50; fc.look_at(p.global_position + Vector3(0, 1.3, 0)); fc.make_current()
		var pic := func(): get_viewport().disable_3d = false; RenderingServer.render_loop_enabled = true; for y in 2: await RenderingServer.frame_post_draw
		for what in ["hold", "run", .07, .16, .66, .74, 1.10, 2.02, 2.25] if "bare" in m else ["hold", "aim", "fire", "run", .16, .66, .74, 1.10, 2.25]:
			if what is String:
				if what == "aim": t.dn("aim"); await t.sec(.6)
				elif what == "fire": t.up("aim"); await t.sec(.6); W._fire(); await get_tree().process_frame
				elif what == "run": await t.sprint(); await t.sec(.7)
			else:
				if shots_.size() == (2 if "bare" in m else 4): t.clear(); await t.sec(.8); W.ammo = 4; W.reload()
				while W.loading() >= 0 and W.loading() < what: await t.f()
			await pic.call(); var im: Image = get_viewport().get_texture().get_image(); im.resize(640, 360); im.convert(Image.FORMAT_RGB8); shots_.append(im); RenderingServer.render_loop_enabled = false; get_viewport().disable_3d = true
		var img := Image.create(1920, 360 * ceili(shots_.size() / 3.0), false, Image.FORMAT_RGB8); for z in shots_.size(): img.blit_rect(shots_[z], Rect2i(0, 0, 640, 360), Vector2i(640 * (z % 3), 360 * (z / 3)))
		img.save_png("/tmp/%s.png" % m); get_tree().quit(); return
	if m.begins_with("fightkind"): # every attack of some kinds, a strip of moments each
		world.hud.visible = false; W.visible = false; p.set_physics_process(false); var base := Vector3(4, 0, 30); base.y = world.hgt(4, 30); p.global_position = base; p.rotation.y = 0; p.head.rotation.x = -.05; p.head.position.y = 1.35; var img: Image = null; var row := 0
		RenderingServer.render_loop_enabled = false; var list := []; for ch in m.trim_prefix("fightkind"): for a in Arsenal.KINDS[int(ch)].attacks.size(): list.append([int(ch), a])
		for e in list:
			var gs := []
			for j in 7:
				var A: Dictionary = Arsenal.KINDS[e[0]].attacks[e[1]]; var x := base.x - 6.6 + j * 2.2; var g := gob(Vector3(x, world.hgt(x, base.z - 6.6), base.z - 6.6), e[0], false, j); g._yaw = PI + .75; g.A = A; g.attack = e[1]; g._foe = p; g._aim = p.global_position + Vector3.UP; g._tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL; gs.append(g)
				var st: Array = [[Skeleton.G.CHASE, .1, 1.0], [Skeleton.G.WINDUP, .45, A.wind], [Skeleton.G.WINDUP, .95, A.wind], [Skeleton.G.STRIKE, .25, A.strike], [Skeleton.G.STRIKE, .6, A.strike], [Skeleton.G.RECOVER, .1, A.rest], [Skeleton.G.RECOVER, .6, A.rest]][j]
				g.state = Skeleton.G.CHASE; for z in 12: g._animate(.03); g._tree.advance(.03)
				g.state = st[0]; g._dur = st[2]
				for z in 14: g._t = st[1] * st[2] - (13 - z) * .012; g._clock += .012; g._animate(.03 if z < 9 else .012); g._tree.advance(.03)
			RenderingServer.render_loop_enabled = true; for z in 3: await RenderingServer.frame_post_draw
			var sh: Image = get_viewport().get_texture().get_image(); RenderingServer.render_loop_enabled = false; if img == null: img = Image.create(1600, 330 * list.size(), false, sh.get_format())
			img.blit_rect(sh, Rect2i(0, 270, 1600, 330), Vector2i(0, 330 * row)); row += 1; for g in gs: g.queue_free()
			c.members = []; await t.f(2)
		img.save_png("/tmp/%s.png" % m); get_tree().quit(); return
	if m.begins_with("fightfp"): # library moves as seen from your own eyes: clip,from,to,gun?;...
		RenderingServer.render_loop_enabled = false; get_viewport().scaling_3d_scale = .4; world.sun.shadow_enabled = false; for g0 in world.grass: g0.visible = false
		world.hud.visible = false; for q in W.get_children(): q.visible = false
		W.set_process(false); W.set_physics_process(false); p.teleport(Vector3(4, world.hgt(4, 30) + .2, 30)); await t.f(20); p.set_physics_process(false); p.head.rotation.x = 0; p.cam.rotation = Vector3.ZERO; var A := Arms.new(); p.cam.add_child(A); A.setup(world, 0); A.tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL; p.cam.fov = 90
		if FileAccess.file_exists("/tmp/fpn.txt"):
			for line in FileAccess.get_file_as_string("/tmp/fpn.txt").strip_edges().split("\n"):
				var c1 := line.split(","); A.place(Vector3.ZERO); A._full = 1; var a0 := float(c1[1]); var b0 := float(c1[2]); var out := c1[0]
				for i in 9:
					for z in 6: A.act(c1[0], lerpf(a0, b0, i / 8.0), 0.001); A.tree.advance(.001)
					A.tree.advance(.0001)
					var ch := A.sk.find_bone("spine_03"); var L := A.sk.get_bone_global_rest(ch) * A.sk.get_bone_global_pose(ch).affine_inverse(); var hr := L * A.sk.get_bone_global_pose(A.sk.find_bone("hand_r")); var hl := (L * A.sk.get_bone_global_pose(A.sk.find_bone("hand_l"))).origin; var d := (hr * A.sword.transform).basis.y.normalized(); var e := A.eye; var sho := lambda_(hr.origin - e)
					out += "\n   %.2f R%s L%s blade%s chestyaw %.0f" % [lerpf(a0, b0, i / 8.0), sho, lambda_(hl - e), lambda_(d), rad_to_deg((A.sk.get_bone_global_pose(ch) * A.sk.get_bone_global_rest(ch).affine_inverse()).basis.get_euler().y)]
				print("BOW " + out)
			get_tree().quit(); return
		var rows := FileAccess.get_file_as_string("/tmp/fp.txt").strip_edges().split("\n"); var img := Image.create(400 * 6, 225 * rows.size(), false, Image.FORMAT_RGB8); var r := 0
		for line in rows:
			var c0 := line.split(","); var off := Vector3(float(c0[4]), float(c0[5]), float(c0[6])); A.gun.visible = c0[3] == "1"; A.sword.visible = c0[3] != "1"; A.reach.use(["sword", "gun", "run"][int(c0[3])], 1.0)
			for i in 6:
				A.place(off, Vector3(float(c0[7]), 0, 0) if c0.size() > 7 else Vector3.ZERO); A._full = 1; for z in 12: A.act(c0[0], lerpf(float(c0[1]), float(c0[2]), i / 5.0), 0.001); A.tree.advance(.001)
				RenderingServer.render_loop_enabled = true; for z in 2: await RenderingServer.frame_post_draw
				var im: Image = get_viewport().get_texture().get_image(); im.resize(400, 225, Image.INTERPOLATE_BILINEAR); im.convert(Image.FORMAT_RGB8); RenderingServer.render_loop_enabled = false; img.blit_rect(im, Rect2i(0, 0, 400, 225), Vector2i(400 * i, 225 * r))
			r += 1
		img.save_png("/tmp/fp.png"); get_tree().quit(); return
	if m == "fightswarm": # how long a camp takes to reach you, many times over
		var all := []
		for go in 40:
			world._make_camps(); await t.f(4); var k9: Camp = world.camps[0]; var c9 := k9.global_position; await t.at(Vector3(c9.x + 14, world.hgt(c9.x + 14, c9.z) + .3, c9.z), deg_to_rad(90)); var row := [99.0, 99.0, 99.0, 99.0]
			for i in 960:
				await t.f(); p.hp = 100; var n9 := k9.members.filter(func(x): return x.global_position.distance_to(p.global_position) < 5).size()
				for q in n9: row[q] = minf(row[q], i / 120.0)
			all.append(row)
		for q in 4: var col := all.map(func(r): return r[q]); col.sort(); print("BOW skeleton %d arrives: usual %.1f s, slowest %.1f s, later than 5 s %d of 40" % [q + 1, col[20], col[39], col.filter(func(v): return v > 5).size()])
		get_tree().quit(); return
	if m == "fightms": # what a camp's worth of skeletons costs to think and move
		p.set_physics_process(false); var o1 := cp + Vector3(9, 0, 9); p.global_position = Vector3(o1.x, world.hgt(o1.x, o1.z), o1.z); var gs := []; for j in 8: var g := gob(p.global_position + Vector3(j - 4, .1, -5), j, false); g._tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL; g.state = Skeleton.G.WINDUP; g._dur = 1.0; gs.append(g)
		var t0 := Time.get_ticks_usec(); for z in 200: for g in gs: g._t = fmod(z * .008, 1.0); g._animate(.008)
		var t1 := Time.get_ticks_usec(); for z in 200: for g in gs: g._tree.advance(.016)
		var t2 := Time.get_ticks_usec(); print("BOW 8 skeletons: %.2f ms a tick in script, %.2f ms a frame in animation" % [(t1 - t0) / 200000.0, (t2 - t1) / 200000.0]); get_tree().quit(); return
	if m == "fightface": # close up
		world.hud.visible = false; W.visible = false; p.set_physics_process(false); var base := Vector3(4, 0, 30); base.y = world.hgt(4, 30); p.global_position = base; p.rotation.y = 0; p.head.rotation.x = 0; p.head.position.y = 1.55
		for j in 5:
			var x := base.x - 1.7 + j * .85; var g := gob(Vector3(x, base.y - .05, base.z - 1.9), [0, 4, 6, 7, 8][j]); g._yaw = PI + [.2, -.5, 1.5, 0, 0][j]; g.state = Skeleton.G.WINDUP if j % 2 or j == 2 else Skeleton.G.CHASE; g.A = g.K.attacks[0]; g._dur = 1.0; g._t = .1 if j == 1 else .8; g._foe = p; g._aim = p.global_position + Vector3(0, 1, 6)
			g._tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL; for z in 20: g._animate(.03); g._tree.advance(.03)
		for z in 4: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/face.png"); get_tree().quit(); return
	if m == "fightdie": # asleep, waking, spotting you, falling apart; and what comes out of the ground
		world.hud.visible = false; W.visible = false; p.set_physics_process(false); var base := Vector3(4, 0, 30); base.y = world.hgt(4, 30); p.global_position = base; p.rotation.y = 0; p.head.rotation.x = -.12; p.head.position.y = 1.5
		for j in 6:
			var x := base.x - 4.2 + j * 1.7; var g := gob(Vector3(x, world.hgt(x, base.z - 6), base.z - 6), [0, 1, 0, 4, 3, 8][j]); g._yaw = PI + .5; g._rig.rotation.y = g._yaw; g.asleep = j < 2; g.state = [Skeleton.G.IDLE, Skeleton.G.NOTICE, Skeleton.G.NOTICE, Skeleton.G.IDLE, Skeleton.G.IDLE, Skeleton.G.STAGGER][j]; g._dur = 1.0; g._t = .55
			g._tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL; for z in 20: g._animate(.03); g._tree.advance(.03)
			if j in [3, 4]: g.die(Vector3(2, 2, -3)); for z in (30 if j == 3 else 200): g._tumble(.01)
		for q in 2:
			if q == 1: wipe(); await t.f(2); for v in [[Zone.WAVE, -4.0, 3.0, 0.0], [Zone.ARROWS, -1.0, 1.7, 9.0], [Zone.SPIKES, 3.0, 1.7, .05]]: Zone.make(world, v[0], base + Vector3(v[1], 0, -8), v[2], v[3], 1.0)
			if q == 1: await t.f(8)
			for z in 4: await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/die%d.png" % q)
		get_tree().quit(); return
	if m == "fightcost": # what a camp costs to draw
		var q0 := cp + Vector3(9, 0, 9); q0.y = world.hgt(q0.x, q0.z) + .2; p.teleport(q0, deg_to_rad(45)); await t.f(6)
		for step in ["everything", "no skeletons", "no camp props", "no shadows", "no grass"]:
			if step == "no skeletons": for q in world.camps: for x in q.members: x.visible = false
			if step == "no camp props": for q in world.camps: q.visible = false
			if step == "no shadows": world.sun.shadow_enabled = false
			if step == "no grass": for g in world.grass: g.visible = false
			for z in 3: await RenderingServer.frame_post_draw
			print("COST %-16s %5d k tris  %4d draws" % [step, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		get_tree().quit(); return
	if m == "fightcamp": # the camp itself, by day and by night
		W.visible = false; for i in 2:
			world.set_time([0, 2][i]); var q1 := cp + Vector3(5.5, 0, 8); q1.y = world.hgt(q1.x, q1.z) + .2; p.teleport(q1, deg_to_rad(38)); p.head.rotation.x = -.12; for x in k.members: x._go(Skeleton.G.IDLE); x.set_physics_process(false)
			await t.f(8); for z in 3: await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/home/claude/k%d.png" % i)
		get_tree().quit(); return
	if m == "fightgun": # firing, reloading, sprinting, dying
		for i in 4:
			var q2 := cp + Vector3(9, 0, 9); q2.y = world.hgt(q2.x, q2.z) + .2; p.teleport(q2, deg_to_rad(45)); for x in k.members: x._go(Skeleton.G.IDLE); x.set_physics_process(false)
			W.current = 0 if i == 2 else 1; W._swap = 0; p.head.rotation.x = -.10; await t.f(4); p.set_physics_process(false); W.set_physics_process(false)
			if i == 1: W.reload_t = .75
			if i == 2: p.sprinting = true; p.velocity = Vector3(-6, 0, -6); W._shot_t = -1
			if i == 3: p.hp = 0; p.dead = true
			await t.f(40 if i > 1 else 8)
			if i == 0: W._fire(); await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/home/claude/g%d.png" % i); p.set_physics_process(true); W.set_physics_process(true); p.dead = false; W.reload_t = 0
		get_tree().quit(); return
	if m.begins_with("fightme"): await me(m.trim_prefix("fightme")); return
	if m == "fightwood": # hitting a tree
		var tb: StaticBody3D = null; for x0 in world.find_children("*", "StaticBody3D", true, false): if x0.get_meta("made_of", "") == "wood" and x0.get_parent() == world and x0.position.distance_to(Vector3(0, 0, 40)) < 60: tb = x0; break
		var tp := tb.global_position + Vector3(0, 0, 2.3); tp.y = world.hgt(tp.x, tp.z) + .2; p.teleport(tp, 0); W.current = 0; await t.f(10); p.set_physics_process(false); W.set_physics_process(false); p.head.rotation.x = -.05
		W._begin("light_r"); W._st = .30; W._tl = .30; W._strike(); W._stop = 0; await t.f(9); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/home/claude/tree.png"); get_tree().quit(); return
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
		for j in 3: var g := gob(p.global_position + Basis(Vector3.UP, p.rotation.y) * Vector3([-1.1, .15, 1.5][j], 0, [-3.4, -2.6, -4.2][j]), [0, 2, 6][j]); g.global_position.y = world.hgt(g.global_position.x, g.global_position.z); g._yaw = p.rotation.y + PI + [.3, -.1, -.4][j]; g._rig.rotation.y = g._yaw; gs.append(g)
		if i in [0, 3]: gs[1].state = Skeleton.G.WINDUP; gs[1]._dur = .5; gs[1]._t = .45; gs[0]._walk = 1.2; gs[0].velocity = Vector3(5, 0, 0); gs[0].hurt_at = 0; gs[0].hp = 40
		for g in gs: for z in 30: g._animate(.03)
		p.head.rotation.x = -.10; W.set_physics_process(false)
		if i == 2: W._begin("light_r"); W._st = .262
		if i == 4: W._begin("light_r"); W._st = .19; W._wait = true; W._hold = .5
		if i == 5: W._begin("heavy"); W._st = .12; gs[1]._flash = 1; for g in gs: g._animate(.01)
		W.aim = 1.0 if i == 3 else 0.0
		p.set_physics_process(false); await t.f(14); for z in 3: await RenderingServer.frame_post_draw
		if i == 5: world.fx.chips(gs[1].centre(), Vector3.UP, world.mats.skeleton, 14, 5); world.hud.mark(true); await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/home/claude/f%d.png" % i); wipe(); c.members = []; p.set_physics_process(true)
	get_tree().quit()

var _img: Image
var _n := 0
func snap(): # one small picture in the sheet; 3D is off in between, so this needs --fixed-fps
	get_viewport().disable_3d = false; RenderingServer.render_loop_enabled = true
	for z in 2: await RenderingServer.frame_post_draw
	var im: Image = get_viewport().get_texture().get_image(); im.save_png("/tmp/snap%02d.png" % _n); im.resize(533, 300, Image.INTERPOLATE_BILINEAR); im.convert(Image.FORMAT_RGB8); _img.blit_rect(im, Rect2i(0, 0, 533, 300), Vector2i(533 * (_n % 4), 300 * (_n / 4))); _n += 1; RenderingServer.render_loop_enabled = false; get_viewport().disable_3d = true
func me(only := ""): # you, doing everything, through the real game code
	RenderingServer.render_loop_enabled = false; get_viewport().disable_3d = true; get_viewport().scaling_3d_scale = .5; for g0 in world.grass: g0.visible = false
	world.sun.shadow_enabled = false; world.hud.visible = false; _img = Image.create(533 * 4, 300 * 9, false, Image.FORMAT_RGB8); var W: Weapons = world.weapons; var F := Vector3(4, world.hgt(4, 30) + .2, 30)
	W.current = 0; await t.at(F); await t.sec(.6)
	if only in ["", "1"]:
		await snap(); for k in ["light_r", "light_l", "sprint", "heavy"]:
			W._begin(k); for x in {"light_r": [.23, .26, .32], "light_l": [.20, .23], "sprint": [.16], "heavy": [.14]}[k]:
				while not W._swing.is_empty() and W._st < x: await get_tree().process_frame
				await snap()
			W._swing = {}; await t.sec(.05)
	if only in ["", "2"]:
		world.hud.visible = true; W.current = 1; W.ammo = 20; await t.sec(.8); await snap(); W._fire(); await t.f(4); await snap(); await t.f(10); await snap(); t.dn("attack"); await t.sec(.7); await snap(); t.up("attack"); await t.sec(.5)
		t.dn("aim"); await t.sec(.6); await snap(); W._fire(); await t.f(4); await snap(); t.up("aim"); await t.sec(.5); await t.sprint(); await t.sec(.5); await snap(); t.dn("attack"); await t.f(10); await snap(); await t.f(10); await snap(); t.up("attack"); t.clear(); await t.sec(.7)
		p.head.rotation.x = -1.2; await t.sec(.3); await snap(); t.dn("fwd"); await t.sec(.5); await snap(); t.clear(); p.head.rotation.x = 0; await t.sec(.4); await t.sprint(); await t.sec(.3); t.dn("crouch"); await t.sec(.3); await snap(); p.head.rotation.x = -.7; await t.f(4); await snap(); t.clear(); p.head.rotation.x = 0; await t.sec(.6)
		await t.tap("swap"); await t.f(8); await snap(); await t.f(10); await snap(); await t.sec(.5); await snap(); p.head.rotation.x = -1.2; await t.sec(.3); await snap(); p.head.rotation.x = 0; await t.tap("swap"); await t.sec(.6)
		W.ammo = 0; W.reload(); var all_: float = W.reload_t; for x in [.12, .40, .56]:
			while W.reload_t > 0 and 1 - W.reload_t / all_ < x: await get_tree().process_frame
			await snap()
	_img.save_png("/tmp/me%s.png" % only); get_tree().quit()
