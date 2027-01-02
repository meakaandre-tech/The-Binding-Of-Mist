class_name Net extends Node
## Playing online. One game is the server and runs the enemies; everyone moves their own character.
## Start one with Host in the menu, or without a window: binding-of-mist --headless -- server

const VERSION := 9              # goes up whenever old and new games can't play together
const PORT := 24500
const MAX := 16
const SEND := 4                 # physics ticks between player updates: 30 a second
const SNAP := 6                 # and between enemy updates: 20 a second
const BEHIND := .10             # others are shown this far in the past, so movement stays smooth
const MOST_HIT := 900.0          # the hardest single hit anyone can claim
const MOST_RATE := 2200.0       # and the most damage a second
const BACK := 90.0              # a cleared camp comes back after this long

enum { OFF, SERVER, CLIENT }
enum { SHOT, SWING, HURT }

static var note := ""           # shown after going back to your own world
static var _used_args := false

var world
var mode := OFF
var alone := false              # a server without a player of its own
var me := "Player"
var avatars := {}               # id: Avatar, everyone but you
var ping := 0.0
var back := BACK
var _tick := 0
var _tracks := {}               # enemy id: Track
var _clock := Clock.new()
var _claim := {}                # id: damage each player may still claim
var _shots := {}
var _shot_n := 0
var _camp_t := {}
var _greeted := {}
var _fake := [0.0, 0.0, 0.0]    # for testing: delay, jitter, loss

## Works out how another computer's clock lines up with this one. Leans towards the quickest packets.
class Clock:
	var off := 0.0; var set_ := false
	func heard(t: float):
		var d := t - Net.now()
		if not set_ or absf(d - off) > 1.5: off = d; set_ = true
		else: off = lerpf(off, d, .15 if d > off else .01)
	func there() -> float: return Net.now() + off

## The last few updates about one thing, and where it was at any moment between them.
class Track:
	var q: Array = []           # [time, position, velocity, yaw, pitch, rest]
	func add(e: Array):
		if not q.is_empty() and e[0] <= q[-1][0]: return
		if not q.is_empty() and e[1].distance_to(q[-1][1]) > 9.0: q.clear() # moved in one go, don't slide there
		q.append(e); if q.size() > 24: q.pop_front()
	func at(t: float) -> Array:
		if q.is_empty(): return []
		while q.size() > 2 and q[1][0] <= t: q.pop_front()
		var a: Array = q[0]; if t <= a[0]: return a
		if q.size() == 1 or t >= q[-1][0]: var z: Array = q[-1].duplicate(); z[1] += z[2] * clampf(t - z[0], 0, .15); return z
		var b: Array = q[1]; var u: float = (t - a[0]) / (b[0] - a[0]); return [t, a[1].lerp(b[1], u), a[2].lerp(b[2], u), lerp_angle(a[3], b[3], u), lerpf(a[4], b[4], u), b[5] if u > .5 else a[5]]

static func now() -> float: return Time.get_ticks_usec() * .000001

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(func(_id): pass); multiplayer.peer_disconnected.connect(_gone)
	multiplayer.connected_to_server.connect(func(): _hello.rpc_id(1, VERSION, me, Guns.look(world.weapons.bag.gun()))); multiplayer.connection_failed.connect(func(): leave("Couldn't reach that game")); multiplayer.server_disconnected.connect(func(): leave("Lost the connection"))

func start_from_args():
	if note != "": world.hud.toast(note); note = ""
	if _used_args: return
	_used_args = true; var port := PORT; var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("port="): port = int(a.substr(5))
		if a.begins_with("name="): me = clean(a.substr(5))
		if a.begins_with("back="): back = float(a.substr(5))
		if a.begins_with("lag="): var v := a.substr(4).split_floats(","); for i in mini(3, v.size()): _fake[i] = v[i]
	for a in args:
		if a == "server": alone = true; host(port)
		elif a == "host": host(port)
		elif a.begins_with("join="): join(a.substr(5))

static func clean(s: String) -> String:
	var o := ""; for c in s.strip_edges(): if c.unicode_at(0) >= 32 and c not in "[]<>": o += c
	return o.left(16) if o != "" else "Player"

