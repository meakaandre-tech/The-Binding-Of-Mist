class_name Gear
## The sword and the gun you carry, from the weapon packs, and how a hand holds them.
const BLADE := "Great_Sword"
const BLADE_SIZE := .84
## The gun you carry, part by part. Each part can come from any gun in models/gun_parts.json
const PARTS := {"Chamber": "smg_6", "Barrel": "smg_6", "Grip": "smg_6", "Stock": "smg_6", "Sight": "smg_6", "Foregrip": "smg_6"}
static var _joins: Dictionary   # where parts meet, the muzzle and the middle of the sight, from art/gun_parts.py
static var _holds: Dictionary   # where hands go on each part and how the fingers bend, from art/holds.py
static var _fit: Dictionary     # where every part sits on every core, from art/gun_fit.py
static var _mags: Dictionary    # the magazine inside every handle, from art/gun_mags.py
static var _mesh := {}
const CELL := "spark_Cell"
const STEEL := Vector2(0.965, 0.675)   # a dark patch of the guns' palette
static func v3(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])

static func sword(world, view := false) -> Node3D:
	var n := Node3D.new(); n.name = "Sword"; var i := MeshInstance3D.new(); i.mesh = Arsenal.mesh(BLADE); i.scale = Vector3.ONE * BLADE_SIZE; n.add_child(i); _paint(n, world.view_mats.weapon if view else world.mats.weapon, view); return n
static func gun(world, view := false, parts := PARTS) -> Node3D:
	if _mesh.is_empty():
		_joins = JSON.parse_string(FileAccess.get_file_as_string("res://models/gun_parts.json")); _holds = JSON.parse_string(FileAccess.get_file_as_string("res://models/gun_holds.json")); _fit = JSON.parse_string(FileAccess.get_file_as_string("res://models/gun_fit.json")); _mags = JSON.parse_string(FileAccess.get_file_as_string("res://models/gun_mags.json"))
		var own: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://models/spark_guns.json")); for g in own: _joins[g] = own[g].merged({"joins": {}}); _holds[g] = own[g].holds # our own guns
		for file in ["gun_parts", "gun_mags", "spark_guns"]:
			var s: Node = load("res://models/%s.glb" % file).instantiate(); for i in s.find_children("*", "MeshInstance3D", true, false): _mesh[String(i.name)] = i.mesh
			s.free()
	if Guns.spark(parts.Chamber): return _spark(world, view, parts)
	var n := Node3D.new(); n.name = "GunHeld"; var at := {"Chamber": Vector3.ZERO}; var seats: Dictionary = _fit.fit[parts.Chamber]
	for k in ["Chamber", "Barrel", "Grip", "Stock", "Sight", "Foregrip"]:
		if not parts.has(k): continue
		var from: String = parts[k]; var i := MeshInstance3D.new(); i.name = k; i.set_meta("g", from); i.mesh = _mesh["%s_%s" % [from, k]]; n.add_child(i)
		if k == "Foregrip": var own: Dictionary = _joins[from].joins; at[k] = (at.Barrel if at.has("Barrel") else Vector3.ZERO) + v3(own.Foregrip) - v3(own.Barrel) # it hangs under the barrel it was made for
		elif k != "Chamber":
			var q: Array = seats[k][from]; at[k] = v3(q)
			if from != parts.Chamber: var c := MeshInstance3D.new(); c.name = "Fitting" + k; c.mesh = _fitting(Vector3(q[6], q[7], q[8])); n.add_child(c); c.position = Vector3(q[3], q[4], q[5]) # the collar, rail or well that joins them
		i.position = at[k]
		if k == "Grip" or k == "Stock" and _mesh.has("StockMag_" + from): # the magazine built into it
			var m := MeshInstance3D.new(); m.name = "Magazine" if k == "Grip" else "StockMag"; m.mesh = _mesh[("Mag_" if k == "Grip" else "StockMag_") + from]; n.add_child(m); m.position = at[k]
			if k == "Grip": at.Magazine = at.Grip
			elif at.has("Grip"): # keep it clear of the hand: further back along the stock, or out of its side if there's no room
				var u: Array = _mags.stocks[from]; var need: float = .045 - (at.Stock.z + u[0] - at.Grip.z - _mags.handles[parts.Grip].rear)
				if need > 0 and need <= u[1]: m.position.z += need
				elif need > 0: m.transform = Transform3D(Basis(Vector3(0, 0, 1), PI / 2) * Basis.from_scale(Vector3(1, .62, 1)), at.Stock + Vector3(u[3], u[4], 0)) * Transform3D(Basis(), Vector3(0, -u[2], 0))
	if Guns.mode_of(parts.Chamber) == "bow": _bow(n, at)
	var tip: String = "Barrel" if at.has("Barrel") else "Chamber"; n.set_meta("at", at); n.set_meta("parts", parts); n.set_meta("muzzle", at[tip] + v3(_joins[parts[tip]].muzzle))
	n.set_meta("eye", at.Sight + v3(_joins[parts.Sight].eye) if at.has("Sight") else Vector3(0, (_mesh["%s_Chamber" % parts.Chamber] as Mesh).get_aabb().end.y + .02, 0)); _paint(n, world.view_mats.gun if view else world.mats.gun, view); if n.has_node("FittingArrow"): n.get_node("FittingArrow").material_override = world.view_mats.weapon if view else world.mats.weapon
	return n
