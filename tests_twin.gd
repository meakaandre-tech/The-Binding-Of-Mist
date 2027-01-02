extends Node
## Dev only: do other players look on your screen the way they look on their own? You stand next to a second player who only gets
## what the network would send about you, and both bodies are compared through aiming, turning, shooting, and loading one cell.
## Run: godot --fixed-fps 60 --windowed --resolution 1280x720 --path . -- testtwin out=/some/folder     (needs a window)
## Both guns, unless you add "core" or "rifle". Pictures: you on the right, the other one on the left, a tenth of a second later.
var t
var world
var out := "/tmp/twin"
var p: Player
var W: Weapons
var a: Avatar
var ticks := 0
var log_ := []                  # the last moments of your own body, to compare with what the other one does a little later
var worst := {}
var phase := ""
var _ammo := 0
var _loading := false
var _cam: Camera3D
const APART := Vector3(1.5, 0, 0)
const LATE := 6                 # frames, the same as Net.BEHIND
class Steady extends Net.Clock: # goes with the frames, however slowly they are drawn
	var now_ := 0.0
	func heard(_t: float): pass
	func there() -> float: return now_

func run():
	var args := OS.get_cmdline_user_args(); var bad := 0
	for x in args: if x.begins_with("out="): out = x.substr(4)
	DirAccess.make_dir_recursive_absolute(out); p = world.player; W = world.weapons; world.hud.visible = false; for c in world.camps: c.queue_free()
	world.camps = []; var o := Vector3(0, 300.05, 30); var b := BoxShape3D.new(); b.size = Vector3(60, 1, 60); world.body(b, Transform3D(Basis(), Vector3(0, 299.5, 30)))
	var wall := BoxShape3D.new(); wall.size = Vector3(40, 10, 1); world.body(wall, Transform3D(Basis(), Vector3(0, 303, 18))) # something to look at
	_cam = Camera3D.new(); add_child(_cam); _cam.fov = 40
	for full in [false, true]:
		if "core" in args and full or "rifle" in args and not full: continue
		worst = {}; log_ = []; t.wear(full, false); world.view.toggle(true); await t.at(o); W.reload_t = 0; W.ammo = W.st.mag; _ammo = W.ammo
		a = Avatar.new(); a.id = 2; a.title = ""; a.gear = Guns.look(W.bag.gun()); a.world = world; world.add_child(a); a.clock = Steady.new(); var who := "rifle" if full else "core"
		_cam.global_position = o + APART / 2 + Vector3(-2.2, 1.5, -2.6); _cam.look_at(o + APART / 2 + Vector3(0, 1.25, -.2)); _cam.make_current()
		await go("ready", 1.0); await shoot(who, "ready")
		t.dn("aim"); await go("aim", .8); await shoot(who, "aiming")
		for i in 24: p.rotation.y += .05 * (1 if i < 12 else -1); await frame("turning while aiming")
		t.up("aim"); await go("lowering it", .6)
		for i in 24: p.rotation.y += .07 * (1 if i < 12 else -1); await frame("turning")
		await go("turning", .5); t.dn("attack"); await go("shooting", .04); t.up("attack"); await go("shooting", .6)
		W.ammo = (W.st.cells - 1) * W.st.shots; _ammo = W.ammo; W.reload(); var n: int = W.load_n; await go("loading one cell", Guns.CELL_START + .3); await shoot(who, "loading one cell")
		while W.reload_t > 0: await frame("loading one cell")
		await go("after loading", .4); print("\n== %s, %d cell to load. The furthest apart they get" % [who, n])
		for k in worst:
			var w: Dictionary = worst[k]; print("%-22s gun %5.1f cm  turned %5.1f deg  aim %.2f  loading %.2f s  cells to fill %d  cells left %d  weight %.2f  looks %.1f m" % [k, w.place * 100, rad_to_deg(w.turn), w.aim, w.load_t, w.load_n, w.full, w.heavy, w.far])
			if w.aim > .2 or w.load_t > .1 or w.load_n > 0 or w.heavy > .05 or w.place > .12: bad += 1; print("FAIL  ", k)
		a.queue_free(); await t.f(4)
	print("PASS  Others look the same as on their own screen" if bad == 0 else "FAIL  %d" % bad); get_tree().quit(bad)
func go(what: String, s: float): for i in int(s * 60): await frame(what)
func frame(what: String):
	await get_tree().process_frame; ticks += 1; var q: Puppet = world.own.puppet; var P: Puppet = a.puppet; var now_ := ticks / 60.0; (a.clock as Steady).now_ = now_
	if ticks % 2 == 0: # thirty times a second, as it would come in
		var e := Net.unpack(world.net._pack_me()); e[0] = now_; e[1] += APART; a.track.add(e)
	if W.ammo < _ammo: a.act(Net.SHOT, p.global_position + Vector3(0, 1, -10))
	_ammo = W.ammo; var l := W.reload_t > 0
	if l and not _loading and a.has_method("loads"): a.loads(W.load_from, W.load_n)
	_loading = l
	log_.append(state(q, world.own.global_position)); if log_.size() > LATE + 4: log_.pop_front()
	if log_.size() < LATE + 4 or ticks < 40: return
	var s := state(P, a.global_position); var w: Dictionary = worst.get_or_add(what, {"place": 0.0, "turn": 0.0, "aim": 0.0, "load_t": 0.0, "load_n": 0, "full": 0, "heavy": 0.0, "far": 0.0}); var best := {}
	for was in log_: # a few frames early or late doesn't count
		var d := {"place": s.at.origin.distance_to(was.at.origin), "turn": (s.at.basis.inverse() * was.at.basis).get_rotation_quaternion().get_angle(), "aim": absf(s.aim - was.aim), "load_t": absf(s.load_t - was.load_t), "load_n": absi(s.load_n - was.load_n) if s.load_t >= 0 and was.load_t >= 0 else 0, "full": absi(ceili(s.full) - ceili(was.full)), "heavy": absf(s.heavy - was.heavy), "far": absf(s.far - was.far)}
		for k in d: best[k] = minf(best.get(k, INF), d[k])
	for k in best: w[k] = maxf(w[k], best[k])
func state(q: Puppet, from: Vector3) -> Dictionary: var g := q.gun_place().orthonormalized(); g.origin -= from; return {"at": g, "aim": q.aim, "load_t": q.load_t, "load_n": q.load_n, "full": q.full, "heavy": q.heavy, "far": q.far}
func shoot(who: String, what: String):
	RenderingServer.render_loop_enabled = true; get_viewport().disable_3d = false; _cam.make_current()
	for i in 3: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [out, who, what.replace(" ", "-")], .92); RenderingServer.render_loop_enabled = false; get_viewport().disable_3d = true
