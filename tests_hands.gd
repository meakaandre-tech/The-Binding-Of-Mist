extends Node
## Dev only: writes down where the skin of both hands is, seen from the gun, all the way through loading. art/touch.py then works out
## whether a finger goes into the gun or the other hand, and how far each wrist bends.
## Run: godot --fixed-fps 60 --windowed --path . -- testhands out=/some/file.json     (needs a window), then: python art/touch.py /some/file.json
## Both guns on both bodies in both views, unless you add "core", "rifle", "male", "female", "inside" or "outside".
var t
var world
var out := "/tmp/hands.json"

func run():
	var args := OS.get_cmdline_user_args(); for a in args: if a.begins_with("out="): out = a.substr(4)
	var W: Weapons = world.weapons; var all := []; world.hud.pause(false); for c in world.camps: c.queue_free()
	world.camps = []; var o: Vector3 = Vector3(0, 300.05, 30); var b := BoxShape3D.new(); b.size = Vector3(60, 1, 60); world.body(b, Transform3D(Basis(), Vector3(0, 299.5, 30)))
	for full in [false, true]: for girl in [false, true]: for outside in [false, true]:
		if "core" in args and full or "rifle" in args and not full or "male" in args and girl or "female" in args and not girl or "inside" in args and outside or "outside" in args and not outside: continue
		t.wear(full, girl); world.view.toggle(outside); await t.at(o); W.reload_t = 0; W.ammo = W.st.mag; await t.sec(1.0)
		var r := {"who": "%s %s %s" % ["rifle" if full else "core", "female" if girl else "male", "outside" if outside else "inside"], "gun": _gun(), "hands": {}, "times": []}
		for s in ["l", "r"]: r.hands[s] = _pick(s)
		_note(r, "ready"); t.dn("aim"); await t.sec(.7); _note(r, "aiming"); t.up("aim"); await t.sec(.6)
		t.dn("attack")
		for i in 12:
			await get_tree().process_frame; _note(r, "shooting")
		t.up("attack")
		for i in 12:
			await get_tree().process_frame; _note(r, "letting go of the trigger")
		await t.sprint()
		for i in 70:
			await get_tree().process_frame; if i % 3 == 0: _note(r, "sprinting" if i > 30 else "into a sprint")
		t.clear()
		for i in 40:
			await get_tree().process_frame; if i % 2 == 0: _note(r, "out of a sprint")
		await t.at(o); await t.sec(.5)
		W.ammo = 0; await t.sec(.3); W.reload(); var n := Guns.cell_time(W.load_n); var end := 0
		while end < 20: # a third of a second more, for the hand to settle
			await get_tree().process_frame; if W.reload_t <= 0: end += 1
			_note(r, "%.3f" % (W.loading() if W.reload_t > 0 else n + end / 60.0))
		for s in ["l", "r"]: r.hands[s].erase("v")
		r.load = [Guns.CELL_START, Guns.CELL_EACH, 3, Guns.CELL_IN, n]; all.append(r)
	var f := FileAccess.open(out, FileAccess.WRITE); f.store_string(JSON.stringify(all)); f.close(); print("Saved to ", out); get_tree().quit()

## The gun without its cells, as triangles.
func _gun() -> Array:
	var a := []
	for i in world.own._gun.get_children():
		if i is MeshInstance3D and not "Cell" in i.name and not "Light" in i.name and i.name != "Trigger":
			for v in (i as MeshInstance3D).mesh.get_faces(): v += i.position; a.append_array([snappedf(v.x, .00001), snappedf(v.y, .00001), snappedf(v.z, .00001)])
	return a
## Which corners of the body's skin belong to this hand.
func _pick(s: String) -> Dictionary:
	var m: MeshInstance3D = world.own._mesh; var sk: Skeleton3D = world.own._sk; var v := []; var new_ := {}; var tris := []; var names := []
	for f in m.mesh.get_surface_count():
		var A := m.mesh.surface_get_arrays(f); var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var B = A[Mesh.ARRAY_BONES]; var w = A[Mesh.ARRAY_WEIGHTS]; if B == null: continue
		var n: int = B.size() / V.size(); new_.clear()
		for i in V.size():
			var top := 0; for k in n: if w[i * n + k] > w[i * n + top]: top = k
			var nm: String = m.skin.get_bind_name(B[i * n + top]) if m.skin.get_bind_name(B[i * n + top]) != "" else sk.get_bone_name(m.skin.get_bind_bone(B[i * n + top]))
			if not nm.ends_with("_" + s) or not nm.get_slice("_", 0) in ["hand", "thumb", "index", "middle", "ring", "pinky"]: continue
			new_[i] = v.size(); names.append(nm.get_slice("_", 0)); var q := []
			for k in n: if w[i * n + k] > .001: q.append([B[i * n + k], w[i * n + k]])
			v.append([V[i], q])
		var I = A[Mesh.ARRAY_INDEX]
		for i in range(0, I.size(), 3): if new_.has(I[i]) and new_.has(I[i + 1]) and new_.has(I[i + 2]): tris.append_array([new_[I[i]], new_[I[i + 1]], new_[I[i + 2]]])
	return {"v": v, "tris": tris, "part": names}
func _note(r: Dictionary, when: String):
	var m: MeshInstance3D = world.own._mesh; var sk: Skeleton3D = world.own._sk; var q: Puppet = world.own.puppet; var to: Transform3D = world.own._gun.global_transform.affine_inverse() * sk.global_transform; var M := []
	for i in m.skin.get_bind_count(): var b := sk.find_bone(m.skin.get_bind_name(i)) if m.skin.get_bind_name(i) != "" else m.skin.get_bind_bone(i); M.append(to * sk.get_bone_global_pose(b) * m.skin.get_bind_pose(i))
	var trig: Node3D = world.own._gun.get_node_or_null("Trigger"); var T := []
	if trig: for v in (trig as MeshInstance3D).mesh.get_faces(): v = trig.transform * v; T.append_array([v.x, v.y, v.z])
	var o := {"t": when, "trigger": T, "slid": [q._slide.l.x, q._slide.l.y, q._slide.r.x, q._slide.r.y]}
	for s in ["l", "r"]:
		var a := []
		for v in r.hands[s].v:
			var p := Vector3.ZERO
			for k in v[1]: p += (M[k[0]] as Transform3D) * (v[0] as Vector3) * (k[1] as float)
			a.append_array([snappedf(p.x, .00001), snappedf(p.y, .00001), snappedf(p.z, .00001)])
		var w := q.wrist(s); o[s] = a; o["wrist_" + s] = [w.x, w.y, w.z]
	r.times.append(o)