## One of our own guns. All its parts are modelled in the same place, so they only have to be put together. Every cell in it is a thing of its own.
static func _spark(world, view: bool, parts: Dictionary) -> Node3D:
	var n := Node3D.new(); n.name = "GunHeld"; var at := {}; var J: Dictionary = _joins[parts.Chamber]; var put := func(name_: String, m: String, where: Vector3): var i := MeshInstance3D.new(); i.name = name_; i.mesh = _mesh[m]; n.add_child(i); i.position = where
	for k in ["Chamber", "Barrel", "Stock", "Sight", "Foregrip"]: if parts.has(k): put.call(k, "%s_%s" % [parts[k], k], Vector3.ZERO); n.get_node(k).set_meta("g", parts[k]); at[k] = Vector3.ZERO
	at.Grip = Vector3(0, -.023, .095); var seats: Array = J.seats.map(func(a): return v3(a)); n.set_meta("seats", seats) # Grip: the top of the handle
	for i in seats.size(): put.call("Cell%d" % i, CELL, seats[i]); put.call("Light%d" % i, "spark_Light", Vector3(0, J.light, seats[i].z))
	put.call("CellHand", CELL, seats[0]); n.get_node("CellHand").visible = false
	n.set_meta("at", at); n.set_meta("parts", parts); n.set_meta("muzzle", v3(_joins[parts.Barrel].muzzle if parts.has("Barrel") else J.tip)); n.set_meta("eye", v3(_joins[parts.Sight].eye) if parts.has("Sight") else Vector3(0, (_mesh["%s_Chamber" % parts.Chamber] as Mesh).get_aabb().end.y + .02, 0))
	var from: Dictionary = world.view_mats if view else world.mats
	for i in n.get_children():
		for s in i.mesh.get_surface_count(): i.set_surface_override_material(s, from["spark_" + i.mesh.surface_get_material(s).resource_name])
		if view: i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.extra_cull_margin = 16
	n.set_meta("dead", from.spark_dead); n.set_meta("glow", from.spark_glow); return n
## Shows how much is left: full cells glow, and a spent one is dark. full: how many cells, 1.5 is one and a half
static func cells(n: Node3D, full: float):
	for i in (n.get_meta("seats") as Array).size():
		var on := full > i; var c: MeshInstance3D = n.get_node("Cell%d" % i); n.get_node("Light%d" % i).visible = on
		for s in c.mesh.get_surface_count(): if c.mesh.surface_get_material(s).resource_name == "glow": c.set_surface_override_material(s, n.get_meta("glow") if on else n.get_meta("dead"))
const TIP := Vector3(.265, .0, .085) # the end of a limb, from where they meet
const PALE := Vector2(0.025, 0.415)
## Limbs, a string and the arrow in the barrel, for the bow core.
static func _bow(n: Node3D, at: Dictionary):
	var z := (_mesh["%s_Chamber" % "sniper_3"] as Mesh).get_aabb().position.z + .035; var o := Vector3(0, -.004, z); n.set_meta("bow", o)
	for s in [-1.0, 1.0]: var l := MeshInstance3D.new(); l.name = "FittingLimb" + ("R" if s > 0 else "L"); l.mesh = _tint(Kit.tube(Kit.curve([o, o + Vector3(.11 * s, 0, -.012), o + Vector3(.205 * s, 0, .030), o + Vector3(TIP.x * s, TIP.y, TIP.z)], 14), [.021, .021, .020, .020, .019, .018, .017, .016, .015, .014, .013, .012, .011, .010, .008], 8), STEEL); n.add_child(l)
	for s in ["FittingString0", "FittingString1"]: var q := MeshInstance3D.new(); q.name = s; q.mesh = _tint(Kit.cyl(.0032, 1.0, .001, 6), PALE); n.add_child(q)
	var a := MeshInstance3D.new(); a.name = "FittingArrow"; a.mesh = Arsenal.mesh("Piercing_Arrow"); n.add_child(a); n.set_meta("front", (at.Barrel + v3(_joins[n.get_node("Barrel").get_meta("g")].muzzle)).z if at.has("Barrel") else z); draw(n, 0.0, true)
