class_name Poses
## The still poses the new body is made of, after David Rosen's. Walking, running, both backwards, standing, holding a gun and dying
## come from Kevin Iglesias' soldier (art/soldier.gd); crouching, jumping, sliding and the sword from the library. Everything between them is
## worked out by puppet.gd. Without models/soldier.res, which can't be shared, it makes do with the library alone.

const KEYS := 8                 # stills to one turn of the wheel

var sk: Skeleton3D
var bones: Array[int] = []      # every bone that is posed: all but the fingers
var up: PackedInt32Array        # parent of each bone
var at: PackedVector3Array      # where each bone sits on its parent
var rest: Array[Quaternion] = []
var all := {}                   # name: {"q": how each bone turns, "hips": where the hips are}
var _lib: AnimationLibrary
var falls := {"back": ["Death01"], "on": ["Death01"]} # dying: thrown on your back, or falling on your face
var _tracks := {}

func _init(s: Skeleton3D, lib: AnimationLibrary):
	sk = s; _lib = lib
	for b in sk.get_bone_count():
		var n := sk.get_bone_name(b); up.append(sk.get_bone_parent(b)); at.append(sk.get_bone_rest(b).origin); rest.append(sk.get_bone_rest(b).basis.get_rotation_quaternion())
		if not ["index", "middle", "ring", "pinky", "thumb"].any(func(f): return n.begins_with(f)) and not "leaf" in n: bones.append(b)
	# name, animation, moment (share of its length), height of the hips, how much of its own lean to keep, foot that stays put
	for p in [["stand", "Idle_Loop", 0.0, .948, 1.0, ""], ["crouch", "Crouch_Idle_Loop", 0.0, .52, .6, ""],
			["walk_pass", "Walk_Loop", .27, .935, .5, "l"], ["walk_reach", "Walk_Loop", .52, .90, .5, ""],
			["run_pass", "Sprint_Loop", .11, .895, .25, "l"], ["run_reach", "Sprint_Loop", .36, .945, .25, ""],
			["crawl_pass", "Crouch_Fwd_Loop", .25, .55, .6, "l"], ["crawl_reach", "Crouch_Fwd_Loop", .5, .52, .6, ""],
			["rise", "Jump_Loop", 0.0, .87, .3, ""], ["fall", "Jump_Land", 0.0, .93, .5, ""]]: _take(p)
	_stance("stand", "Idle_Loop", .72, .5); all["stand_gun"] = all.stand
	for g in ["walk", "run", "crawl"]: all[g] = [all[g + "_pass"], all[g + "_reach"], _mirror(all[g + "_pass"]), _mirror(all[g + "_reach"])]
	for g in ["walk", "run"]: all[g + "_back"] = all[g]
	all["slide"] = clip("Slide_Loop", 0.0); all["sword"] = clip("Sword_Hold", 0.0); all["gun"] = all.sword; all["carry"] = all.sword
	if _lib.has_animation("Soldier_Run"):
		all["walk"] = _gait("Soldier_Walk", 1, .5, 0); all["run"] = _gait("Soldier_Run", 1, .25, .45); all["walk_back"] = _gait("Soldier_Walk_Back", -1, .5, 0); all["run_back"] = _gait("Soldier_Run_Back", -1, .5, .45)
		_stance("stand", "Soldier_Idle", .8, .8); _stance("stand_gun", "Soldier_Stand", .8, .6); all["gun"] = clip("Soldier_Rifle", 0.0); all["carry"] = clip("Soldier_Carry", 0.0); falls = {"back": ["Soldier_Death_2"], "on": ["Soldier_Death_1", "Soldier_Death_3"]}

