extends SceneTree
## Turns Kevin Iglesias' free animations (see CREDITS.md) into moves for our own skeleton: models/soldier.res.
## Every bone turns as much as it did in his, from the same arms-out pose, and the hips are scaled to our longer or shorter legs.
## His files must not be shared, so that file is not in git. To make it: put the "Animations/Male" folders in one place, then
##   godot --headless --path . --script art/soldier.gd -- <folder>

const BONES := {"pelvis": "B-hips", "spine_01": "B-spine", "spine_02": "B-spine+", "spine_03": "B-chest", "neck_01": "B-neck", "Head": "B-head"}
const LIMBS := {"clavicle_": "B-shoulder.", "upperarm_": "B-upperArm.", "lowerarm_": "B-forearm.", "hand_": "B-hand.", "thigh_": "B-thigh.", "calf_": "B-shin.", "foot_": "B-foot.", "ball_": "B-toe."}
const ENDS := {"upperarm_": "lowerarm_", "lowerarm_": "hand_", "hand_": "middle_01_", "thigh_": "calf_", "calf_": "foot_"} # bones that must point the same way in both rest poses
const FINGERS := {"index": "indexFinger", "middle": "middleFinger", "ring": "ringFinger", "pinky": "pinky", "thumb": "thumb"}
const MOVES := {"Stand": "MilitaryIdle01", "Idle": "Idle01", "Walk": "Walk01_Forward", "Walk_Back": "Walk01_Backward", "Run": "Run01_Forward", "Run_Back": "Run01_Backward", "Rifle": "AssaultRifle_Aim01", "Carry": "WeaponHold_AssaultRifle01", "Pistol": "Gun_Aim02", "Guard": "CombatIdle1H01", "Cut": "Attack1H01_R", "Cut_Two": "Attack2H01", "Hurt": "Damage01", "Hurt_Big": "Damage02", "Death_1": "Death01", "Death_2": "Death02", "Death_3": "Death03"}

func _initialize():
	var folder := OS.get_cmdline_user_args()[0]; var files := {}; _find(folder, files); var body: Node = load("res://models/male.glb").instantiate(); var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]; var lib := AnimationLibrary.new()
	for n in MOVES: lib.add_animation("Soldier_" + n, _turn(files["HumanM@" + MOVES[n] + ".fbx"], sk)); print(n, "  ", lib.get_animation("Soldier_" + n).length)
	ResourceSaver.save(lib, "res://models/soldier.res", ResourceSaver.FLAG_COMPRESS); body.free(); quit()

func _find(d: String, out: Dictionary):
	for f in DirAccess.get_files_at(d): if f.ends_with(".fbx"): out[f] = d.path_join(f)
	for s in DirAccess.get_directories_at(d): _find(d.path_join(s), out)

