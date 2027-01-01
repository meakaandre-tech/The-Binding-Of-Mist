class_name Bullet extends Node3D
## A real round. It leaves the tip of the barrel, goes where the barrel was pointing, drops a little on the way and hits what it runs into.
const SPEED := 160.0
const FALL := 6.0
var world
var vel := Vector3.ZERO
var mine := true                # only your own rounds do damage here. Everyone else's are shown, and the server hears about hits from them
var to := Vector3.INF           # where someone else's round ended
var fx := {}                    # what the gun it came from can do, see FX in guns.gd
var boost := 1.0                # extra damage this round carries
var hue := ""                   # its colour: spark is the blue-green of lightning
var _through := []              # who it has already gone through
var _bounced := 0
var _since := 0.0               # how far since the last bounce
var _gone := 0.0
var dmg := Weapons.SHOT
var far := Weapons.RANGE
var _m: MeshInstance3D
static func fire(w, from: Vector3, dir: Vector3, hue_ := "") -> Bullet: var b := Bullet.new(); b.world = w; b.hue = hue_; b.vel = dir * SPEED; w.add_child(b); b.global_position = from; return b
static func show_from(w, from: Vector3, end: Vector3, hue_ := ""): var b := fire(w, from, (end - from).normalized(), hue_); b.far = Guns.MOST_RANGE; b.mine = false; b.to = end
func _ready():
	add_to_group("bullet"); if DisplayServer.get_name() == "headless": return
	_m = MeshInstance3D.new(); _m.mesh = world.shared("round", func(): return Kit.cyl(.016, 1.0, .005, 6)); _m.material_override = world.fx.hot if hue == "" else world.fx.hue(hue); for k in fx: if Guns.FX[k].s == "Chamber": _m.material_override = world.fx.hue(k)
	_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _m.visible = false; add_child(_m)
## What a straight line from a to b meets first: {at, enemy, head, wall}, or nothing.
static func meets(w, a: Vector3, b: Vector3, skip := []) -> Dictionary:
	var d := b - a; var L := d.length(); if L < .0001: return {}
	var f := d / L; var h: Dictionary = w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)); var best := {}; if not h.is_empty(): L = a.distance_to(h.position); best = {"at": h.position, "wall": h}
	for g in w.get_tree().get_nodes_in_group("enemy"):
		if g.dead or g in skip or (g.global_position - a).cross(f).length() > 2.5: continue
		for part in g.zones():
			var c: Vector3 = part[0] - a; var t := c.dot(f); var off := (c - f * t).length_squared(); var r: float = part[1]; if off > r * r: continue
			t -= sqrt(r * r - off); if t < L and t > -r: L = maxf(t, 0); best = {"at": a + f * L, "enemy": g, "head": part[2]}
	return best
func _physics_process(dt):
	var a := global_position; var b: Vector3 = a + vel * dt; vel.y -= FALL * dt if mine else 0.0; var L := a.distance_to(b); var end := false
	if mine:
		var h := meets(world, a - vel.normalized() * (.35 if _gone == 0 else 0.0), b, _through)
		if not h.is_empty():
			end = true; b = h.at; var f := vel.normalized()
			if h.has("enemy"):
				var d: float = dmg * boost * (Weapons.HEAD * (1 + fx.get("dead", 0.0)) if h.head else 1.0) * (1 + (fx.get("first", 0.0) if h.enemy.hp >= h.enemy.hp_max - .5 else 0.0))
				world.weapons.land(h.enemy, d, f * 4 + Vector3.UP, b, fx); world.fx.chips(b, -f, world.mats.bone, 5, 4); world.hud.mark(h.head)
				if _through.size() < fx.get("lance", 0): _through.append(h.enemy); end = false; b += f * .05
			else:
				world.impact(h.wall, 3, 3.0)
				if _bounced < fx.get("bounce", 0): # on to whoever is in sight, or just off the wall
					_bounced += 1; end = false; _through.clear(); b += h.wall.normal * .06; vel = vel.bounce(h.wall.normal); var near := 14.0
					for g in world.get_tree().get_nodes_in_group("enemy"):
						var c: Vector3 = g.centre() - b; if not g.dead and c.length() < near and c.dot(h.wall.normal) > 0 and meets(world, b, g.centre()).get("enemy") == g: near = c.length(); vel = c.normalized() * SPEED
					_since = -b.distance_to(a)
	elif a.distance_to(to) <= L: end = true; b = to
	_gone += L; _since += L; global_position = b
	if _m: # a short glowing streak, never longer than the way it has come
		var s := clampf(_since, 0, 3.2); _m.visible = true; var x := Kit.X(Vector3.ZERO, vel); _m.global_transform = Transform3D(x.basis.scaled_local(Vector3(1, maxf(s, .01), 1)), b - vel.normalized() * s * .5)
	if not end and _gone < far: return
	set_physics_process(false)
	if _m: get_tree().create_timer(.03).timeout.connect(queue_free) # the streak stays for a blink where it hit
	else: queue_free()
