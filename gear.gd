class_name Gear
## The sword and the gun you carry, from the weapon packs, and how a hand holds them.
const BLADE := "Great_Sword"
const BLADE_SIZE := .84
const MUZZLE := Vector3(0, .078, -.437) # in the gun's own space
const SIGHT := Vector3(0, .160, -.02)

static func sword(world, view := false) -> Node3D:
	var n := Node3D.new(); n.name = "Sword"; var i := MeshInstance3D.new(); i.mesh = Arsenal.mesh(BLADE); i.scale = Vector3.ONE * BLADE_SIZE; n.add_child(i); _paint(n, world.view_mats.weapon if view else world.mats.weapon, view); return n
static func gun(world, view := false) -> Node3D:
	var n := Node3D.new(); n.name = "GunHeld"; var m: Node3D = load("res://models/gun.glb").instantiate(); m.name = "Model"; n.add_child(m)
	_paint(n, world.view_mats.gun if view else world.mats.gun, view); return n
static func _paint(n: Node, m: Material, view: bool):
	for i in n.find_children("*", "MeshInstance3D", true, false):
		i.material_override = m; if view: i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.extra_cull_margin = 16
## Grips it: the handle lies across the palm, tip past the thumb and edge past the knuckles.
static func hold(sk: Skeleton3D, n: Node3D, bone: String, deep := .030) -> BoneAttachment3D:
	var b := BoneAttachment3D.new(); b.bone_name = bone; sk.add_child(b); b.add_child(n); n.transform = grip(sk, bone, deep); return b
static func grip(sk: Skeleton3D, bone: String, deep := .030) -> Transform3D:
	var s := 1.0 if bone.ends_with("_l") else -1.0; var r := sk.get_bone_global_rest(sk.find_bone(bone)); return r.affine_inverse() * Transform3D(Basis(Vector3(s, 0, 0), Vector3(0, 0, 1), Vector3(0, -s, 0)), r.origin + Vector3(s * .082, -deep, 0))
## Every bone of a body at one moment of a library move.
static func fk(sk: Skeleton3D, clip: String, t: float) -> Array:
	var a := Avatar.moves().get_animation(clip); var P := []
	for b in sk.get_bone_count():
		var L := sk.get_bone_rest(b); var n := NodePath("Skeleton3D:" + sk.get_bone_name(b)); var r := a.find_track(n, Animation.TYPE_ROTATION_3D); if r >= 0: L.basis = Basis(a.rotation_track_interpolate(r, t)).scaled_local(L.basis.get_scale())
		var p := a.find_track(n, Animation.TYPE_POSITION_3D); if p >= 0: L.origin = a.position_track_interpolate(p, t)
		var up := sk.get_bone_parent(b); P.append(L if up < 0 else P[up] * L)
	return P
## Turn the gun in the hand so that it points dead ahead in the library's aiming pose.
static func level(sk: Skeleton3D, n: Node3D):
	var h: Transform3D = fk(sk, "Pistol_Aim_Neutral", 0.0)[sk.find_bone("hand_r")]; var m: Node3D = n.get_child(0); m.transform = Transform3D(); n.transform = Transform3D(h.basis.orthonormalized().inverse() * Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), n.transform.origin)
