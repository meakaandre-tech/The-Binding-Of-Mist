extends SceneTree
## Turns iStep's First Person Hands (see CREDITS.md) into moves for our own hands: models/hands.res.
## Every clip says where the gun and both wrists are, seen from the eyes (x left, y up, z ahead), and how every finger bends. puppet.gd puts the
## hands of the real body there, and works out the arms.
## His files must not be shared, so neither is the result. It is in the private repository. To make it: unpack the pack, then
##   godot --headless --path . --script art/hands.gd -- <folder>/First_Person_Hands_v1.0

const CLIPS := {"Rifle": ["Idle", "Walk", "Run", "Draw", "Away", "Aim", "Fire", "Inspect"], "Pistol": ["Idle", "Walk", "Run", "Draw", "Away", "Aim", "Fire", "Inspect"], "Shotgun": ["Idle", "ReloadStart", "ReloadShell", "ReloadEnd"]}
const FINGERS := ["index", "middle", "ring", "pinky", "thumb"]

func _initialize():
	var folder: String = OS.get_cmdline_user_args()[0] + "/GLB/"; var body: Node = load("res://models/male.glb").instantiate(); var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]; var lib := AnimationLibrary.new(); var hands := _open(folder + "Hands.glb")
	for thing in CLIPS:
		var g := _open(folder + "Things/%s.glb" % thing)
		for c in CLIPS[thing]: var n: String = thing + c; lib.add_animation(n, _turn(hands, g, n, sk)); print(n, "  ", lib.get_animation(n).length)
		g[0].free()
	hands[0].free(); body.free(); ResourceSaver.save(lib, "res://models/hands.res", ResourceSaver.FLAG_COMPRESS); quit()

func _open(file: String) -> Array:
	var doc := GLTFDocument.new(); var state := GLTFState.new(); doc.append_from_file(file, state); var s := doc.generate_scene(state, 60); return [s, s.find_children("*", "Skeleton3D", true, false)[0], s.find_children("*", "AnimationPlayer", true, false)[0]]

## Every bone of one of his skeletons at a moment.
func _pose(of: Array, a: Animation, tracks: Dictionary, t: float) -> Array:
	var s: Skeleton3D = of[1]; var P := []
	for b in s.get_bone_count():
		var L := s.get_bone_rest(b); var T: Array = tracks.get(s.get_bone_name(b), [-1, -1, -1])
		if T[1] >= 0: L.basis = Basis(a.rotation_track_interpolate(T[1], t))
		if T[2] >= 0: L.basis = L.basis.scaled_local(a.scale_track_interpolate(T[2], t).max(Vector3.ONE * .0001))
		if T[0] >= 0: L.origin = a.position_track_interpolate(T[0], t)
		P.append(L if s.get_bone_parent(b) < 0 else P[s.get_bone_parent(b)] * L)
	return P
func _tracks(a: Animation) -> Dictionary:
	var o := {}
	for i in a.get_track_count():
		var n := String(a.track_get_path(i).get_concatenated_subnames()); if not o.has(n): o[n] = [-1, -1, -1]
		match a.track_get_type(i):
			Animation.TYPE_POSITION_3D: o[n][0] = i
			Animation.TYPE_ROTATION_3D: o[n][1] = i
			Animation.TYPE_SCALE_3D: o[n][2] = i
	return o

