class_name Moves
## The moves of the hands, from iStep's First Person Hands by way of art/hands.gd. One moment of one is where the gun and both wrists are, seen from
## the eyes (x left, y up, z ahead), and how every finger bends. The file can't be shared, so it may be missing: then puppet.gd works the hands out itself.
const FILE := "res://models/hands.res"
const PARTS := ["gun", "hand_l", "hand_r", "cell"]
static var _lib: AnimationLibrary
static var _looked := false
static var _tracks := {}

static func have() -> bool:
	if not _looked: _looked = true; if ResourceLoader.exists(FILE): _lib = load(FILE)
	return _lib != null
static func length(n: String) -> float: return _lib.get_animation(n).length
## {gun, hand_l, hand_r, cell: where they are, bend: {finger bone: turn}}
static func at(n: String, t: float, fingers := true) -> Dictionary:
	var a := _lib.get_animation(n)
	if not _tracks.has(n):
		var T := {"bend": {}}
		for i in a.get_track_count():
			var s := String(a.track_get_path(i).get_concatenated_subnames())
			if s in PARTS: if not T.has(s): T[s] = [0, 0]
			if s in PARTS: T[s][0 if a.track_get_type(i) == Animation.TYPE_POSITION_3D else 1] = i
			else: T.bend[s] = i
		_tracks[n] = T
	var o := {"bend": {}}; var T: Dictionary = _tracks[n]; t = clampf(t, 0, a.length)
	for s in PARTS: if T.has(s): o[s] = Transform3D(Basis(a.rotation_track_interpolate(T[s][1], t)), a.position_track_interpolate(T[s][0], t))
	if fingers: for s in T.bend: o.bend[s] = a.rotation_track_interpolate(T.bend[s], t)
	return o
