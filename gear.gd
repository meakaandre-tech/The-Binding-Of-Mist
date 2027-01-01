class_name Gear
## The sword and the gun you carry, from the weapon packs, and how a hand holds them.
const BLADE := "Great_Sword"
const BLADE_SIZE := .84
## The gun you carry, part by part. Each part can come from any gun in models/gun_parts.json
const PARTS := {"Chamber": "smg_6", "Barrel": "smg_6", "Grip": "smg_6", "Stock": "smg_6", "Magazine": "smg_6", "Sight": "smg_6", "Foregrip": "smg_6"}
static var _joins: Dictionary   # where parts meet, the muzzle and the middle of the sight, from art/gun_parts.py
static var _holds: Dictionary   # where hands go on each part and how the fingers bend, from art/holds.py
static var _mesh := {}
static func v3(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])

static func sword(world, view := false) -> Node3D:
	var n := Node3D.new(); n.name = "Sword"; var i := MeshInstance3D.new(); i.mesh = Arsenal.mesh(BLADE); i.scale = Vector3.ONE * BLADE_SIZE; n.add_child(i); _paint(n, world.view_mats.weapon if view else world.mats.weapon, view); return n
static func gun(world, view := false, parts := PARTS) -> Node3D:
	if _mesh.is_empty():
		_joins = JSON.parse_string(FileAccess.get_file_as_string("res://models/gun_parts.json")); _holds = JSON.parse_string(FileAccess.get_file_as_string("res://models/gun_holds.json"))
		var s: Node = load("res://models/gun_parts.glb").instantiate(); for i in s.find_children("*", "MeshInstance3D", true, false): _mesh[String(i.name)] = i.mesh
		s.free()
	var n := Node3D.new(); n.name = "GunHeld"; var at := {"Chamber": Vector3.ZERO}; var J: Dictionary = _joins[parts.Chamber].joins
	for k in ["Chamber", "Barrel", "Grip", "Stock", "Magazine", "Sight", "Foregrip"]:
		if not parts.has(k): continue
		var own: Dictionary = _joins[parts[k]].joins
		if k == "Foregrip" and at.has("Barrel"): at[k] = at.Barrel + v3(own.Foregrip) - v3(own.Barrel) # it hangs under the barrel it was made for
		elif k != "Chamber": at[k] = v3(J[k]) if J.has(k) else _seat(parts.Chamber, k, v3(own[k]))
		var i := MeshInstance3D.new(); i.name = k; i.mesh = _mesh["%s_%s" % [parts[k], k]]; n.add_child(i); i.position = at[k]
	var tip: String = "Barrel" if at.has("Barrel") else "Chamber"; n.set_meta("at", at); n.set_meta("parts", parts); n.set_meta("muzzle", at[tip] + v3(_joins[parts[tip]].muzzle))
	n.set_meta("eye", at.Sight + v3(_joins[parts.Sight].eye) if at.has("Sight") else Vector3(0, (_mesh["%s_Chamber" % parts.Chamber] as Mesh).get_aabb().end.y + .02, 0)); _paint(n, world.view_mats.gun if view else world.mats.gun, view); return n
## Where a part goes on a core that was never made for one: against the matching side of it.
static func _seat(core: String, k: String, own: Vector3) -> Vector3:
	var b: AABB = (_mesh["%s_Chamber" % core] as Mesh).get_aabb(); var c := b.get_center()
	match k:
		"Stock": return Vector3(0, own.y, b.end.z - .01)
		"Sight": return Vector3(0, b.end.y - .004, clampf(own.z, b.position.z + .05, b.end.z - .05))
		"Grip": return Vector3(0, -.03, clampf(c.z + .05, b.position.z, b.end.z - .03))
		"Magazine": return Vector3(0, -.035, c.z - .05)
	return own
## A hold of this gun: "right" is the trigger hand, "left" the other one, "magazine" the hand that brings a new magazine.
## at: the hand bone in the gun's space. bend: how every finger joint turns
static func hold_of(n: Node3D, sk: Skeleton3D, which: String, look: int) -> Dictionary:
	var parts: Dictionary = n.get_meta("parts"); var at: Dictionary = n.get_meta("at"); var from: String = {"right": parts.get("Grip", parts.get("Stock", parts.Chamber)), "left": parts.get("Foregrip", parts.get("Barrel", parts.Chamber)), "magazine": parts.get("Magazine", "")}[which]
	if which == "left": # the first part that has a place for this hand and is really on the gun
		for k in ["Foregrip", "Barrel", "Chamber", "Grip"]: if parts.has(k) and _holds[parts[k]].has("left") and parts.get(_holds[parts[k]].left.part, "") == parts[k]: from = parts[k]; break
	if from == "" or not _holds[from].has(which): return {}
	var H: Dictionary = _holds[from][which]; var h: Dictionary = H["female" if look % 2 == 1 else "male"]; var s := "_r" if which == "right" else "_l"; var hand := sk.find_bone("hand" + s); var q := func(a: Array) -> Basis: return Basis(Quaternion(a[0], a[1], a[2], a[3]).normalized())
	var low := 0.0; var jc: Dictionary = _joins[parts.Chamber].joins; if H.part == "Grip" and jc.has("Grip") and _joins[parts.Grip].joins.has("Grip"): low = clampf((_joins[parts.Grip].joins.Grip[1] - jc.Grip[1]) * .85, 0, .045) # this core hangs lower over the grip than its own did, so the hand goes down too
	var out := {"at": Transform3D(q.call(h.turn) * sk.get_bone_global_rest(hand).basis, at.get(H.part, Vector3.ZERO) + v3(h.at) - Vector3(0, low, 0)), "bend": {}, "slide": v3(_holds[from].get("slide", [0, 1, 0]))}; var R := {hand: sk.get_bone_global_rest(hand).basis}
	for f in ["index", "middle", "ring", "pinky", "thumb"]:
		for i in [1, 2, 3]: var b := sk.find_bone("%s_0%d%s" % [f, i, s]); R[b] = (q.call(h.fingers[f + str(i)]) as Basis) * sk.get_bone_global_rest(b).basis; var up := sk.get_bone_parent(b); var P: Basis = R.get(up, sk.get_bone_global_rest(up).basis); out.bend[b] = (P.inverse() * R[b]).get_rotation_quaternion()
	return out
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
## Where a gun is, seen from the trigger hand of the library's moves: dead level in the aiming pose, handle in the palm.
static func level(sk: Skeleton3D, n: Node3D) -> Transform3D:
	var h: Transform3D = fk(sk, "Pistol_Aim_Neutral", 0.0)[sk.find_bone("hand_r")]; var b := h.basis.orthonormalized().inverse() * Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)); var at: Dictionary = n.get_meta("at"); return Transform3D(b, grip(sk, "hand_r").origin - b * ((at.get("Grip", Vector3(0, -.03, .05)) as Vector3) + Vector3(0, -.055, 0)))