# ---- starting and stopping
func host(port := PORT) -> bool:
	var e := ENetMultiplayerPeer.new(); var err := e.create_server(port, MAX)
	if err != OK: world.hud.toast("Couldn't host. Is another game already hosting?"); printerr("Could not listen on port %d" % port); if alone: get_tree().quit(1); return false
	multiplayer.multiplayer_peer = e; mode = SERVER; _enter()
	if alone: # nobody plays on this one, so its own player stays out of the way
		world.player.dead = true; world.player.set_physics_process(false); world.player.global_position = Vector3(0, 400, 0); world.weapons.process_mode = Node.PROCESS_MODE_DISABLED; world.hud.process_mode = Node.PROCESS_MODE_DISABLED; Engine.max_fps = 60; AudioServer.set_bus_mute(0, true)
	print("Hosting on port %d" % port); world.hud.toast("Hosting. Friends can join you now."); return true

func join(where: String) -> bool:
	where = where.strip_edges(); if where == "": where = "127.0.0.1"
	var port := PORT; if where.count(":") == 1: port = int(where.get_slice(":", 1)); where = where.get_slice(":", 0)
	var e := ENetMultiplayerPeer.new(); if e.create_client(where, port) != OK: world.hud.toast("That address doesn't look right"); return false
	multiplayer.multiplayer_peer = e; mode = CLIENT; world.hud.toast("Joining..."); return true

func _enter(): # your own world is put away, and everyone starts from the same one
	world._make_camps(); world.respawn(); if not alone: world.weapons.dress()

func leave(why := ""):
	if mode == OFF: return
	note = why; mode = OFF; multiplayer.multiplayer_peer.close(); multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new(); Inp.on = true; get_tree().paused = false
	print("Left: " + why); get_tree().reload_current_scene.call_deferred()
func _exit_tree(): if mode != OFF: multiplayer.multiplayer_peer.close()

func look() -> int: return 0 if mode != CLIENT else multiplayer.get_unique_id() # which body and clothes you wear, the same on every screen
func count() -> int: return avatars.size() + (0 if alone else 1)

# ---- people coming and going
@rpc("any_peer", "reliable") func _hello(v: int, nm: String, gear := {}):
	if mode != SERVER: return
	var id := multiplayer.get_remote_sender_id(); if _greeted.has(id): return
	if v != VERSION: _sorry.rpc_id(id, "That game is a different version. Update both and try again."); return
	nm = clean(nm); gear = Guns.clean_look(gear); var who := {}; if not alone: who[1] = [me, Guns.look(world.weapons.bag.gun())]
	for k in avatars: who[k] = [avatars[k].title, avatars[k].gear]
	var gone := []; for c in world.camps: gone.append(range(c.members.size()).filter(func(i): return not is_instance_valid(c.members[i]) or c.members[i].dead))
	_greeted[id] = true; _claim[id] = MOST_RATE; _welcome.rpc_id(id, who, gone, world.hour); _add(id, nm, gear)
	for k in avatars: if k != id: _joined.rpc_id(k, id, nm, gear)
	print("%s joined, %d playing" % [nm, count()])
@rpc("authority", "reliable") func _sorry(why: String): leave.call_deferred(why)
@rpc("authority", "reliable") func _welcome(who: Dictionary, gone: Array, hour: int):
	_enter(); for i in mini(gone.size(), world.camps.size()): world.camps[i].catch_up(gone[i])
	world.set_time(hour); for id in who: _add(id, who[id][0], Guns.clean_look(who[id][1]))
	world.hud.toast("You're in. %d playing." % count())
@rpc("authority", "reliable") func _joined(id: int, nm: String, gear: Dictionary): _add(id, nm, Guns.clean_look(gear))
@rpc("authority", "reliable") func _left(id: int): _remove(id)
func _add(id: int, nm: String, gear: Dictionary = Gear.PARTS):
	if avatars.has(id): return
	var a := Avatar.new(); a.id = id; a.title = nm; a.gear = gear; a.world = world; world.add_child(a); avatars[id] = a; world.hud.feed("%s joined" % nm)
## Someone built or picked another gun, so everyone sees the new one in their hands.
func tell_gear():
	var g := Guns.look(world.weapons.bag.gun())
	if mode == CLIENT and _ready_to_talk(): _out(func(): _gear.rpc_id(1, 0, g))
	elif mode == SERVER and not alone: for k in avatars: _out(_gear.rpc_id.bind(k, 1, g))
