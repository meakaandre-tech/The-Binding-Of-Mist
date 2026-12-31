class_name Ease extends SkeletonModifier3D
## Makes every change of animation flow. The animation itself switches at once; this remembers how the body stood the moment before and
## lets that difference melt away. It works from whatever is on screen, so a change in the middle of another change can't snap either.
var _off: Array[Quaternion] = []
var _was: Array[Quaternion] = []
var _poff := [Vector3.ZERO, Vector3.ZERO]
var _pwas := [Vector3.ZERO, Vector3.ZERO]
var _t := 9.0
var _time := .2
var _ask := false
var _lived := 0                 # until something real has been shown there is nothing to flow from
func _w() -> float: var u := clampf(_t / _time, 0, 1); return 1 - u * u * u * (u * (u * 6 - 15) + 10)
## Call this just before switching to something else.
func cut(time := .22):
	var sk := get_skeleton(); if sk == null or _lived < 3: return
	if _ask: _time = minf(_time, time); return
	var n := sk.get_bone_count(); var w := _w() if _t < _time else 0.0; if _off.size() != n: _off.resize(n); _was.resize(n); w = 0
	for i in n: _was[i] = Quaternion.IDENTITY.slerp(_off[i], w) * sk.get_bone_pose_rotation(i) if w > 0 else sk.get_bone_pose_rotation(i)
	for i in 2: _pwas[i] = sk.get_bone_pose_position(i) + _poff[i] * w
	_time = maxf(time, .001); _ask = true
func _process_modification_with_delta(dt: float):
	var sk := get_skeleton(); if sk == null: return
	_lived += 1
	if _ask:
		_ask = false; _t = 0
		for i in _was.size(): var q := _was[i] * sk.get_bone_pose_rotation(i).inverse(); _off[i] = (q if q.w >= 0 else -q).normalized()
		for i in 2: _poff[i] = _pwas[i] - sk.get_bone_pose_position(i)
	if _t >= _time: return
	_t += dt; var w := _w(); if w <= .0005: return
	for i in _off.size(): if absf(_off[i].w) < .99999: sk.set_bone_pose_rotation(i, (Quaternion.IDENTITY.slerp(_off[i], w) * sk.get_bone_pose_rotation(i)).normalized())
	for i in 2: sk.set_bone_pose_position(i, sk.get_bone_pose_position(i) + _poff[i] * w)
