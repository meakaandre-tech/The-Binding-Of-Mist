class_name Bag extends RefCounted
## What you carry: guns, loose parts, and which gun is in your hands.
const ROOM := 60                # loose parts
const GUNS := 12
const PART_DROP := .45          # how often a skeleton drops a part
const FILE := "user://gear.json"
var guns: Array = [Guns.first()]
var parts: Array = []
var using := 0
var saving := false
var r := RandomNumberGenerator.new()
func _init(): r.randomize()
func gun() -> Dictionary: return guns[using]
func save(): if saving: var f := FileAccess.open(FILE, FileAccess.WRITE); if f: f.store_string(JSON.stringify({"guns": guns, "parts": parts, "using": using, "v": 5}))
func load_save():
	if not FileAccess.file_exists(FILE): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(FILE)); if not d is Dictionary: return
	var g := []; var q := []; var used := 0; var old := int(d.get("v", 0)) < 5 # barrels used to come with a foregrip
	for x in d.get("guns", []): # guns and parts that no longer exist fall away
		if not x is Dictionary or not x.get("p") is Dictionary: continue
		var p := {}; for s in x.p: var c := Guns.clean(x.p[s]); if not c.is_empty() and c.s == s: p[s] = c
		if not p.has("Chamber"): continue
		if old and p.has("Barrel"): p.Foregrip = Guns.part("Foregrip", p.Barrel.g, p.Barrel.q)
		if p.has("Foregrip") and not p.has("Barrel"): q.append(p.Foregrip); p.erase("Foregrip")
		if is_same(x, d.guns[clampi(int(d.get("using", 0)), 0, d.guns.size() - 1)]): used = g.size()
		g.append({"n": str(x.get("n", "Gun")).left(40), "p": p})
	for x in d.get("parts", []):
		var c := Guns.clean(x); if c.is_empty(): continue
		q.append(c); if old and c.s == "Barrel": q.append(Guns.part("Foregrip", c.g, c.q))
	parts = q.slice(0, ROOM); if g.is_empty(): return
	guns = g.slice(0, GUNS); using = mini(used, guns.size() - 1)
func add_part(p: Dictionary) -> bool:
	if parts.size() >= ROOM: return false
	parts.append(p); save(); return true
func add_gun(g: Dictionary) -> bool:
	if guns.size() >= GUNS: return false
	guns.append(g); save(); return true
## Put a loose part on a gun. What it replaces goes in the bag. Says what's wrong, or nothing.
func fit(g: Dictionary, p: Dictionary) -> String:
	if not p in parts: return "That part is gone"
	if p.s == "Foregrip" and not g.p.has("Barrel"): return "A foregrip sits on a barrel. Put one on first"
	_take(p); var old: Dictionary = g.p.get(p.s, {}); g.p[p.s] = p; if not old.is_empty(): parts.append(old)
	save(); return ""
func _take(p: Dictionary): for i in parts.size(): if is_same(parts[i], p): parts.remove_at(i); return
func take_off(g: Dictionary, slot: String) -> String:
	if slot == "Chamber": return "A gun can't do without its core. Swap it for another"
	if not g.p.has(slot): return ""
	parts.append(g.p[slot]); g.p.erase(slot); if slot == "Barrel" and g.p.has("Foregrip"): parts.append(g.p.Foregrip); g.p.erase("Foregrip") # it has nothing left to sit on
	save(); return ""
## Old gear breaks down into its parts.
func apart(i: int) -> String:
	if guns.size() < 2: return "Keep at least one gun"
	var g: Dictionary = guns[i]; if parts.size() + g.p.size() > ROOM: return "Your bag is too full for all its parts"
	for s in g.p: parts.append(g.p[s])
	guns.remove_at(i); if using > i or using >= guns.size(): using = maxi(0, using - 1)
	save(); return ""
func drop(p: Dictionary): _take(p); save()
## What a fallen skeleton leaves you. camp: the last one of a camp always leaves a whole gun.
func loot(camp: bool) -> String:
	if camp: var g := Guns.random_gun(r, .10); return "Found a gun: %s" % g.n if add_gun(g) else ("Found parts of a gun" if add_part(g.p.Chamber) else "Your bag is full")
	if r.randf() < PART_DROP: var p := Guns.random_part(r); return "Found: " + Guns.part_name(p) if add_part(p) else "Your bag is full"
	return ""
