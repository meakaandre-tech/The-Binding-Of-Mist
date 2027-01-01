class_name Guns
## Guns are built from parts, and every part brings numbers with it. This is the place to tune them.
## A part is {"s": slot, "g": the gun it was made for, "q": quality 0-4, "r": how lucky this one is}. A gun is {"n": name, "p": {slot: part}}.
const SLOTS := ["Chamber", "Barrel", "Grip", "Stock", "Magazine", "Sight"]
const TITLE := {"Chamber": "Core", "Barrel": "Barrel", "Grip": "Grip", "Stock": "Stock", "Magazine": "Magazine", "Sight": "Sight"}
const QUALITY := ["Rusty", "Sturdy", "Fine", "Masterwork", "Mythic"]
const TINT := [Color(.62, .58, .56), Color(.36, .70, .38), Color(.26, .56, .90), Color(.66, .36, .88), Color(.96, .56, .16)]
const KIND := {"rifle": "Rifle", "pistol": "Pistol", "shotgun": "Shotgun", "sniper": "Sniper", "smg": "SMG", "flamethrower": "Scorcher"}
# what each family is like. Core: damage, shots a second, bullet size, pellets, spread. Then the others: numbers they set, and weight in kg
const CORE := {"smg": [21.0, 12.5, .9, 1, 1.15, 1.5], "rifle": [33.0, 8.2, 1.8, 1, .95, 2.1], "pistol": [54.0, 4.6, 2.6, 1, 1.0, .9], "shotgun": [15.0, 1.7, 4.5, 8, 3.6, 2.2], "sniper": [140.0, 1.35, 4.8, 1, 1.5, 2.6], "flamethrower": [9.0, 15.0, .6, 2, 4.2, 2.4]}
const BARREL := {"smg": [34.0, 1.10, .5], "rifle": [52.0, .85, .8], "pistol": [27.0, 1.05, .3], "shotgun": [24.0, 1.15, .7], "sniper": [80.0, .55, 1.1], "flamethrower": [19.0, 1.35, .7]} # range, spread, kg
const GRIP := {"smg": [1.06, .30], "rifle": [1.0, .35], "pistol": [1.16, .25], "shotgun": [.95, .35], "sniper": [.90, .40], "flamethrower": [.92, .40]} # speed of reloading and swapping, kg
const STOCK := {"smg": [34.0, 1.0, .4], "rifle": [44.0, 1.18, .7], "pistol": [28.0, .95, .3], "shotgun": [58.0, 1.15, .9], "sniper": [46.0, 1.35, 1.0], "flamethrower": [50.0, 1.05, .8]} # melee damage, steadiness, kg
const MAG := {"smg": [34.0, 1.45, .4], "rifle": [42.0, 1.75, .6], "pistol": [26.0, 1.15, .25], "shotgun": [32.0, 1.9, .5], "sniper": [30.0, 2.0, .5], "flamethrower": [54.0, 2.4, 1.1]} # space for bullets, seconds to reload, kg
const SIGHT := {"smg": [.72, 1.0, .1], "rifle": [.62, .85, .2], "pistol": [.76, 1.0, .1], "shotgun": [.76, 1.0, .1], "sniper": [.36, .5, .4], "flamethrower": [.78, 1.0, .1]} # zoom, spread while aiming, kg
# the gun you start with, exactly as it always was
const FIRST := {"Chamber": [34.0, 8.0, 1.8, 1, 1.0, 1.5], "Barrel": [44.0, 1.0, .6], "Grip": [1.0, .3], "Stock": [36.0, 1.0, .4], "Magazine": [36.0, 1.5, .3], "Sight": [.72, 1.0, .1]}
const MOST_RANGE := 110.0
const FUSED := ["rifle_4", "rifle_5", "rifle_7", "pistol_1", "pistol_2", "pistol_3", "pistol_4", "pistol_6", "sniper_1"] # core and barrel are one piece
const BARE := {"best": 18.0, "steady": .78, "quick": 1.14} # without a stock: weak in a scuffle and jumpy, but light and fast
static var _has: Dictionary     # which parts exist, by slot