func _turn(hands: Array, thing: Array, n: String, sk: Skeleton3D) -> Animation:
	var his: Skeleton3D = hands[1]; var ha: Animation = hands[2].get_animation(n); var ta: Animation = thing[2].get_animation(n); var ht := _tracks(ha); var tt := _tracks(ta); var gun: Skeleton3D = thing[1]; var o := Animation.new(); o.length = ha.length
	var bone := func(s: String) -> int: var i := his.find_bone(s); return i if i >= 0 else his.find_bone(s.replace(".", "_"))
	var map := {}
	for x in ["l", "r"]:
		map["hand_" + x] = "Hand." + x.to_upper()
		for f in FINGERS: for i in 3: map["%s_0%d_%s" % [f, i + 1, x]] = "%s%d.%s" % [f.capitalize(), i + 1, x.to_upper()]
	# line his resting hands up with ours: along every finger, and the palm along the knuckles
	var fit := {}; var mine := func(s: String) -> Transform3D: return sk.get_bone_global_rest(sk.find_bone(s))
	var rest := func(s: String) -> Transform3D: return his.get_bone_global_rest(bone.call(map[s]))
	for s in map:
		var x: String = s[-1]; var to: String = "middle_01_" + x if s.begins_with("hand") else s.replace("02", "03").replace("01", "02") if not "_03_" in s else ""
		if to == "": fit[s] = fit[s.replace("03", "02")]; continue
		var d0: Vector3 = (mine.call(to).origin - mine.call(s).origin).normalized(); var d1: Vector3 = (rest.call(to).origin - rest.call(s).origin).normalized(); var k0: Vector3 = mine.call("index_01_" + x).origin - mine.call("pinky_01_" + x).origin; var k1: Vector3 = rest.call("index_01_" + x).origin - rest.call("pinky_01_" + x).origin
		var B0 := Basis(d0, (k0 - d0 * k0.dot(d0)).normalized(), d0.cross((k0 - d0 * k0.dot(d0)).normalized())); var B1 := Basis(d1, (k1 - d1 * k1.dot(d1)).normalized(), d1.cross((k1 - d1 * k1.dot(d1)).normalized())); fit[s] = B1 * B0.inverse()
	var track := {}; var add := func(s: String, kind: int): track[[s, kind]] = o.add_track(kind); o.track_set_path(track[[s, kind]], NodePath("x:" + s))
	for s in ["gun", "hand_l", "hand_r"] + (["cell"] if n.begins_with("Shotgun") else []): add.call(s, Animation.TYPE_POSITION_3D); add.call(s, Animation.TYPE_ROTATION_3D)
	for s in map: if not s.begins_with("hand"): add.call(s, Animation.TYPE_ROTATION_3D)
	var steps := roundi(ha.length * 60); var size := (mine.call("hand_l").origin as Vector3).distance_to(mine.call("middle_03_l").origin) / (rest.call("hand_l").origin as Vector3).distance_to(rest.call("middle_03_l").origin); print("   our hands are %.2f of his" % size)
	for k in steps + 1:
		var t := minf(k / 60.0, ha.length); var H := _pose(hands, ha, ht, t); var T := _pose(thing, ta, tt, t); var G := {}
		for s in map:
			var b: int = bone.call(map[s]); G[s] = (H[b].basis as Basis).orthonormalized() * (his.get_bone_global_rest(b).basis as Basis).orthonormalized().inverse() * (fit[s] as Basis) * (mine.call(s).basis as Basis).orthonormalized()
			if s.begins_with("hand"): o.position_track_insert_key(track[[s, Animation.TYPE_POSITION_3D]], t, H[b].origin); o.rotation_track_insert_key(track[[s, Animation.TYPE_ROTATION_3D]], t, G[s].get_rotation_quaternion())
			else: var up := sk.get_bone_name(sk.get_bone_parent(sk.find_bone(s))); var P: Basis = G[up] if G.has(up) else G["hand_" + s[-1]] * (mine.call("hand_" + s[-1]).basis as Basis).orthonormalized().inverse() * (mine.call(up).basis as Basis).orthonormalized(); o.rotation_track_insert_key(track[[s, Animation.TYPE_ROTATION_3D]], t, (P.inverse() * G[s]).get_rotation_quaternion())
		for s in ["gun", "cell"]:
			if not track.has([s, Animation.TYPE_POSITION_3D]): continue
			var q: Transform3D = T[gun.find_bone({"gun": "Body", "cell": "Shell"}[s])]; o.position_track_insert_key(track[[s, Animation.TYPE_POSITION_3D]], t, q.origin if q.basis.get_scale().x > .01 or s == "gun" else Vector3(0, -9, 0)); o.rotation_track_insert_key(track[[s, Animation.TYPE_ROTATION_3D]], t, q.basis.orthonormalized().get_rotation_quaternion())
	return o
