class_name Arms extends Node3D
## What you see of yourself in first person: your own character's arms, moved by the same animations everyone else sees.
## They hang off the camera, so they are always in view. The rest of your body stands in the world, see own_body in avatar.gd.

const BASES := ["Sword_Guard", "Pistol_Aim_Neutral", "Sprint_Loop", "ClimbUp_1m"]
var world
var sk: Skeleton3D
var mesh: MeshInstance3D
var sword: Node3D
var gun: Node3D
var mag: Node3D
var eye := Vector3.ZERO
var tree: AnimationTree
var _bt: AnimationNodeBlendTree
var _model: Node3D
var _base := ""
var _clip := ""
var _when := 0.0
var _full := 0.0               # 1 while a move is played over the way you stand
var ease_: Ease
var reach: Reach
var hold: Hold

func setup(w, look: int, parts := Gear.PARTS):
	world = w; for c in get_children(): c.free()
	_model = Avatar.body(look); add_child(_model); _model.rotation.y = PI; sk = _model.find_children("*", "Skeleton3D", true, false)[0]; sk.name = "Skeleton3D"; mesh = _model.find_children("*", "MeshInstance3D", true, false)[0]
	var M := Avatar.dress(world, look, true); mesh.mesh = Avatar.part(mesh.mesh, sk, "arms"); mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mesh.extra_cull_margin = 16
	for i in mesh.mesh.get_surface_count(): mesh.set_surface_override_material(i, M[mesh.mesh.surface_get_material(i).resource_name])
	var h := sk.get_bone_global_rest(sk.find_bone("Head")).origin; eye = Vector3(0, h.y + .09, h.z + .09) # the face looks towards +Z until it is turned round
	sword = Gear.sword(world, true); gun = Gear.gun(world, true, parts); Gear.hold(sk, sword, "hand_r"); ease_ = Ease.new(); sk.add_child(ease_); reach = Reach.new(); reach.setup(sk, eye); sk.add_child(reach)
	hold = Hold.new(); hold.free = .20; hold.setup(sk, gun, look); mag = gun.find_child("Magazine", true, false); var h0: Transform3D = Gear.fk(sk, "Pistol_Aim_Neutral", 0.0)[sk.find_bone("hand_r")]; reach.shift = _stance(gun); reach.sight = Reach.view(h0.basis.orthonormalized() * (hold.lv * (gun.get_meta("eye") as Vector3))); _tree()

## Every gun sits a little differently: pistols are held out in front, and a bulky back end goes lower and further aside.
static func _stance(g: Node3D) -> Vector3:
	var at: Dictionary = g.get_meta("at"); var back: float = (at.get("Grip", Vector3.ZERO) as Vector3).z - .02; var top := 0.0; var wide := 0.0
	for i in g.get_children():
		if i.name in ["Sight", "Magazine", "StockMag", "Grip"] or (i.name as String).begins_with("Fitting"): continue
		var b: AABB = i.transform * i.mesh.get_aabb(); if b.end.z > back: top = maxf(top, b.end.y); wide = maxf(wide, b.end.x)
	return Vector3(clampf((wide - .042) * 1.3, 0, .05), -clampf((top - .04) * 1.5, 0, .09), 0) + (Vector3.ZERO if at.has("Stock") else Vector3(-.015, .01, .17))

func _tree():
	var par := sk.get_parent(); var ap := AnimationPlayer.new(); par.add_child(ap); ap.add_animation_library("", Avatar.moves()); ap.root_node = ap.get_path_to(par); _bt = AnimationNodeBlendTree.new(); var bt := _bt
	var clip := func(k: String, n: String): var a := AnimationNodeAnimation.new(); a.animation = n; bt.add_node(k, a)
	var tr := AnimationNodeTransition.new(); tr.xfade_time = 0.0; tr.input_count = BASES.size(); bt.add_node("base", tr); for i in BASES.size(): tr.set_input_name(i, BASES[i]); tr.set_input_reset(i, BASES[i] == "ClimbUp_1m"); clip.call("b" + BASES[i], BASES[i]); bt.connect_node("base", i, "b" + BASES[i])
	bt.add_node("pace", AnimationNodeTimeScale.new()); bt.connect_node("pace", 0, "base"); clip.call("act", "Sword_Guard"); bt.add_node("seek", AnimationNodeTimeSeek.new()); bt.connect_node("seek", 0, "act")
	bt.add_node("full", AnimationNodeBlend2.new()); bt.connect_node("full", 0, "pace"); bt.connect_node("full", 1, "seek"); bt.connect_node("output", 0, "full")
	tree = AnimationTree.new(); tree.tree_root = bt; par.add_child(tree); tree.anim_player = tree.get_path_to(ap); tree.root_node = tree.get_path_to(par); tree.active = DisplayServer.get_name() != "headless"; _base = ""; _clip = ""; _full = 0

