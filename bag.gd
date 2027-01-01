class_name Bag extends RefCounted
## What you carry: guns, loose parts, and which gun is in your hands.
const ROOM := 60                # loose parts
const GUNS := 12
const PART_DROP := .45          # how often a skeleton drops a part
const SPARK_DROP := .5          # how many of those are for our own guns, the ones that run on spark
const FILE := "user://gear.json"
var guns: Array = [Guns.first()]
var parts: Array = []
var using := 0
var saving := false
var r := RandomNumberGenerator.new()
func _init(): r.randomize()
func gun() -> Dictionary: return guns[using]
func save(): if saving: var f := FileAccess.open(FILE, FileAccess.WRITE); if f: f.store_string(JSON.stringify({"guns": guns, "parts": parts, "using": using, "v": 3}))
func load_save():
	if not FileAccess.file_exists(FILE): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(FILE)); if not d is Dictionary: return
	var g := []; var q := []
	for x in d.get("guns", []):
		if not x is Dictionary or not x.get("p") is Dictionary: continue
		var p := {}; for s in x.p: var c := Guns.clean(x.p[s]); if not c.is_empty() and c.s == s: p[s] = c
		if x.p.has("Magazine") and p.has("Grip"): var c := Guns.clean(x.p.Magazine); if not c.is_empty() and c.q > p.Grip.q: p.Grip = Guns.part("Grip", p.Grip.g, c.q, p.Grip.r, c.x) # the better of the two lives on
		if p.has("Chamber") and (p.has("Grip") or Guns.spark(p.Chamber.g)) and (p.has("Barrel") or p.Chamber.g in Guns.FUSED or Guns.spark(p.Chamber.g)): 
			var n := str(x.get("n", "Gun")).left(40); g.append({"n": n if int(d.get("v", 1)) > 1 or n == "Old Faithful" else Guns.title(r, {"p": p}), "p": p})
	for x in d.get("parts", []): var c := Guns.clean(x); if not c.is_empty(): q.append(c)
	if g.is_empty(): return
	if int(d.get("v", 1)) < 3: g.push_front(Guns.first()); d.using = 0 # from before our own guns: here is one, already in your hands
	guns = g.slice(0, GUNS + 1); parts = q.slice(0, ROOM); using = clampi(int(d.get("using", 0)), 0, guns.size() - 1)
func add_part(p: Dictionary) -> bool:
	if parts.size() >= ROOM: return false
	parts.append(p); save(); return true
func add_gun(g: Dictionary) -> bool:
	if guns.size() >= GUNS: return false
	guns.append(g); save(); return true
## Put a loose part on a gun. What it replaces goes in the bag. Says what's wrong, or nothing.
func fit(g: Dictionary, p: Dictionary) -> String:
	if not p in parts: return "That part is gone"
	if Guns.spark(p.g) != Guns.spark(g.p.Chamber.g): return "Those connectors don't fit together"
	var fused: bool = g.p.Chamber.g in Guns.FUSED; var extra := {}
	if p.s == "Barrel" and fused: return "This core has its barrel built in. Change the core first"
	if p.s == "Chamber" and not p.g in Guns.FUSED and fused: # the old barrel goes with the old core, so another one is needed
		for q in parts: if q.s == "Barrel" and not Guns.spark(q.g) and (extra.is_empty() or Guns.lift(q) > Guns.lift(extra)): extra = q
		if extra.is_empty(): return "This core needs a barrel, and you have none to spare"
	_take(p); var old: Dictionary = g.p.get(p.s, {}); g.p[p.s] = p; if not old.is_empty(): parts.append(old)
	if not extra.is_empty(): _take(extra); g.p.Barrel = extra
	if p.g in Guns.FUSED and p.s == "Chamber" and g.p.has("Barrel"): parts.append(g.p.Barrel); g.p.erase("Barrel")
	save(); return ""
func _take(p: Dictionary): for i in parts.size(): if is_same(parts[i], p): parts.remove_at(i); return
func take_off(g: Dictionary, slot: String) -> String:
	if not slot in ["Stock", "Sight"] and not (slot == "Barrel" and Guns.spark(g.p.Chamber.g)): return "A gun can't do without its %s. Swap it for another" % (Guns.TITLE[slot] as String).to_lower()
	if not g.p.has(slot): return ""
	parts.append(g.p[slot]); g.p.erase(slot); save(); return ""
## Old gear breaks down into its parts.
func apart(i: int) -> String:
	if guns.size() < 2: return "Keep at least one gun"
	var g: Dictionary = guns[i]; if Guns.spark(g.p.Chamber.g): return "You can't take this one apart yet"
	if parts.size() + g.p.size() > ROOM: return "Your bag is too full for all its parts"
	for s in g.p: parts.append(g.p[s])
	guns.remove_at(i); if using > i or using >= guns.size(): using = maxi(0, using - 1)
	save(); return ""
func drop(p: Dictionary): _take(p); save()
## What a fallen skeleton leaves you. camp: the last one of a camp always leaves a whole gun.
func loot(camp: bool) -> String:
	if camp: var g := Guns.random_gun(r, .10); return "Found a gun: %s" % g.n if add_gun(g) else ("Found parts of a gun" if add_part(g.p.Chamber) else "Your bag is full")
	if r.randf() < PART_DROP: var p := Guns.random_spark(r) if r.randf() < SPARK_DROP else Guns.random_part(r); return "Found: " + Guns.part_name(p) if add_part(p) else "Your bag is full"
	return ""