@rpc("any_peer", "reliable") func _gear(id: int, g: Dictionary):
	var from := multiplayer.get_remote_sender_id(); if mode == SERVER: id = from
	elif from != 1: return
	if not avatars.has(id): return
	g = Guns.clean_look(g); if avatars[id].gear != g: avatars[id].gear = g; avatars[id].rebuild()
	if mode == SERVER: for k in avatars: if k != id: _out(_gear.rpc_id.bind(k, id, g))
## Someone starts loading: which place is the first empty one, and how many cells go in.
func tell_load(from: int, n: int):
	if mode == CLIENT and _ready_to_talk(): _out(func(): _load.rpc_id(1, 0, from, n))
	elif mode == SERVER and not alone: for k in avatars: _out(_load.rpc_id.bind(k, 1, from, n))
@rpc("any_peer", "reliable") func _load(id: int, from: int, n: int):
	var sent := multiplayer.get_remote_sender_id(); if mode == SERVER: id = sent
	elif sent != 1: return
	if not avatars.has(id) or not avatars[id].loads(from, n): return
	if mode == SERVER: for k in avatars: if k != id: _out(_load.rpc_id.bind(k, id, from, n))
func _remove(id: int):
	if not avatars.has(id): return
	world.hud.feed("%s left" % avatars[id].title); avatars[id].queue_free(); avatars.erase(id)
func _gone(id: int):
	if mode != SERVER or not _greeted.has(id): return
	print("%s left, %d playing" % [avatars[id].title, count() - 1]); _remove(id); _greeted.erase(id); _claim.erase(id); for k in avatars: _left.rpc_id(k, id)

# ---- sending
## Everything goes out through here, so a bad connection can be faked in tests.
func _out(f: Callable, can_lose := false):
	if can_lose and randf() < _fake[2]: return
	if _fake[0] <= 0: f.call()
	else: get_tree().create_timer(maxf(.001, _fake[0] + (randf_range(0, _fake[1]) if can_lose else _fake[1])), true, false, true).timeout.connect(func(): if mode != OFF and (f.get_bound_arguments_count() == 0 or f.get_bound_arguments()[0] in multiplayer.get_peers()): f.call())

func _ready_to_talk() -> bool: return mode == SERVER or mode == CLIENT and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

func _physics_process(dt):
	if mode == OFF or not _ready_to_talk(): return
	_tick += 1
	if _tick % SEND == 0 and not alone and (mode == SERVER or avatars.size() > 0):
		var b := _pack_me()
		if mode == CLIENT: _out(func(): _me.rpc_id(1, b), true)
		else: for k in avatars: _out(_them.rpc_id.bind(k, 1, b), true)
	if mode == SERVER:
		for k in _claim: _claim[k] = minf(MOST_RATE, _claim[k] + MOST_RATE * dt)
		if _tick % SNAP == 0 and avatars.size() > 0: var s := _pack_foes(); if s.size() > 8: for k in avatars: _out(_foes.rpc_id.bind(k, s), true)
		if _tick % 60 == 0: _bring_back(.5)
	elif _tick % 120 == 0: var p = (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(1); if p: ping = p.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)

func _pack_me() -> PackedByteArray:
	var p: Player = world.player; var W: Weapons = world.weapons; var s := StreamPeerBuffer.new(); s.put_double(now()); for i in 3: s.put_float(p.global_position[i])
	for i in 3: s.put_16(clampi(int(p.velocity[i] * 100), -32000, 32000))
	s.put_16(int(wrapf(p.rotation.y, -PI, PI) * 10000)); s.put_16(int(p.head.rotation.x * 10000)); s.put_u8(p.state); s.put_u8((1 if p.dead else 0) | (2 if p.grounded() else 0) | (4 if p.low() else 0) | (8 if W.current == 1 else 0) | (16 if W.reload_t > 0 else 0) | (32 if W._wait else 0) | (64 if W.aiming() else 0)); s.put_u8(clampi(int(ceilf(p.hp)), 0, 255)); return s.data_array
static func unpack(b: PackedByteArray) -> Array: # [time, position, velocity, yaw, pitch, [state, flags, health]], or nothing if it makes no sense
	if b.size() != 33: return []
	var s := StreamPeerBuffer.new(); s.data_array = b; var t := s.get_double(); var p := Vector3(s.get_float(), s.get_float(), s.get_float()); var v := Vector3(s.get_16(), s.get_16(), s.get_16()) * .01
	if not is_finite(t) or not p.is_finite() or absf(p.x) > 5000 or absf(p.y) > 5000 or absf(p.z) > 5000: return []
	return [t, p, v, s.get_16() * .0001, clampf(s.get_16() * .0001, -1.55, 1.55), [mini(s.get_u8(), 5), s.get_u8(), s.get_u8()]]