const SEATED := .86               # when the new magazine is home, in the reload animation's own seconds
## The old magazine drops out, the left hand fetches a new one and pushes it home, then goes back to its hold. Less than 0: not reloading
func reload(t: float):
	hold.left_at = {}; if mag == null: return
	var seat: Vector3 = gun.get_meta("at").Magazine; mag.visible = not (t > .40 and t < .44); mag.position = seat; mag.rotation = Vector3.ZERO
	if t < 0 or hold.mag_hold.is_empty() or hold.left_hold.is_empty(): return
	var up: Vector3 = hold.mag_hold.slide; var low := -up * .36 + Vector3(-.10, -.04, .06); var out := low
	if t >= .44: out = low.lerp(-up * .17, smoothstep(.44, .68, t)) if t < .68 else -up * .17 * (1 - pow(clampf((t - .68) / (SEATED - .68), 0, 1), 1.6))
	if t > .07 and t <= .40: var u := t - .07; mag.position = seat - up * (.35 * u + 6.0 * u * u); mag.rotation.x = u * 1.5
	elif t >= .44: mag.position = seat + out
	var there: Transform3D = hold.mag_hold.at; there.origin += out; var here: Transform3D = hold.left_hold.at; var bend: Dictionary = hold.mag_hold.bend; var flat := smoothstep(.70, .82, t) # the fingers open so the palm can push
	var go := smoothstep(.04, .36, t) if t < SEATED else 1 - smoothstep(.96, 1.26, t); var mix := {}
	for b in bend: mix[b] = (hold.left_hold.bend[b] as Quaternion).slerp((bend[b] as Quaternion).slerp(sk.get_bone_rest(b).basis.get_rotation_quaternion(), flat), go)
	var x := here.orthonormalized().interpolate_with(there.orthonormalized(), go); x.origin += Vector3(-.05, -.05, 0) * sin(PI * go) * (1.0 if go < 1 else 0.0) # swing round the grip, not through it
	hold.left_at = {"at": x, "bend": mix}

func base(n: String, pace := 1.0):
	if n != _base: ease_.cut(.24); _base = n; tree.set("parameters/base/transition_request", n)
	tree.set("parameters/pace/scale", pace)
## Show one moment of a move, or nothing to go back to how you were standing. blend: seconds to flow into it.
func act(n: String, t: float, blend := .2):
	if n != _clip or n != "" and t < _when - .05: ease_.cut(blend); (_bt.get_node("act") as AnimationNodeAnimation).animation = n if n != "" else _clip; _clip = n
	_when = t; _full = 1.0 if n != "" else 0.0; tree.set("parameters/full/blend_amount", _full); if n != "": tree.set("parameters/seek/seek_request", t)
## Put the eye of the model at a place next to the camera.
func place(off: Vector3, rot := Vector3.ZERO): _model.transform = Transform3D(Basis.from_euler(rot * PI / 180), off) * Transform3D(Basis(Vector3.UP, PI), Vector3(eye.x, -eye.y, eye.z))
## Where a point of the arms' own space really is, once the narrower lens they are drawn with is undone.
func seen(p: Vector3) -> Vector3:
	var c: Camera3D = world.player.cam; var q := c.global_transform.affine_inverse() * p; var k := Avatar.LENS * tan(deg_to_rad(c.fov * .5)); return c.global_transform * Vector3(q.x * k, q.y * k, q.z)