static func family(g: String) -> String: return g.get_slice("_", 0)
static func pool(slot: String) -> Array:
	if _has.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://models/gun_parts.json")); for s in SLOTS: _has[s] = []
		for g in d: for s in SLOTS: if d[g].parts.has(s) and not (s == "Stock" and g in ["shotgun_1", "rifle_5"]): _has[s].append(g) # one is a grip as well, the other a shield as tall as the gun
	return _has[slot]
static func part(slot: String, g: String, q := 0, luck := 0.0) -> Dictionary: return {"s": slot, "g": g, "q": q, "r": luck}
static func first() -> Dictionary:
	var p := {}; for s in SLOTS: p[s] = part(s, "smg_6")
	return {"n": "Old Faithful", "p": p}
## How much better than plain this part is: quality counts most, luck a little.
static func lift(p: Dictionary) -> float: return 1.0 + .07 * p.q + p.r
static func _base(p: Dictionary) -> Array: return FIRST[p.s] if p.g == "smg_6" else {"Chamber": CORE, "Barrel": BARREL, "Grip": GRIP, "Stock": STOCK, "Magazine": MAG, "Sight": SIGHT}[p.s][family(p.g)]
## Two parts of one family still differ a bit, always the same way.
static func _own(p: Dictionary, i: int) -> float: return 1.0 if p.g == "smg_6" else 1.0 + .10 * (((p.g + p.s + str(i)).hash() % 1000) / 500.0 - 1.0)
## Everything the parts add up to.
static func stats(gun: Dictionary) -> Dictionary:
	var P: Dictionary = gun.p; var c: Dictionary = P.Chamber; var C := _base(c); var k := lift(c); var fused: bool = c.g in FUSED; var b: Dictionary = c if fused or not P.has("Barrel") else P.Barrel; var B: Array = BARREL[family(c.g)] if b == c else _base(b); var o := {}
	o.damage = C[0] * _own(c, 0) * k; o.rate = C[1] * _own(c, 1) * (1 + (k - 1) * .35); o.size = C[2]; o.pellets = int(C[3]); var kg: float = C[5] + B[2]
	o.range = minf(B[0] * _own(b, 0) * lift(b), MOST_RANGE - 8); o.spread = C[4] * B[1] * _own(b, 1) / lift(b)
	var G := _base(P.Grip) if P.has("Grip") else [.9, .2]; var quick: float = G[0] * (_own(P.Grip, 0) * lift(P.Grip) if P.has("Grip") else 1.0); kg += G[1]
	if P.has("Stock"): var S := _base(P.Stock); o.melee = S[0] * _own(P.Stock, 0) * lift(P.Stock); o.steady = S[1] * lift(P.Stock); kg += S[2]
	else: o.melee = BARE.best; o.steady = BARE.steady; quick *= BARE.quick
	var M := _base(P.Magazine) if P.has("Magazine") else [18.0, 2.2, .1]; var room: float = M[0] * (_own(P.Magazine, 0) * lift(P.Magazine) if P.has("Magazine") else 1.0); kg += M[2]
	o.mag = clampi(roundi(room / o.size), 1, 120); o.reload = clampf(M[1] * (_own(P.Magazine, 1) if P.has("Magazine") else 1.0) / quick, .7, 3.2); o.swap = quick
	var Z := _base(P.Sight) if P.has("Sight") else [.84, 1.35, 0.0]; o.zoom = Z[0]; o.aimed = Z[1] / (lift(P.Sight) if P.has("Sight") else 1.0); kg += Z[2]
	o.weight = kg; o.dps = o.damage * o.pellets * o.rate; o.kind = KIND[family(c.g)] if c.g != "smg_6" else "SMG"; return o
## The average quality, for its colour and name.
static func grade(gun: Dictionary) -> int:
	var t := 0.0
	for s in gun.p: t += gun.p[s].q * (2.0 if s == "Chamber" else 1.0)
	return clampi(roundi(t / (gun.p.size() + 1)), 0, 4)
## Which model each slot shows. A foregrip always comes with its barrel.
static func look(gun: Dictionary) -> Dictionary:
	var o := {}; for s in gun.p: o[s] = gun.p[s].g
	if o.get("Barrel", "") in ["rifle_2", "smg_2", "smg_3", "smg_6"]: o.Foregrip = o.Barrel
	return o