@rpc("any_peer", "unreliable") func _me(b: PackedByteArray):
	var id := multiplayer.get_remote_sender_id(); if mode != SERVER or not avatars.has(id): return
	var e := unpack(b); if e.is_empty(): return
	avatars[id].heard(e); for k in avatars: if k != id: _out(_them.rpc_id.bind(k, id, b), true)
@rpc("authority", "unreliable") func _them(id: int, b: PackedByteArray):
	if avatars.has(id): var e := unpack(b); if not e.is_empty(): avatars[id].heard(e)

# ---- enemies
func foe(id: int) -> Skeleton:
	if id < 0 or id / 16 >= world.camps.size() or id % 16 >= world.camps[id / 16].members.size(): return null
	var g = world.camps[id / 16].members[id % 16]; return g if is_instance_valid(g) else null
func _pack_foes() -> PackedByteArray:
	var s := StreamPeerBuffer.new(); s.put_double(now())
	for c in world.camps:
		for g in c.members:
			if not is_instance_valid(g) or g.dead: continue
			if g.state == Skeleton.G.IDLE and (_tick / SNAP + g.gid) % 10 != 0 and g.velocity.length_squared() < .01: continue # standing still: a reminder now and then is enough
			s.put_u8(g.gid); for i in 3: s.put_16(clampi(int(g.global_position[i] * 100), -32000, 32000))
			for i in 3: s.put_8(clampi(int(g.velocity[i] * 4), -127, 127))
			s.put_u8(int(wrapf(g._yaw, 0, TAU) / TAU * 255)); s.put_u8(g.state | g.attack << 4); s.put_u8(clampi(int(g._t * 50), 0, 255)); s.put_u8(clampi(int(g._dur * 50), 0, 255))
	return s.data_array
@rpc("authority", "unreliable") func _foes(b: PackedByteArray):
	if (b.size() - 8) % 14 != 0: return
	var s := StreamPeerBuffer.new(); s.data_array = b; var t := s.get_double(); _clock.heard(t)
	for i in (b.size() - 8) / 14:
		var id := s.get_u8(); var p := Vector3(s.get_16(), s.get_16(), s.get_16()) * .01; var v := Vector3(s.get_8(), s.get_8(), s.get_8()) * .25; var yaw := s.get_u8() / 255.0 * TAU; var st := s.get_u8(); var gt := s.get_u8() * .02; var du := s.get_u8() * .02
		if not _tracks.has(id): _tracks[id] = Track.new()
		_tracks[id].add([t, p, v, yaw, 0.0, [st, gt, du]])
func _process(_dt):
	if mode != CLIENT: return
	var t := _clock.there() - BEHIND
	for id in _tracks: var g := foe(id); if g: var e: Array = _tracks[id].at(t); if not e.is_empty(): g.show_state(e[1], e[2], e[3], e[5][0] & 15, e[5][1], e[5][2], e[5][0] >> 4)

func send_hit(id: int, dmg: float, push: Vector3, big: bool, kind := 0, slow := 0.0): _out(func(): _hit.rpc_id(1, id, dmg, push, big, kind, slow))
@rpc("any_peer", "reliable") func _hit(gid: int, dmg: float, push: Vector3, big: bool, kind := 0, slow := 0.0):
	var id := multiplayer.get_remote_sender_id(); if mode != SERVER or not avatars.has(id): return
	var g := foe(gid); if g == null or g.dead: return
	var a: Avatar = avatars[id]; dmg = clampf(dmg, 0, MOST_HIT) if is_finite(dmg) else 0.0
	if a.dead or not push.is_finite() or a.newest().distance_to(g.global_position) > Guns.reach(a.gear) + 6 or _claim[id] < dmg: return
	_claim[id] -= dmg; g.hit(dmg, push.limit_length(22), big, id, clampi(kind, 0, 3), clampf(slow, 0, .6) if is_finite(slow) else 0.0)