## A whole turn of the wheel from one animation. It starts with the left foot down, right under the body, so that every gait is in step with the others.
## way: -1 for walking backwards, when the wheel turns back. lean: how much of its own lean to keep.
## quick: how much faster a foot goes by while it is down. The animation is a jog, and the faster you run the less time a foot has on the ground.
func _gait(n: String, way: int, lean: float, quick: float) -> Array:
	var a := _lib.get_animation(n); var h := sk.find_bone("pelvis"); var f := sk.find_bone("foot_l"); var calm: Quaternion = Gear.fk(sk, "Soldier_Idle", 0.0)[h].basis.orthonormalized().get_rotation_quaternion(); var best := INF; var from := 0.0; var out := []
	for i in 40: var P := Gear.fk(sk, n, a.length * i / 40); var d := absf(P[f].origin.z - P[h].origin.z) + 6 * maxf(0, P[f].origin.y - .08); if d < best: best = d; from = i / 40.0
	for i in KEYS:
		var P := Gear.fk(sk, n, a.length * fposmod(from + way * (i / float(KEYS) + quick * sin(TAU * 2 * i / KEYS) / (TAU * 2)), 1)); var feet := {}; for s in ["l", "r"]: feet[s] = P[sk.find_bone("foot_" + s)].origin
		Stride._hips(sk, P, calm.slerp(P[h].basis.orthonormalized().get_rotation_quaternion(), lean)); for s in ["l", "r"]: Stride._leg(sk, P, s, feet[s])
		out.append(_pack(P))
	return out

func _take(p: Array):
	var a := _lib.get_animation(p[1]); var P := Gear.fk(sk, p[1], a.length * p[2]); var h := sk.find_bone("pelvis"); var calm: Quaternion = Gear.fk(sk, "Idle_Loop", 0.0)[h].basis.orthonormalized().get_rotation_quaternion()
	Stride._hips(sk, P, calm.slerp(P[h].basis.orthonormalized().get_rotation_quaternion(), p[4])); var feet := {}
	for s in ["l", "r"]: feet[s] = P[sk.find_bone("foot_" + s)].origin
	Stride._raise(P, p[3] - P[h].origin.y); if p[5] != "": Stride._leg(sk, P, p[5], Vector3(feet[p[5]].x, .06, feet[p[5]].z))
	if p[0] == "crouch": for s in ["l", "r"]: Stride._leg(sk, P, s, feet[s])
	all[p[0]] = _pack(P)

## Standing on nearly straight legs, feet a little closer together than in the animation.
func _stance(name_: String, n: String, wide: float, deep: float):
	var P := Gear.fk(sk, n, 0.0); var h := sk.find_bone("pelvis"); Stride._raise(P, .948 - P[h].origin.y); var c: Vector3 = P[h].origin
	for s in ["l", "r"]: var f: Vector3 = P[sk.find_bone("foot_" + s)].origin; Stride._leg(sk, P, s, Vector3(c.x + (f.x - c.x) * wide, .06, c.z + (f.z - c.z) * deep))
	all[name_] = _pack(P)

func _pack(P: Array) -> Dictionary:
	var q: Array[Quaternion] = []; q.assign(rest)
	for b in bones: q[b] = ((P[up[b]].basis.orthonormalized().inverse() if up[b] >= 0 else Basis()) * P[b].basis.orthonormalized()).get_rotation_quaternion()
	return {"q": q, "hips": P[sk.find_bone("pelvis")].origin}
func _unpack(p: Dictionary) -> Array:
	var P := []
	for b in sk.get_bone_count():
		var L := Transform3D(Basis(p.q[b]), at[b]); P.append(L if up[b] < 0 else P[up[b]] * L)
		if sk.get_bone_name(b) == "pelvis": P[b].origin = p.hips
	return P
func _mirror(p: Dictionary) -> Dictionary: return _pack(Stride._mirror(sk, _unpack(p)))

## One moment of a library animation, for the sword swings and for dying. Only the bones in "only", if given.
func clip(n: String, t: float, only: Array = []) -> Dictionary:
	if not _tracks.has(n):
		var a0 := _lib.get_animation(n); var T := {}; for b in sk.get_bone_count(): var i := a0.find_track(NodePath("Skeleton3D:" + sk.get_bone_name(b)), Animation.TYPE_ROTATION_3D); if i >= 0: T[b] = i
		_tracks[n] = [a0, T, a0.find_track(NodePath("Skeleton3D:pelvis"), Animation.TYPE_POSITION_3D)]
	var a: Animation = _tracks[n][0]; var tr: Dictionary = _tracks[n][1]; var q: Array[Quaternion] = []; q.assign(rest); t = clampf(t, 0, a.length)
	for b in (only if not only.is_empty() else tr.keys()): if tr.has(b): q[b] = a.rotation_track_interpolate(tr[b], t)
	return {"q": q, "hips": Transform3D(Basis(rest[0]), at[0]) * a.position_track_interpolate(_tracks[n][2], t) if _tracks[n][2] >= 0 else Vector3(0, .95, 0)}
