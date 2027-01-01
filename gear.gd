class_name Gear
## The sword and the gun you carry, from the weapon packs, and how a hand holds them.
const BLADE := "Great_Sword"
const BLADE_SIZE := .84
## The gun you carry, part by part. Each part can come from any gun in models/gun_parts.json
const PARTS := {"Chamber": "smg_6", "Barrel": "smg_6", "Grip": "smg_6", "Stock": "smg_6", "Magazine": "smg_6", "Sight": "smg_6", "Foregrip": "smg_6"}
static var _joins: Dictionary   # where parts meet, the muzzle and the middle of the sight, from art/gun_parts.py
static var _holds: Dictionary   # where hands go on each part and how the fingers bend, from art/holds.py
static var _fit: Dictionary     # where every part sits on every core, from art/gun_fit.py
static var _mesh := {}
const STEEL := Vector2(0.965, 0.675)   # a dark patch of the guns' palette
static func v3(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])

static func sword(world, view := false) -> Node3D:
	var n := Node3D.new(); n.name = "Sword"; var i := MeshInstance3D.new(); i.mesh = Arsenal.mesh(BLADE); i.scale = Vector3.ONE * BLADE_SIZE; n.add_child(i); _paint(n, world.view_mats.weapon if view else world.mats.weapon, view); return n
static func gun(world, view := false, parts := PARTS) -> Node3D:
	if _mesh.is_empty():
		_joins = JSON.parse_string(FileAccess.get_file_as_string("res://models/gun_parts.json")); _holds = JSON.parse_string(FileAccess.get_file_as_string("res://models/gun_holds.json")); _fit = JSON.parse_string(FileAccess.get_file_as_string("res://models/gun_fit.json"))
		var s: Node = load("res://models/gun_parts.glb").instantiate(); for i in s.find_children("*", "MeshInstance3D", true, false): _mesh[String(i.name)] = i.mesh
		s.free()
	var n := Node3D.new(); n.name = "GunHeld"; var at := {"Chamber": Vector3.ZERO}; var seats: Dictionary = _fit.fit[parts.Chamber]
	for k in ["Chamber", "Barrel", "Grip", "Stock", "Magazine", "Sight", "Foregrip"]:
		if not parts.has(k): continue
		var from: String = parts[k]; var i := MeshInstance3D.new(); i.name = k; i.mesh = _mesh["%s_%s" % [from, k]]; n.add_child(i)
		if k == "Foregrip": var own: Dictionary = _joins[from].joins; at[k] = (at.Barrel if at.has("Barrel") else Vector3.ZERO) + v3(own.Foregrip) - v3(own.Barrel) # it hangs under the barrel it was made for
		elif k == "Magazine" and parts.Chamber in _fit.in_grip and parts.has("Grip") and not (from == parts.Chamber and parts.Grip == from): # up through the bottom of the handle, slimmed down to fit inside
			var f: Array = _fit.feet[parts.Grip]; var m: Array = _fit.mags[from]; i.scale = Vector3(minf(1, f[3] * .86 / m[3]), 1, minf(1, f[5] * .8 / m[5])); var g: Vector3 = at.Grip; at[k] = Vector3(0, g.y + f[1] + .03 - m[1] - m[4] * .5, g.z + f[2] - m[2] * i.scale.z)
		elif k == "Magazine" and _fit.wells.has(parts.Chamber) and from != parts.Chamber: # into a core with a deep well of its own, so it shows out of the bottom
			var f: Array = _fit.wells[parts.Chamber]; var m: Array = _fit.mags[from]; i.scale = Vector3(minf(1, f[2] * .86 / m[3]), 1, minf(1, f[3] * .8 / m[5])); at[k] = Vector3(0, f[0] - maxf(minf(.055, m[4] * .5), m[4] - f[4] + .01) - m[1] + m[4] * .5, f[1] - m[2] * i.scale.z)
		elif k != "Chamber":
			var q: Array = seats[k][from]; at[k] = v3(q)
			if from != parts.Chamber: var c := MeshInstance3D.new(); c.name = "Fitting" + k; c.mesh = _fitting(Vector3(q[6], q[7], q[8])); n.add_child(c); c.position = Vector3(q[3], q[4], q[5]) # the collar, rail or well that joins them
		i.position = at[k]
	var tip: String = "Barrel" if at.has("Barrel") else "Chamber"; n.set_meta("at", at); n.set_meta("parts", parts); n.set_meta("muzzle", at[tip] + v3(_joins[parts[tip]].muzzle))
	n.set_meta("eye", at.Sight + v3(_joins[parts.Sight].eye) if at.has("Sight") else Vector3(0, (_mesh["%s_Chamber" % parts.Chamber] as Mesh).get_aabb().end.y + .02, 0)); _paint(n, world.view_mats.gun if view else world.mats.gun, view); return n
## A small block of dark steel with bevelled edges, painted from the same palette as the guns.
static func _fitting(s: Vector3) -> Mesh:
	var src := Kit.rbox(s, minf(.003, s[s.min_axis_index()] * .3)).surface_get_arrays(0); var a := []; a.resize(Mesh.ARRAY_MAX); for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]: a[k] = src[k]
	var uv := PackedVector2Array(); uv.resize(src[Mesh.ARRAY_VERTEX].size()); uv.fill(STEEL); a[Mesh.ARRAY_TEX_UV] = uv; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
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
