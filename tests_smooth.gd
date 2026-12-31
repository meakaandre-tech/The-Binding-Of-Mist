extends Node
## Dev only: plays a routine through the real game and looks for pops - places where something suddenly moves differently from the frame before.
## Run: godot --fixed-fps 60 --path . -- testsmooth     (needs a window, because arms aren't animated without one)
var t
var world
var p: Player
var now := ""
var rows := []
var bodies := []
var on := false
func _process(_dt): if on: _sample()
func _sample():
	var W: Weapons = world.weapons; var A := W.arms; var inv := p.cam.global_transform.affine_inverse(); var d := {}
	var gun: Node3D = A.gun if W.shown == 1 else A.sword; var G := inv * gun.global_transform; d["held"] = G.origin; d["held turn"] = G.basis.orthonormalized() * Vector3(0, 0, -.4)
	for h in ["hand_l", "hand_r"]: d["my " + h] = inv * (_at[h].global_transform.origin as Vector3)
	d["camera"] = p.global_transform.affine_inverse() * p.cam.global_position; var b := world.own as Avatar; var bi := Transform3D(Basis(Vector3.UP, p.rotation.y), p.global_position).affine_inverse()
	for k in _own: d["body " + k] = bi * (_own[k].global_transform.origin as Vector3)
	var br := W.barrel(); var q: Vector3 = br[0] + br[1] * (W._far); d["_cross"] = (p.cam.unproject_position(q) - get_viewport().get_visible_rect().size * .5) if W.shown == 1 and not p.cam.is_position_behind(q) else Vector2.ZERO; d["_eye"] = p.cam.global_position.distance_to(_own.Head.global_transform * (_eye as Vector3)); d["_l"] = now; d["_s"] = "%s %s st %d sp %.1f fl %s ey %.2f" % [b._mix, b._arm, p.state, p.hspeed(), p.is_on_floor(), p._eye]; d["_shown"] = W.shown; rows.append(d)
var _at := {}
var _own := {}
var _eye := Vector3.ZERO
func run():
	p = world.player; var W: Weapons = world.weapons; world.hud.pause(false); get_viewport().disable_3d = true; RenderingServer.render_loop_enabled = false; for g in world.grass: g.visible = false
	for c in world.camps: c.queue_free()
	world.camps = []; await t.at(Vector3(-14, world.hgt(-14, 40) + .3, 36), 0); await t.sec(1)
	for h in ["hand_l", "hand_r"]: var b := BoneAttachment3D.new(); b.bone_name = h; W.arms.sk.add_child(b); _at[h] = b
	for h in ["Head", "hand_l", "foot_l", "foot_r", "spine_03"]: var b := BoneAttachment3D.new(); b.bone_name = h; world.own._sk.add_child(b); _own[h] = b
	var sk: Skeleton3D = world.own._sk; var hr := sk.get_bone_global_rest(sk.find_bone("Head")); _eye = hr.affine_inverse() * (hr.origin + Vector3(0, .09, .09)); await t.sec(.3); process_priority = 1000; on = true
	var step := func(n: String, s: float): now = n; await t.sec(s)
	W.current = 1; W.ammo = 20; await t.sec(.6); await step.call("gun idle", 1.0)
	t.dn("attack"); await t.f(3); t.up("attack"); await step.call("first shot", .7); t.dn("attack"); await step.call("burst", .8); t.up("attack"); await step.call("after burst", .8)
	t.dn("aim"); await step.call("aim in", .4); t.dn("attack"); await step.call("aimed burst", .5); t.up("attack"); t.up("aim"); await step.call("aim out", .5)
	t.dn("fwd"); await step.call("walk", .8); t.up("fwd"); await step.call("stop", .4); await t.sprint(); await step.call("sprint", .9); t.dn("attack"); await step.call("sprint to shoot", .4); t.up("attack"); await step.call("back to sprint", .9); t.dn("crouch"); await step.call("slide", .6); t.up("crouch"); await step.call("out of slide", .5); t.clear(); await step.call("stop 2", .5)
	await t.tap("reload"); await step.call("reload", 1.8); await t.tap("reload"); W.ammo = 5; await t.tap("reload"); await step.call("reload cut short", .5); await t.tap("swap"); await step.call("swap to sword", .7)
	await t.tap("attack"); await step.call("swing", .25); await t.tap("attack"); await step.call("swing 2", .9); t.dn("attack"); await step.call("heavy hold", .8); t.up("attack"); await step.call("heavy", 1.0); await t.tap("swap"); await step.call("swap to gun", .7)
	await t.tap("jump"); await step.call("jump", .3); await t.tap("jump"); await step.call("double jump", 1.2); await t.tap("dash"); await step.call("dash", .5); t.dn("crouch"); await step.call("crouch", .5); t.up("crouch"); await step.call("stand up", .6)
	for i in 6: t.dn("fwd"); await step.call("tapping forward", .10); t.up("fwd"); await step.call("tapping forward", .08)
	await step.call("end", .4); on = false; report(); get_tree().quit()
func report():
	var worst := {}; var tops := []; var at_ := {}
	for i in range(3, rows.size()):
		for k in rows[i]:
			if (k as String).begins_with("_") : continue
			var a: Vector3 = rows[i][k]; var b: Vector3 = rows[i - 1][k]; var c: Vector3 = rows[i - 2][k]; var j := (a - b * 2 + c).length() * 100; var key: String = "%-18s %s" % [k, rows[i]._l]; if j > worst.get(key, 0.0) and not (rows[i]._shown != rows[i - 2]._shown and (k as String)[0] in ["h", "m"]): worst[key] = j; at_[key] = i
	for k in worst: tops.append([worst[k], k])
	tops.sort_custom(func(x, y): return x[0] > y[0]); for q in tops.slice(0, 26): print("POP %5.1f cm  %s   frame %d" % [q[0], q[1], at_[q[1]]])
	for q in tops.filter(func(x): return (x[1] as String).begins_with("camera") or "out of slide" in x[1] or "sprint to shoot" in x[1]).slice(0, 5).map(func(x): return x[1]):
		if at_.has(q): for i in range(maxi(1, at_[q] - 4), mini(rows.size(), at_[q] + 4)): print("SEE ", q.substr(0, 28), " ", i, " ", ((rows[i][q.substr(0, 18).strip_edges()] as Vector3) * 100).round(), " ", rows[i]._s)
	var cr := {}; var ey := {}
	for r in rows: cr[r._l] = maxf(cr.get(r._l, 0.0), (r._cross as Vector2).length()); ey[r._l] = roundf(maxf(ey.get(r._l, 0.0), r._eye * 100))
	print("BARREL furthest from the crosshair, pixels: ", cr); print("EYE furthest the camera gets from the face, cm: ", ey)
	var sum := {}; for q in tops: var w: String = (q[1] as String).substr(0, 18).strip_edges(); sum[w] = maxf(sum.get(w, 0), q[0])
	print("WORST ", sum)
