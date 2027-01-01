class_name Gear
## The sword and the gun you carry, and how a hand holds them.
const BLADE := "Great_Sword"
const BLADE_SIZE := .84
## The gun you carry, part by part, if nobody says otherwise
const PARTS := {"Chamber": "mist_rifle"}
static var _joins: Dictionary   # every gun's muzzle, sight, cells and holds, from art/spark_guns.py
static var _mesh := {}
const CELL := "spark_Cell"
static func v3(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])

static func sword(world, view := false) -> Node3D:
	var n := Node3D.new(); n.name = "Sword"; var i := MeshInstance3D.new(); i.mesh = Arsenal.mesh(BLADE); i.scale = Vector3.ONE * BLADE_SIZE; n.add_child(i); _paint(n, world.view_mats.weapon if view else world.mats.weapon, view); return n
## A gun. All its parts are modelled in the same place, so they only have to be put together. Every cell in it is a thing of its own.
static func gun(world, view := false, parts := PARTS) -> Node3D:
	if _mesh.is_empty():
		_joins = JSON.parse_string(FileAccess.get_file_as_string("res://models/spark_guns.json")); var s: Node = load("res://models/spark_guns.glb").instantiate(); for i in s.find_children("*", "MeshInstance3D", true, false): _mesh[String(i.name)] = i.mesh
		s.free()
	var n := Node3D.new(); n.name = "GunHeld"; var at := {}; var J: Dictionary = _joins[parts.Chamber]; var put := func(name_: String, m: String, where: Vector3): var i := MeshInstance3D.new(); i.name = name_; i.mesh = _mesh[m]; n.add_child(i); i.position = where
	for k in ["Chamber", "Barrel", "Stock", "Sight", "Foregrip"]: if parts.has(k): put.call(k, "%s_%s" % [parts[k], k], Vector3.ZERO); n.get_node(k).set_meta("g", parts[k]); at[k] = Vector3.ZERO
	if J.has("trigger"): put.call("Trigger", "%s_Trigger" % parts.Chamber, Vector3.ZERO); n.get_node("Trigger").set_meta("g", parts.Chamber); pull(n, 0, 0)
	at.Grip = Vector3(0, -.023, .095); var seats: Array = J.seats.map(func(a): return v3(a)); n.set_meta("seats", seats) # Grip: the top of the handle
	for i in seats.size(): put.call("Cell%d" % i, CELL, seats[i]); put.call("Light%d" % i, "spark_Light", Vector3(0, J.light, seats[i].z))
	put.call("CellHand", CELL, seats[0]); n.get_node("CellHand").visible = false
	n.set_meta("at", at); n.set_meta("parts", parts); n.set_meta("muzzle", v3(_joins[parts.Barrel].muzzle if parts.has("Barrel") else J.tip)); n.set_meta("eye", v3(_joins[parts.Sight].eye) if parts.has("Sight") else Vector3(0, (_mesh["%s_Chamber" % parts.Chamber] as Mesh).get_aabb().end.y + .02, 0))
	var from: Dictionary = world.view_mats if view else world.mats
	for i in n.get_children():
		for s in i.mesh.get_surface_count(): i.set_surface_override_material(s, from["spark_" + i.mesh.surface_get_material(s).resource_name])
		if view: i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.extra_cull_margin = 16
	n.set_meta("handle", [v3(J.handle.way).normalized(), v3(J.handle.mid)])
	if parts.has("Foregrip"): n.set_meta("foregrip", [v3(_joins[parts.Foregrip].foregrip.way).normalized(), v3(_joins[parts.Foregrip].foregrip.mid)])
	elif parts.has("Barrel"): n.set_meta("foregrip", [Vector3(0, 0, 1), Vector3.ZERO]) # the hand under the barrel can only turn round it
	n.set_meta("dead", from.spark_dead); n.set_meta("glow", from.spark_glow); return n
## Turns the trigger. on: a finger rests on it. pulled: all the way back
static func pull(n: Node3D, on: float, pulled: float):
	var i: Node3D = n.get_node_or_null("Trigger"); if i == null: return
	var J: Dictionary = _joins[(n.get_meta("parts", {"Chamber": i.get_meta("g")}) as Dictionary).Chamber].trigger; var p := v3(J.pivot); var b := Basis(Vector3.RIGHT, -deg_to_rad(lerpf(J.turn[0] * on, J.turn[1], pulled))); i.transform = Transform3D(b, p - b * p)
static func mesh_of(g: String, s: String) -> Mesh: return _mesh["%s_%s" % [g, s]]
## Shows how much is left: full cells glow, and a spent one is dark. full: how many cells, 1.5 is one and a half
static func cells(n: Node3D, full: float):
	for i in (n.get_meta("seats") as Array).size():
		var on := full > i; var c: MeshInstance3D = n.get_node("Cell%d" % i); n.get_node("Light%d" % i).visible = on
		for s in c.mesh.get_surface_count(): if c.mesh.surface_get_material(s).resource_name == "glow": c.set_surface_override_material(s, n.get_meta("glow") if on else n.get_meta("dead"))
## A hold of this gun: "right" is the trigger hand, "left" the other one, "magazine" the hand that brings a new cell.
## at: the hand bone in the gun's space. bend: how every finger joint turns
static func hold_of(n: Node3D, sk: Skeleton3D, which: String, look: int) -> Dictionary:
	var parts: Dictionary = n.get_meta("parts"); var from: String = parts.Chamber
	if which == "left" and parts.has("Foregrip"): from = parts.Foregrip
	elif which == "left" and parts.has("Barrel"): from = parts.Barrel; which = "under"
	elif which == "left": which = "both" # nothing in front to hold on to, so this hand goes round the other
	var h: Dictionary = _joins[from].holds[which]["female" if look % 2 == 1 else "male"]; var s := "_r" if which == "right" else "_l"; var hand := sk.find_bone("hand" + s); var q := func(a: Array) -> Basis: return Basis(Quaternion(a[0], a[1], a[2], a[3]).normalized())
	var out := {"at": Transform3D(q.call(h.turn) * sk.get_bone_global_rest(hand).basis, v3(h.at)), "bend": {}}; var R := {hand: sk.get_bone_global_rest(hand).basis}
	var sets := {"": h.fingers}; if which == "right" and _joins[from].has("trigger"): var t: Dictionary = _joins[from].trigger["female" if look % 2 == 1 else "male"]; sets = {"": (h.fingers as Dictionary).merged(t.on, true), "side": t.side, "on": t.on, "pull": t.pull} # the trigger finger: along the gun, on the trigger, and pulling it
	for k in sets: if k != "": out[k] = {}
	for k in sets: for f in ["index", "middle", "ring", "pinky", "thumb"]:
		if not sets[k].has(f + "1"): continue
		for i in [1, 2, 3]: var b := sk.find_bone("%s_0%d%s" % [f, i, s]); R[b] = (q.call(sets[k][f + str(i)]) as Basis) * sk.get_bone_global_rest(b).basis; var up := sk.get_bone_parent(b); var P: Basis = R.get(up, sk.get_bone_global_rest(up).basis); (out.bend if k == "" else out[k])[b] = (P.inverse() * R[b]).get_rotation_quaternion()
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