## Only real parts in real places, for looks that come in from other computers.
static func clean_look(d) -> Dictionary:
	var o := {}; if not d is Dictionary: return Gear.PARTS
	for s in SLOTS: if d.get(s) is String and d[s] in pool(s): o[s] = d[s]
	if not o.has("Chamber"): return Gear.PARTS
	if o.Chamber in FUSED: o.erase("Barrel")
	if o.get("Barrel", "") in ["rifle_2", "smg_2", "smg_3", "smg_6"]: o.Foregrip = o.Barrel
	return o

## The furthest a gun that looks like this could possibly shoot, for the server to check claims against.
static func reach(d: Dictionary) -> float:
	var g := {"p": {}}
	for s in d: if s in SLOTS: g.p[s] = part(s, d[s], 4, .1)
	return stats(g).range

# ---- random ones
static func roll_quality(r: RandomNumberGenerator, luck := 0.0) -> int:
	var x := r.randf() - luck; return 0 if x > .60 else 1 if x > .30 else 2 if x > .12 else 3 if x > .035 else 4
static func random_part(r: RandomNumberGenerator, slot := "", kind := "", q := -1) -> Dictionary:
	if slot == "": slot = SLOTS[r.randi() % SLOTS.size()]
	var from := pool(slot).filter(func(g): return kind == "" or family(g) == kind); if from.is_empty(): from = pool(slot)
	return part(slot, from[r.randi() % from.size()], roll_quality(r) if q < 0 else q, snappedf(r.randf_range(-.04, .06), .01))
static func random_gun(r: RandomNumberGenerator, luck := 0.0) -> Dictionary:
	var x := r.randf(); var kind := "smg" if x < .30 else "rifle" if x < .55 else "pistol" if x < .72 else "shotgun" if x < .85 else "sniper" if x < .95 else "flamethrower"; var q := roll_quality(r, luck); var p := {}
	for s in SLOTS:
		if s == "Barrel" and p.Chamber.g in FUSED or s == "Stock" and r.randf() < (.55 if kind == "pistol" else .08) or s == "Sight" and r.randf() < .22: continue
		p[s] = random_part(r, s, kind if s == "Chamber" or r.randf() < .55 else "", clampi(q + [0, 0, 0, -1, 1][r.randi() % 5], 0, 4))
	var g := {"n": "", "p": p}; g.n = title(r, g); return g
static func title(r: RandomNumberGenerator, g: Dictionary) -> String:
	var a: Array = [["Leaky", "Crooked", "Borrowed", "Rattling", "Dented"], ["Honest", "Oily", "Copper", "Plain", "Stubborn"], ["Humming", "Polished", "Quick", "Bright", "Whistling"], ["Thundering", "Gilded", "Merciless", "Royal", "Silver"], ["Mistborn", "Titan's", "Undying", "Star-forged", "Last"]][grade(g)]
	var b: Array = {"smg": ["Hornet", "Sprinkler", "Typewriter", "Rattler", "Magpie"], "rifle": ["Marcher", "Argument", "Farmhand", "Ranger", "Verdict"], "pistol": ["Kettle", "Handshake", "Sparrow", "Snapper", "Button"], "shotgun": ["Door Knocker", "Broom", "Boiler", "Bellows", "Barn Owl"], "sniper": ["Whisper", "Long Letter", "Needle", "Horizon", "Heron"], "flamethrower": ["Stove", "Dragon", "Furnace", "Candle", "Sunburn"]}[family(g.p.Chamber.g)]
	return "%s %s" % [a[r.randi() % a.size()], b[r.randi() % b.size()]]
static func part_name(p: Dictionary) -> String: return "%s %s %s" % [QUALITY[p.q], KIND[family(p.g)], (TITLE[p.s] as String).to_lower()]
## A saved or received part that makes sense, or nothing.
static func clean(p) -> Dictionary:
	if not p is Dictionary or not p.get("s") in SLOTS or not p.get("g") in pool(p.s): return {}
	return part(p.s, p.g, clampi(int(p.get("q", 0)), 0, 4), clampf(float(p.get("r", 0)), -.1, .1))