func tell_hit(g: Skeleton, push: Vector3, big: bool, by: int, kind := 0, slow := 0.0): if g.gid >= 0: for k in avatars: _out(_was_hit.rpc_id.bind(k, g.gid, g.hp, push, big, by if by > 0 else 1, kind, slow))
@rpc("authority", "reliable") func _was_hit(gid: int, hp: float, push: Vector3, big: bool, by: int, kind := 0, slow := 0.0):
	var g := foe(gid); if g == null or g.dead: return
	g.hp = hp; if by != multiplayer.get_unique_id(): g.feel(big, kind, slow)
	if hp <= 0: _tracks.erase(gid); g.die(push)

func hurt_player(id: int, dmg: float, from: Vector3, push := 1.0): _out(_hurt.rpc_id.bind(id, dmg, from, push))
@rpc("authority", "reliable") func _hurt(dmg: float, from: Vector3, push: float): # you may have dodged it on your own screen, and that is what counts
	if world.player.global_position.distance_to(from) < 5.5: world.player.hurt(dmg, from, push)

func _bring_back(dt: float):
	for i in world.camps.size():
		var c: Camp = world.camps[i]; if not c.cleared: _camp_t.erase(i); continue
		_camp_t[i] = _camp_t.get(i, 0.0) + dt
		if _camp_t[i] >= back and world.nearest_player(c.global_position).global_position.distance_to(c.global_position) > 30: _camp_t.erase(i); world.make_camp(i); for k in avatars: _out(_new_camp.rpc_id.bind(k, i))
@rpc("authority", "reliable") func _new_camp(i: int):
	if i < 0 or i >= world.camps.size(): return
	for id in _tracks.keys(): if id / 16 == i: _tracks.erase(id)
	world.make_camp(i)

# ---- shots, swings and things in the air
func act(what: int, v: Vector3):
	if mode == CLIENT and _ready_to_talk(): _out(func(): _act.rpc_id(1, what, v), what == SHOT)
	elif mode == SERVER: for k in avatars: _out(_acted.rpc_id.bind(k, 1, what, v), what == SHOT)
@rpc("any_peer", "unreliable") func _act(what: int, v: Vector3):
	var id := multiplayer.get_remote_sender_id(); if mode != SERVER or not avatars.has(id) or not v.is_finite(): return
	avatars[id].act(what, v); for k in avatars: if k != id: _out(_acted.rpc_id.bind(k, id, what, v), what == SHOT)
@rpc("authority", "unreliable") func _acted(id: int, what: int, v: Vector3): if avatars.has(id): avatars[id].act(what, v)

func tell_shot(r: Shot):
	if mode != SERVER: return
	_shot_n += 1; r.rid = _shot_n; _shots[r.rid] = r; for k in _shots.keys(): if not is_instance_valid(_shots[k]): _shots.erase(k)
	for k in avatars: _out(_shot.rpc_id.bind(k, r.rid, r.what, r.from.gid, r.global_position, r.vel))
@rpc("authority", "reliable") func _shot(rid: int, what: int, gid: int, at: Vector3, vel: Vector3):
	var r := Shot.new(); r.world = world; r.rid = rid; r.what = clampi(what, 0, Arsenal.SHOTS.size() - 1); r.from = foe(gid); r.vel = vel; world.add_child(r); r.global_position = at; _shots[rid] = r
func tell_zone(what: int, at: Vector3, r: float, wait: float, dmg: float): if mode == SERVER: for k in avatars: _out(_zone.rpc_id.bind(k, what, at, r, wait, dmg))
@rpc("authority", "reliable") func _zone(what: int, at: Vector3, r: float, wait: float, dmg: float): Zone.make(world, what, at, r, wait, dmg)
func tell_bat(r: Shot):
	if mode == CLIENT: _out(_bat.rpc_id.bind(1, r.rid, r.global_position, r.vel))
	elif mode == SERVER: for k in avatars: _out(_batted.rpc_id.bind(k, r.rid, r.global_position, r.vel))
@rpc("any_peer", "reliable") func _bat(rid: int, at: Vector3, vel: Vector3):
	var id := multiplayer.get_remote_sender_id(); if mode != SERVER or not avatars.has(id) or not at.is_finite() or not vel.is_finite(): return
	_batted(rid, at, vel.limit_length(40)); for k in avatars: if k != id: _out(_batted.rpc_id.bind(k, rid, at, vel.limit_length(40)))
@rpc("authority", "reliable") func _batted(rid: int, at: Vector3, vel: Vector3):
	var r = _shots.get(rid); if is_instance_valid(r): r.friendly = true; r.mine = false; r._t = 0; r.global_position = at; r.vel = vel; world.sfx.at("clang", at, .9, .8)