func _turn(file: String, sk: Skeleton3D) -> Animation:
	var doc := FBXDocument.new(); var state := FBXState.new(); doc.append_from_file(file, state); var s := doc.generate_scene(state); var his: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]; var a: Animation
	var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]; a = ap.get_animation(ap.get_animation_list()[0])
	var map := {}; for b in BONES: map[b] = BONES[b]
	for x in ["l", "r"]:
		for b in LIMBS: map[b + x] = LIMBS[b] + x.to_upper()
		for f in FINGERS: for i in 3: map["%s_0%d_%s" % [f, i + 1, x]] = "B-%s0%d.%s" % [FINGERS[f], i + 1, x.to_upper()]
	var mine := []; for b in sk.get_bone_count(): mine.append(sk.get_bone_global_rest(b))
	var theirs := []; for b in his.get_bone_count(): theirs.append(his.get_bone_global_rest(b))
	# line our rest pose up with his
	var fit := {}
	for b in sk.get_bone_count():
		var n := sk.get_bone_name(b); fit[b] = Basis(); if not map.has(n): continue
		var to := ""; for e in ENDS: if n.begins_with(e) and n.length() == e.length() + 1: to = ENDS[e] + n[-1]
		if to == "" and n.get_slice_count("_") == 3 and not "03" in n and map.has(n.replace("01", "02")): to = n.replace("02", "03").replace("01", "02")
		if to == "" and "_03_" in n: fit[b] = fit[sk.get_bone_parent(b)]; continue
		if to == "": continue
		var d0: Vector3 = (mine[sk.find_bone(to)].origin - mine[b].origin).normalized(); var d1: Vector3 = (theirs[his.find_bone(map[to])].origin - theirs[his.find_bone(map[n])].origin).normalized(); fit[b] = Basis(Quaternion(d0, d1))
		if n.begins_with("hand_"): # and the palms: along the knuckles
			var k := "index_01_" + n[-1]; var l := "pinky_01_" + n[-1]; var k0: Vector3 = fit[b] * (mine[sk.find_bone(k)].origin - mine[sk.find_bone(l)].origin); var k1: Vector3 = theirs[his.find_bone(map[k])].origin - theirs[his.find_bone(map[l])].origin
			fit[b] = Basis(d1, (k0 - d1 * k0.dot(d1)).signed_angle_to(k1 - d1 * k1.dot(d1), d1)) * fit[b]
	var o := Animation.new(); o.length = a.length; var T := {}; var hips := sk.find_bone("pelvis"); var size: float = mine[sk.find_bone("thigh_l")].origin.y / theirs[his.find_bone("B-thigh.L")].origin.y
	for b in sk.get_bone_count(): if map.has(sk.get_bone_name(b)): T[b] = o.add_track(Animation.TYPE_ROTATION_3D); o.track_set_path(T[b], NodePath("Skeleton3D:" + sk.get_bone_name(b)))
	var place := o.add_track(Animation.TYPE_POSITION_3D); o.track_set_path(place, NodePath("Skeleton3D:pelvis")); var steps := ceili(a.length * 30); var root := his.find_bone("B-root")
	for i in steps + 1:
		var t := a.length * i / steps; var H := []; var G := []
		for b in his.get_bone_count():
			var L := his.get_bone_rest(b); var q := _track(a, his.get_bone_name(b), Animation.TYPE_ROTATION_3D); var p := _track(a, his.get_bone_name(b), Animation.TYPE_POSITION_3D)
			if b != root: if q >= 0: L.basis = Basis(a.rotation_track_interpolate(q, t))
			if b != root: if p >= 0: L.origin = a.position_track_interpolate(p, t)
			H.append(L if his.get_bone_parent(b) < 0 else H[his.get_bone_parent(b)] * L)
		for b in sk.get_bone_count():
			var n := sk.get_bone_name(b); var up := sk.get_bone_parent(b); var r: Transform3D = sk.get_bone_rest(b) if up < 0 else G[up] * sk.get_bone_rest(b)
			if T.has(b):
				var q := _moved(his, H, theirs, map[n]) if map[n] != "B-spine+" else _moved(his, H, theirs, "B-spine").slerp(_moved(his, H, theirs, "B-chest"), .5)
				r.basis = Basis(q) * fit[b] * (mine[b].basis as Basis).orthonormalized(); o.rotation_track_insert_key(T[b], t, ((G[up].basis as Basis).orthonormalized().inverse() * r.basis).get_rotation_quaternion())
			if b == hips: var h := his.find_bone("B-hips"); r.origin = mine[b].origin + (H[h].origin - theirs[h].origin) * size; o.position_track_insert_key(place, t, (G[up] as Transform3D).affine_inverse() * r.origin)
			G.append(r)
	s.free(); return o

func _moved(his: Skeleton3D, H: Array, rest: Array, n: String) -> Quaternion: var b := his.find_bone(n); return ((H[b].basis as Basis).orthonormalized() * (rest[b].basis as Basis).orthonormalized().inverse()).get_rotation_quaternion()
func _track(a: Animation, n: String, kind: int) -> int:
	for i in a.get_track_count(): if a.track_get_type(i) == kind and a.track_get_path(i).get_concatenated_subnames() == n: return i
	return -1