## Pulls the string back. u: 0 at rest, 1 fully drawn
static func draw(n: Node3D, u: float, arrow: bool):
	if not n.has_meta("bow"): return
	var o: Vector3 = n.get_meta("bow"); var mid := o + Vector3(0, 0, TIP.z + .20 * u)
	for i in 2: var a := o + Vector3(TIP.x * (1 if i == 1 else -1), TIP.y, TIP.z); var L := mid - a; (n.get_node("FittingString%d" % i) as Node3D).transform = Transform3D(Kit.X(Vector3.ZERO, L).basis.scaled_local(Vector3(1, L.length(), 1)), (a + mid) * .5)
	var w: MeshInstance3D = n.get_node("FittingArrow"); w.visible = arrow; var b := w.mesh.get_aabb(); w.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0, n.get_meta("front") - .13 + .10 * u + b.end.y))
static func _tint(src: Mesh, uv_: Vector2) -> Mesh:
	var a := src.surface_get_arrays(0); var uv := PackedVector2Array(); uv.resize(a[Mesh.ARRAY_VERTEX].size()); uv.fill(uv_); a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_COLOR] = null; a[Mesh.ARRAY_TEX_UV2] = null; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
## A small block of dark steel with bevelled edges, painted from the same palette as the guns.
static func _fitting(s: Vector3) -> Mesh:
	var src := Kit.rbox(s, minf(.003, s[s.min_axis_index()] * .3)).surface_get_arrays(0); var a := []; a.resize(Mesh.ARRAY_MAX); for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]: a[k] = src[k]
	var uv := PackedVector2Array(); uv.resize(src[Mesh.ARRAY_VERTEX].size()); uv.fill(STEEL); a[Mesh.ARRAY_TEX_UV] = uv; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
## A hold of this gun: "right" is the trigger hand, "left" the other one, "magazine" the hand that brings a new magazine.
## at: the hand bone in the gun's space. bend: how every finger joint turns
static func hold_of(n: Node3D, sk: Skeleton3D, which: String, look: int) -> Dictionary:
	var parts: Dictionary = n.get_meta("parts"); var at: Dictionary = n.get_meta("at"); var from: String = {"right": parts.get("Grip", parts.get("Stock", parts.Chamber)), "left": parts.get("Foregrip", parts.get("Barrel", parts.Chamber)), "magazine": _mags.handles[parts.Grip].from if parts.has("Grip") else parts.Chamber if Guns.spark(parts.Chamber) else ""}[which]
	if which == "left": # the first part that has a place for this hand and is really on the gun
		for k in ["Foregrip", "Barrel", "Chamber", "Grip"]: if parts.has(k) and _holds[parts[k]].has("left") and parts.get(_holds[parts[k]].left.part, "") == parts[k]: from = parts[k]; break
	if which == "left" and Guns.spark(parts.Chamber) and not parts.has("Foregrip"): which = "both"; from = parts.Chamber # nothing in front to hold on to
	if from == "" or not _holds[from].has(which): return {}
	var H: Dictionary = _holds[from][which]; var h: Dictionary = H["female" if look % 2 == 1 else "male"]; var s := "_r" if which == "right" else "_l"; var hand := sk.find_bone("hand" + s); var q := func(a: Array) -> Basis: return Basis(Quaternion(a[0], a[1], a[2], a[3]).normalized())
	var low := 0.0; var jc: Dictionary = _joins[parts.Chamber].joins; if H.part == "Grip" and jc.has("Grip") and _joins[parts.Grip].joins.has("Grip"): low = clampf((_joins[parts.Grip].joins.Grip[1] - jc.Grip[1]) * .85, 0, .045) # this core hangs lower over the grip than its own did, so the hand goes down too
	var into := Transform3D(); var slide := v3(_holds[from].get("slide", [0, 1, 0]))
	if which == "magazine" and parts.has("Grip"): var m: Dictionary = _mags.handles[parts.Grip]; into = Transform3D(Basis(Vector3.RIGHT, m.turn), v3(m.at)); if m.slide != null: slide = v3(m.slide) # it sits in this handle the way gun_mags.py put it there
	var out := {"at": Transform3D(Basis(), at.get(H.part, Vector3.ZERO) - Vector3(0, low, 0)) * into * Transform3D(q.call(h.turn) * sk.get_bone_global_rest(hand).basis, v3(h.at)), "bend": {}, "slide": slide}; var R := {hand: sk.get_bone_global_rest(hand).basis}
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
