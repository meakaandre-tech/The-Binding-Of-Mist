class_name Bones
## Poses a goblin-shaped skeleton. Angles are written in the creature's own space: X right, Y up, -Z forward.
const REST := {"y": 0.0, "lean": -.14, "twist": 0.0, "head": .10, "nod": 0.0, "ls": .20, "lo": .62, "le": .55, "rs": .30, "ro": .62, "re": .80, "tl": .28, "tr": .28, "kl": .50, "kr": .50, "club": 62.0, "ear": 0.0, "sq": 1.0}
var skel: Skeleton3D
var p := {}                     # the pose being shown, eased towards the one asked for
var _bone := {}
var _rest := {}
var _loc := {}
func _init(s: Skeleton3D):
	skel = s
	for b in skel.get_bone_count(): var nm := skel.get_bone_name(b).replace("_", "."); _bone[nm] = b; _rest[nm] = skel.get_bone_global_rest(b).basis.orthonormalized(); _loc[nm] = skel.get_bone_rest(b).basis.orthonormalized()
static func rx(a: float) -> Basis: return Basis(Vector3.RIGHT, a)
func turn(b: String, R: Basis): skel.set_bone_pose_rotation(_bone[b], (_loc[b] * _rest[b].inverse() * R * _rest[b]).get_rotation_quaternion())
func ease_to(w: Dictionary, k: float): for q in w: p[q] = lerpf(p.get(q, w[q]), w[q], k)
func grip() -> Vector3: return skel.get_bone_global_pose(_bone["grip.R"]).origin
func apply():
	var P := p; skel.position.y = P.y
	turn("hips", rx(P.lean * .35) * Basis(Vector3.UP, P.twist * .3)); turn("chest", rx(P.lean * .65) * Basis(Vector3.UP, P.twist * .7)); turn("head", Basis(Vector3.UP, -P.twist * .8) * rx(P.head - P.lean * .45))
	for e in [["L", 1.0], ["R", -1.0]]: turn("ear." + e[0], Basis(Vector3.BACK, -e[1] * P.ear * .7) * Basis(Vector3.UP, e[1] * minf(P.ear, 0) * .9))
	for e in [["L", 1.0, P.ls, P.lo, P.le], ["R", -1.0, P.rs, P.ro, P.re]]: var out := Basis(Vector3.BACK, e[1] * e[3]); turn("uarm." + e[0], rx(e[2]) * out); turn("farm." + e[0], out.inverse() * rx(e[4]) * out)
	for e in [["L", P.tl, P.kl], ["R", P.tr, P.kr]]: turn("thigh." + e[0], rx(e[1] - P.lean * .35)); turn("shin." + e[0], rx(-e[2])); turn("foot." + e[0], rx(e[2] - e[1]))
## Something long held in the right hand, pointing at this angle: 0 forward, 90 up.
func hold(deg: float, side := .12) -> Transform3D:
	var a := deg_to_rad(deg); var y := Vector3(side, sin(a), -cos(a)).normalized(); var x := y.cross(Vector3(0, -cos(a), -sin(a))).normalized(); return Transform3D(Basis(x, y, x.cross(y)), grip())