## The animations are made to be seen from outside, where a guard is held down by the hip. This brings the hands up to where your eyes can see them:
## each hand keeps its own path and grip from the animation, the path is moved into view, and the arm is bent to follow it.
class Reach extends SkeletonModifier3D:
	const SWORD := {"r": Vector3(.25, -.25, .46), "l": Vector3(-.30, -.36, .36), "k": Vector3(.62, .42, .55), "joined": 0.0}
	const GUN := {"r": Vector3(.135, -.205, .19), "l": Vector3.ZERO, "k": Vector3.ONE, "joined": 1.0}
	const RUN := {"r": Vector3(.25, -.22, .44), "l": Vector3(-.25, -.24, .44), "k": Vector3(.7, .8, .9), "joined": 0.0}
	var eye := Vector3.ZERO
	var refs := {}                 # where each hand is at the calm point of a move, seen from the eyes
	var now := {"r": SWORD.r, "l": SWORD.l, "k": SWORD.k, "joined": 0.0, "rr": Vector3.ZERO, "rl": Vector3.ZERO, "sh": Vector3.ZERO}
	var ids := {}
	var chest := 0
	var chest0 := Transform3D()
	var len_ := []
	var aim := 0.0                 # 1 brings the sight up to your eye
	var move := 1.0                # how much of the animation's own hand movement is used
	var load_ := 0.0               # 1 while reloading, which happens a little further in
	var sight := Vector3.ZERO      # from the hand to the sight
	var shift := Vector3.ZERO      # how this gun differs from the usual place
	static func view(v: Vector3) -> Vector3: return Vector3(-v.x, v.y, v.z) # right, up, forward
	func setup(sk: Skeleton3D, e: Vector3):
		eye = e; chest = sk.find_bone("spine_03"); chest0 = sk.get_bone_global_rest(chest)
		for s in ["r", "l"]: ids[s] = [sk.find_bone("upperarm_" + s), sk.find_bone("lowerarm_" + s), sk.find_bone("hand_" + s)]
		var o := func(i: int) -> Vector3: return sk.get_bone_global_rest(ids.r[i]).origin
		len_ = [o.call(0).distance_to(o.call(1)), o.call(1).distance_to(o.call(2))]
		for q in [["sword", "Sword_Guard", 0.0], ["gun", "Pistol_Aim_Neutral", 0.0], ["run", "Sprint_Loop", .20]]:
			var P := Gear.fk(sk, q[1], q[2]); var shift: Vector3 = chest0.origin - P[chest].origin; refs[q[0]] = [view(P[ids.r[2]].origin + shift - eye), view(P[ids.l[2]].origin + shift - eye)]
		var sr: Array = refs.run; var m: Vector3 = Vector3(.5, .5, .5) * (sr[0] + Vector3(-sr[1].x, sr[1].y, sr[1].z)); refs.run = [m, Vector3(-m.x, m.y, m.z)]; use("sword", 1.0)
	func use(kind: String, f: float): # glide over to another way of holding the arms
		var K: Dictionary = {"sword": SWORD, "gun": GUN, "run": RUN}[kind]; var L: Vector3 = K.l if K.joined < .5 else K.r + refs[kind][1] - refs[kind][0]
		for q in [["r", K.r], ["l", L], ["k", K.k], ["rr", refs[kind][0]], ["rl", refs[kind][1]], ["sh", shift if kind == "gun" else Vector3.ZERO]]: now[q[0]] = (now[q[0]] as Vector3).lerp(q[1], f)
	func _process_modification_with_delta(_dt: float):
		var sk := get_skeleton(); if sk == null: return
		var C := sk.get_bone_global_pose(chest); var shift := chest0.origin - C.origin; var yaw := (C.basis * chest0.basis.inverse()).get_euler().y; var half := Basis(Vector3.UP, wrapf(yaw, -PI, PI) * .35); var set_ := []
		for s in ["r", "l"]:
			var side := 1.0 if s == "r" else -1.0; var U := sk.get_bone_global_pose(ids[s][0]); var F := sk.get_bone_global_pose(ids[s][1]); var H := sk.get_bone_global_pose(ids[s][2]); var v := view(H.origin + shift - eye)
			var t: Vector3 = eye + view(now[s] + now.sh * (1 - aim) + (Vector3(-sight.x, -sight.y, .13 + shift.z * .8) - GUN.r) * aim + Vector3(-.08, .0, .31) * load_ + now.k * move * (v - now["rr" if s == "r" else "rl"])); var a := eye + half * view(Vector3(.19 * side, -.27, -.02)); var d := t - a; var far: float = (len_[0] + len_[1]) * .985
			if d.length() > far: a += d.normalized() * minf(d.length() - far, .22); d = t - a; if d.length() > far: d = d.normalized() * far # lean the shoulder in first, then let the hand fall short
			var L := d.length(); var x := d / L; var pole := view(Vector3(.75 * side, -1.0, -.35)); pole = (pole - x * pole.dot(x)).normalized(); var c := clampf((len_[0] * len_[0] + L * L - len_[1] * len_[1]) / (2 * len_[0] * L), -1, 1); var el: Vector3 = a + (x * c + pole * sqrt(1 - c * c)) * len_[0]
			set_.append([ids[s], Transform3D(Basis(Quaternion((F.origin - U.origin).normalized(), (el - a).normalized())) * U.basis, a), Transform3D(Basis(Quaternion((H.origin - F.origin).normalized(), (a + d - el).normalized())) * F.basis, el), Transform3D(H.basis, a + d)])
		for q in set_: for i in 3: sk.set_bone_global_pose(q[0][i], q[1 + i])
