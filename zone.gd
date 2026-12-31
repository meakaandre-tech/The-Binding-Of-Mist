class_name Zone extends Node3D
## Attacks that come from the ground: a shockwave to jump over, falling arrows and bone spikes to step out of.
enum { WAVE, ARROWS, SPIKES }
var world
var what := 0
var r := 2.0
var wait := 1.0
var dmg := 14.0
var _t := 0.0
var _done := false
var _ring: MeshInstance3D
var _disc: MeshInstance3D
var _things: Array = []
static func make(w, k: int, at: Vector3, radius: float, delay: float, hurts: float) -> Zone:
	var z := Zone.new(); z.world = w; z.what = k; z.r = radius; z.wait = delay; z.dmg = hurts; w.add_child(z); z.global_position = at; return z
func _ready():
	add_to_group("zone"); if DisplayServer.get_name() == "headless": return
	_ring = _part(Kit.lathe([[1.0, -.4], [1.0, 1.1]], 48), "zone"); if what != WAVE: _disc = _part(Kit.lathe([[.0, .38], [1.0, .38]], 32), "zone_fill")
	if what == WAVE: world.fx.ring(global_position, 16); world.sfx.at("boom", global_position, 1.0)
func _part(m: Mesh, mat: String) -> MeshInstance3D: var i := MeshInstance3D.new(); i.mesh = m; i.material_override = world.mats[mat]; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(i); i.scale = Vector3(.01, 1, .01); return i
func _physics_process(dt):
	_t += dt; var p = world.player; var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length(); var up: float = p.global_position.y - global_position.y
	if what == WAVE:
		var front := r * clampf(_t / .42, 0, 1)
		if _ring: _ring.scale = Vector3(maxf(front, .01), 1.0, maxf(front, .01)); _ring.transparency = clampf(_t / .42, 0, 1) * .7
		if not _done and not p.dead and _t < .46 and d < front + .3 and d > front - 1.1 and up < .50 and up > -1.2: _done = true; p.hurt(dmg, global_position, 1.8)
		if _t > .5: queue_free()
		return
	if _ring:
		var u := clampf(_t / wait, 0, 1); var s := r * (1 - pow(1 - minf(1, _t * 5), 3)); _ring.scale = Vector3(s, 1, s); _disc.scale = Vector3(maxf(.01, s * u), 1, maxf(.01, s * u)); if _t > wait: _ring.visible = false; _disc.visible = false
		if what == ARROWS and _things.is_empty() and _t > wait - .30: # falling
			for i in 9: var a := randf() * TAU; var q := r * sqrt(randf()) * .95; var m := MeshInstance3D.new(); m.mesh = Arsenal.mesh("Broadhead_Arrow"); m.material_override = world.mats.weapon; add_child(m); m.basis = Kit.X(Vector3.ZERO, Vector3(randfn(0, .12), -1, randfn(0, .12))).basis; m.position = Vector3(cos(a) * q, 0, sin(a) * q); m.set_meta("y", world.hgt(global_position.x + m.position.x, global_position.z + m.position.z) - global_position.y + .30 if absf(world.hgt(global_position.x, global_position.z) - global_position.y) < 1 else .3); m.set_meta("d", randf() * .10); _things.append(m)
		for m in _things: if what == ARROWS: m.position.y = m.get_meta("y") + maxf(0, wait + m.get_meta("d") - _t) * 46
	if _t >= wait and not _done:
		_done = true; world.sfx.at("thock" if what == ARROWS else "boom", global_position, .9, 1.0 if what == ARROWS else 1.3)
		if not p.dead and d < r + .1 and up < 1.6 and up > -1.5: p.hurt(dmg, global_position, 1.0)
		if what == SPIKES and _ring:
			world.fx.puff(global_position, 6, 1.0, 3.0); for i in 9: var a := TAU * i / 8 + randf() * .4; var q := r * (.62 if i < 8 else 0.0) * randf_range(.7, 1.2); var m := MeshInstance3D.new(); m.mesh = world.shared("spike", func(): return Kit.lathe([[.13, -.4], [.10, .35], [.055, .95], [0, 1.35]], 6)); m.material_override = world.mats.bone_dark; add_child(m); m.position = Vector3(cos(a) * q, 0, sin(a) * q); m.basis = Basis(Vector3(sin(a), 0, -cos(a)), -.35 if i < 8 else 0.0); m.scale = Vector3.ONE * randf_range(.8, 1.25); _things.append(m)
	if what == SPIKES: for m in _things: m.position.y = lerpf(-1.4, 0, 1 - pow(1 - clampf((_t - wait) * 9, 0, 1), 3)) - maxf(0, _t - wait - .7) * 3
	if _t > wait + (1.6 if what == ARROWS else 1.2): queue_free()
