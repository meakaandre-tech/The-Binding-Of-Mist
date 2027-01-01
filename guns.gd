class_name Guns
## Guns are built from parts, and every part brings numbers with it. This is the place to tune them.
## A part is {"s": slot, "g": the gun it was made for, "q": quality 0-4, "r": how lucky this one is}. A gun is {"n": name, "p": {slot: part}}.
const SLOTS := ["Chamber", "Barrel", "Grip", "Stock", "Sight"] # magazines are built into handles, and into some stocks
const TITLE := {"Chamber": "Core", "Barrel": "Barrel", "Grip": "Handle", "Stock": "Stock", "Sight": "Sight"}
const QUALITY := ["Scrap", "Tempered", "Infused", "Masterwork", "Mythic"]
const TINT := [Color(.62, .58, .56), Color(.36, .70, .38), Color(.26, .56, .90), Color(.66, .36, .88), Color(.96, .56, .16)]
const KIND := {"rifle": "Rifle", "pistol": "Pistol", "shotgun": "Shotgun", "sniper": "Sniper", "smg": "SMG", "flamethrower": "Scorcher"}
# what each family is like. Core: damage, shots a second, bullet size, pellets, spread. Then the others: numbers they set, and weight in kg
const CORE := {"smg": [21.0, 12.5, .9, 1, 1.15, 1.5], "rifle": [33.0, 8.2, 1.8, 1, .95, 2.1], "pistol": [54.0, 4.6, 2.6, 1, 1.0, .9], "shotgun": [15.0, 1.7, 4.5, 8, 3.6, 2.2], "sniper": [140.0, 1.35, 4.8, 1, 1.5, 2.6], "flamethrower": [9.0, 15.0, .6, 2, 4.2, 2.4]}
const BARREL := {"smg": [34.0, 1.10, .5], "rifle": [52.0, .85, .8], "pistol": [27.0, 1.05, .3], "shotgun": [24.0, 1.15, .7], "sniper": [80.0, .55, 1.1], "flamethrower": [19.0, 1.35, .7]} # range, spread, kg
const GRIP := {"smg": [1.06, .30], "rifle": [1.0, .35], "pistol": [1.16, .25], "shotgun": [.95, .35], "sniper": [.90, .40], "flamethrower": [.92, .40]} # speed of reloading and swapping, kg
const STOCK := {"smg": [34.0, 1.0, .4], "rifle": [44.0, 1.18, .7], "pistol": [28.0, .95, .3], "shotgun": [58.0, 1.15, .9], "sniper": [46.0, 1.35, 1.0], "flamethrower": [50.0, 1.05, .8]} # melee damage, steadiness, kg
const MAG := {"smg": [34.0, 1.45, .4], "rifle": [42.0, 1.75, .6], "pistol": [26.0, 1.15, .25], "shotgun": [32.0, 1.9, .5], "sniper": [30.0, 2.0, .5], "flamethrower": [54.0, 2.4, 1.1]} # space for bullets, seconds to reload, kg
const SIGHT := {"smg": [.72, 1.0, .1], "rifle": [.62, .85, .2], "pistol": [.76, 1.0, .1], "shotgun": [.76, 1.0, .1], "sniper": [.36, .5, .4], "flamethrower": [.78, 1.0, .1]} # zoom, spread while aiming, kg
# Our own guns, made by art/spark_guns.py. They run on spark and are loaded by hand, cell by cell. Their connectors only fit each other.
# Every part has its own numbers, in the order of the tables above. cells: how many go in, shots: what one is worth
const SPARK := {
	"mist_rifle": {"n": "Rifle", "cells": 3, "shots": 10, "Chamber": [34.0, 8.0, 1.8, 1, 1.0, 1.9], "Barrel": [44.0, 1.0, .6], "Stock": [36.0, 1.0, .5], "Sight": [.72, 1.0, .1]}}
const NO_BARREL := [28.0, 1.3, 0.0] # a core on its own shoots less far and less straight: range, spread, kg
const BY_HAND := [1.0, .1] # nothing but the core's own handle: speed, kg
# loading a cell by hand, in seconds: letting go and throwing out the spent ones, every cell, and back to the gun. CELL_IN: when it is home, as a share of EACH
const CELL_START := .30
const CELL_EACH := .60
const CELL_END := .28
const CELL_IN := .88
const WITH_FOREGRIP := ["rifle_2", "smg_2", "smg_3", "smg_6", "mist_rifle"] # barrels that bring one
# the old gun you started with, exactly as it always was
const FIRST := {"Chamber": [34.0, 8.0, 1.8, 1, 1.0, 1.5], "Barrel": [44.0, 1.0, .6], "Grip": [1.0, .3], "Stock": [36.0, 1.0, .4], "Magazine": [36.0, 1.5, .3], "Sight": [.72, 1.0, .1]}
const MOST_RANGE := 110.0
const FUSED := ["rifle_4", "rifle_5", "rifle_7", "pistol_1", "pistol_2", "pistol_3", "pistol_4", "pistol_6", "sniper_1"] # core and barrel are one piece
const BARE := {"best": 18.0, "steady": .78, "quick": 1.14} # without a stock: weak in a scuffle and jumpy, but light and fast
const FED := ["pistol_6", "flamethrower", "rifle_4", "smg_2", "smg_4", "smg_7", "smg_8", "sniper_3"] # stocks that carry a magazine too, see art/gun_mags.py
const EXTRA := [.5, .15, .3]      # what that is worth: more rounds, longer to reload, kg
# the name of every line of guns. All its parts carry it
const LINE := {"rifle_1": "Ironjaw", "rifle_2": "Razorback", "rifle_3": "Gravetick", "rifle_4": "Juggernaut", "rifle_5": "Direwolf", "rifle_6": "Stagheart", "rifle_7": "Sunlance",
	"pistol_1": "Copperhead", "pistol_2": "Nightjar", "pistol_3": "Jackdaw", "pistol_4": "Bloodhound", "pistol_5": "Stiletto", "pistol_6": "Wasp", "shotgun_1": "Stormdoor", "shotgun_2": "Graveknock",
	"sniper_1": "Skybreaker", "sniper_2": "Widowmaker", "sniper_3": "Hollow King", "flamethrower": "Hellkettle", "smg_1": "Buzzsaw", "smg_2": "Locust", "smg_3": "Ravager", "smg_4": "Ratcatcher", "smg_5": "Twinfang",
	"smg_6": "Faithful", "smg_7": "Spitfire", "smg_8": "Mantis", "smg_9": "Thunderjack", "smg_10": "Hornet", "mist_rifle": "Spark"}
# cores that don't fire bullets at all. core: the same numbers as in CORE, far: how far they reach, blast: how wide they blow up. How each one works is in weapons.gd and payload.gd
const MODE := {
	"rifle_4": {"m": "missile", "n": "Missile launcher", "d": "Rockets that bend towards enemies. The blast can launch you too", "core": [125.0, 1.15, 8.5, 1, .4, 3.0], "far": 85.0, "blast": 3.8},
	"shotgun_1": {"m": "grenade", "n": "Grenade launcher", "d": "Lobs grenades that bounce, and blow up when they touch an enemy", "core": [95.0, 1.7, 5.4, 1, .6, 2.1], "far": 60.0, "blast": 3.4},
	"rifle_3": {"m": "sticky", "n": "Sticky bomb launcher", "d": "Bombs stick to anything. Right mouse sets them all off", "core": [88.0, 2.4, 4.6, 1, .6, 2.3], "far": 60.0, "blast": 3.4},
	"smg_1": {"m": "saw", "n": "Saw launcher", "d": "Spinning blades that cut through enemies and bounce off walls", "core": [44.0, 3.3, 2.6, 1, .4, 1.8], "far": 60.0},
	"rifle_7": {"m": "beam", "n": "Laser gun", "d": "One steady beam for as long as you hold the trigger", "core": [17.0, 14.0, .5, 1, .1, 2.2], "far": 50.0},
	"sniper_1": {"m": "rail", "n": "Railgun", "d": "Hold to charge. Goes through everyone in a line", "core": [150.0, .9, 5.6, 1, .1, 3.0], "far": 95.0},
	"sniper_3": {"m": "bow", "n": "Bow", "d": "Hold to draw, let go to shoot. A full draw flies faster and hits harder", "core": [135.0, 1.1, 4.6, 1, .2, 2.0], "far": 95.0},
	"flamethrower": {"m": "flame", "n": "Flamethrower", "d": "Burns everyone in front of you", "core": [11.0, 14.0, .55, 1, 1.5, 2.4], "far": 10.5}}
# what a part can do besides its numbers. d: what it says, v: how strong at each quality, c: its colour, w: what it calls the gun
const FX := {
	"ember": {"s": "Chamber", "n": "Emberheart", "d": "Hits set enemies on fire for %d%% extra damage", "v": [25, 30, 40, 50, 65], "c": Color(1.0, .42, .12), "w": ["Hellfire", "Ashen", "Burning", "Cinderborn"]},
	"storm": {"s": "Chamber", "n": "Stormcoil", "d": "Lightning jumps to 2 more enemies for %d%% damage", "v": [20, 25, 35, 45, 60], "c": Color(.25, .90, .95), "w": ["Stormcalled", "Thunderous", "Livewire", "Skyborn"]},
	"boom": {"s": "Chamber", "n": "Boilerburst", "d": "Hits explode, hurting everyone close by for %d%%", "v": [20, 25, 35, 45, 60], "c": Color(1.0, .78, .22), "w": ["Volcanic", "Howling", "Cataclysmic", "Overboiled"]},
	"chill": {"s": "Chamber", "n": "Mistchill", "d": "Hits slow enemies by %d%% for 2 seconds", "v": [25, 30, 40, 50, 60], "c": Color(.62, .78, 1.0), "w": ["Mistborn", "Frostbitten", "Drowned", "Pale"]},
	"bounce": {"s": "Barrel", "n": "Ricochet", "d": "Bullets bounce off walls towards enemies. Bounces: %d", "v": [1, 1, 2, 2, 3], "c": Color(.70, .85, .35), "w": ["Restless", "Crooked", "Trickster's"]},
	"lance": {"s": "Barrel", "n": "Skewer", "d": "Bullets go straight through enemies, up to %d", "v": [1, 1, 2, 3, 5], "c": Color(.85, .55, .95), "w": ["Impaling", "Piercing", "Spiteful"]},
	"twin": {"s": "Barrel", "n": "Doubletap", "d": "%d%% chance to fire a second bullet for free", "v": [10, 15, 20, 28, 40], "c": Color(.95, .60, .35), "w": ["Twinborn", "Two-headed", "Greedy"]},
	"last": {"s": "Grip", "n": "Last Word", "d": "The last third of the magazine hits %d%% harder", "v": [20, 25, 35, 50, 75], "c": Color(.95, .35, .40), "w": ["Desperate", "Doomed", "Final"]},
	"feast": {"s": "Grip", "n": "Bloodfeed", "d": "A kill puts %d%% of the magazine back", "v": [15, 20, 30, 40, 60], "c": Color(.85, .18, .28), "w": ["Ravenous", "Bloodfed", "Hungering"]},
	"steam": {"s": "Grip", "n": "Full Steam", "d": "Fires up to %d%% faster the longer you hold the trigger", "v": [15, 20, 28, 36, 50], "c": Color(.80, .82, .86), "w": ["Roaring", "Runaway", "Screaming"]},
	"leech": {"s": "Stock", "n": "Soulsip", "d": "A kill heals you for %d", "v": [6, 8, 12, 16, 25], "c": Color(.40, .85, .50), "w": ["Soulbound", "Vampiric", "Undying"]},
	"quake": {"s": "Stock", "n": "Quake", "d": "Shoving slams everyone around you for %d damage", "v": [20, 25, 35, 45, 60], "c": Color(.80, .62, .40), "w": ["Earthshaker", "Titan's", "Warbound"]},
	"chase": {"s": "Stock", "n": "Wild Hunt", "d": "A kill makes you %d%% faster for 4 seconds", "v": [10, 12, 16, 20, 28], "c": Color(.35, .75, .60), "w": ["Swift", "Hunting", "Wolfblooded"]},
	"dead": {"s": "Sight", "n": "Deadeye", "d": "Headshots hit %d%% harder", "v": [10, 15, 22, 30, 45], "c": Color(.95, .40, .60), "w": ["Merciless", "Skullseeking", "Unblinking"]},
	"first": {"s": "Sight", "n": "First Blood", "d": "Unhurt enemies take %d%% more damage", "v": [15, 20, 30, 40, 60], "c": Color(.90, .30, .25), "w": ["Ambushing", "Predator's", "Silent"]}}
const ODDS := [0.0, .30, .70, 1.0, 1.0] # how often a part of each quality has one
static var _has: Dictionary     # which parts exist, by slot

## How a core fires: "gun" for plain bullets, or one of the special ways.
static func mode_of(g: String) -> String: return MODE[g].m if MODE.has(g) else "gun"
static func family(g: String) -> String: return g.get_slice("_", 0)
static func pool(slot: String) -> Array:
	if _has.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://models/gun_parts.json")); for s in SLOTS: _has[s] = []
		for g in d: for s in SLOTS: if d[g].parts.has(s) and not (s == "Stock" and g in ["shotgun_1", "rifle_5"]): _has[s].append(g) # one is a grip as well, the other a shield as tall as the gun
	return _has[slot]
## A real part for this place, also the one that is no longer handed out.
static func known(slot: String, g: String) -> bool: return g in pool(slot) or slot in SLOTS and SPARK.has(g) and SPARK[g].has(slot) or slot == "Stock" and g == "rifle_5"
static func part(slot: String, g: String, q := 0, luck := 0.0, fx := "") -> Dictionary: return {"s": slot, "g": g, "q": q, "r": luck, "x": fx}
static func can_have(slot: String) -> Array: return FX.keys().filter(func(k): return FX[k].s == slot)
## How strong the effect of a part is.
static func power(p: Dictionary) -> float: return FX[p.x].v[p.q] if p.x != "" else 0.0
static func tells(p: Dictionary) -> String: return FX[p.x].d % int(power(p)) if p.x != "" else ""
static func spark(g: String) -> bool: return SPARK.has(g)
## How long it takes to load this many cells.
static func cell_time(n: int) -> float: return CELL_START + CELL_EACH * n + CELL_END
## The gun you start with: the bare rifle core, with nothing on it yet.
static func first() -> Dictionary: return {"n": "Spark Rifle", "p": {"Chamber": part("Chamber", "mist_rifle")}}
## The same with everything on it.
static func rifle() -> Dictionary:
	var p := {}; for s in ["Chamber", "Barrel", "Stock", "Sight"]: p[s] = part(s, "mist_rifle")
	return {"n": "Spark Rifle", "p": p}
static func faithful() -> Dictionary:
	var p := {}; for s in SLOTS: p[s] = part(s, "smg_6")
	return {"n": "Old Faithful", "p": p}
## How much better than plain this part is: quality counts most, luck a little.
static func lift(p: Dictionary) -> float: return 1.0 + .07 * p.q + p.r
static func _base(p: Dictionary) -> Array: return SPARK[p.g][p.s] if spark(p.g) else FIRST[p.s] if p.g == "smg_6" else {"Chamber": CORE, "Barrel": BARREL, "Grip": GRIP, "Stock": STOCK, "Sight": SIGHT}[p.s][family(p.g)]
## Two parts of one family still differ a bit, always the same way.
static func _own(p: Dictionary, i: int) -> float: return 1.0 if p.g == "smg_6" or spark(p.g) else 1.0 + .10 * (((p.g + p.s + str(i)).hash() % 1000) / 500.0 - 1.0)
## Everything the parts add up to.
static func stats(gun: Dictionary) -> Dictionary:
	var P: Dictionary = gun.p; var c: Dictionary = P.Chamber; var C: Array = MODE[c.g].core if MODE.has(c.g) else _base(c); var k := lift(c); var fused: bool = c.g in FUSED; var b: Dictionary = c if fused or not P.has("Barrel") else P.Barrel; var hand := spark(c.g); var B: Array = NO_BARREL if b == c and hand else BARREL[family(c.g)] if b == c else _base(b); var o := {}
	o.damage = C[0] * _own(c, 0) * k; o.rate = C[1] * _own(c, 1) * (1 + (k - 1) * .35); o.size = C[2]; o.pellets = int(C[3]); var kg: float = C[5] + B[2]
	o.range = minf(B[0] * _own(b, 0) * lift(b), MOST_RANGE - 8); o.spread = C[4] * B[1] * _own(b, 1) / lift(b)
	o.mode = mode_of(c.g); o.blast = 0.0; if MODE.has(c.g): o.range = minf(MODE[c.g].far * _own(b, 0) * lift(b), MOST_RANGE - 8); o.blast = MODE[c.g].get("blast", 0.0)
	var G := _base(P.Grip) if P.has("Grip") else BY_HAND if hand else [.9, .2]; var quick: float = G[0] * (_own(P.Grip, 0) * lift(P.Grip) if P.has("Grip") else 1.0); kg += G[1]
	if P.has("Stock"): var S := _base(P.Stock); o.melee = S[0] * _own(P.Stock, 0) * lift(P.Stock); o.steady = S[1] * lift(P.Stock); kg += S[2]
	else: o.melee = BARE.best; o.steady = BARE.steady; quick *= BARE.quick
	var M: Array = [18.0, 2.2, .1] if not P.has("Grip") else FIRST.Magazine if P.Grip.g == "smg_6" else MAG[family(P.Grip.g)]; var room: float = M[0] * (_own(P.Grip, 2) * lift(P.Grip) if P.has("Grip") else 1.0); var slow: float = M[1] * (_own(P.Grip, 3) if P.has("Grip") else 1.0); kg += M[2]
	if P.has("Stock") and P.Stock.g in FED: room *= 1 + EXTRA[0] * lift(P.Stock); slow *= 1 + EXTRA[1]; kg += EXTRA[2]
	o.mag = clampi(roundi(room / o.size), 1, 150); o.reload = clampf(slow / quick, .7, 3.2); o.swap = quick; o.fx = {}; o.cells = 0; o.shots = 0
	if hand: o.cells = SPARK[c.g].cells; o.shots = SPARK[c.g].shots; o.mag = o.cells * o.shots; o.reload = cell_time(o.cells) / quick; kg -= M[2]
	for s in P: if P[s].x != "": o.fx[P[s].x] = power(P[s]) * (1.0 if P[s].x in ["bounce", "lance", "leech", "quake"] else .01)
	var Z := _base(P.Sight) if P.has("Sight") else [.84, 1.35, 0.0]; o.zoom = Z[0]; o.aimed = Z[1] / (lift(P.Sight) if P.has("Sight") else 1.0); kg += Z[2]
	o.weight = kg; o.dps = o.damage * o.pellets * o.rate; o.kind = MODE[c.g].n if MODE.has(c.g) else SPARK[c.g].n if hand else KIND[family(c.g)]; return o
## The average quality, for its colour and name.
static func grade(gun: Dictionary) -> int:
	var t := 0.0
	for s in gun.p: t += gun.p[s].q * (2.0 if s == "Chamber" else 1.0)
	return clampi(roundi(t / (gun.p.size() + 1)), 0, 4)
## Which model each slot shows. A foregrip always comes with its barrel.
static func look(gun: Dictionary) -> Dictionary:
	var o := {}; for s in gun.p: o[s] = gun.p[s].g
	if o.get("Barrel", "") in WITH_FOREGRIP: o.Foregrip = o.Barrel
	return o
## Only real parts in real places, for looks that come in from other computers.
static func clean_look(d) -> Dictionary:
	var o := {}; if not d is Dictionary: return Gear.PARTS
	for s in SLOTS: if d.get(s) is String and known(s, d[s]): o[s] = d[s]
	if not o.has("Chamber"): return Gear.PARTS
	if o.Chamber in FUSED: o.erase("Barrel")
	for s in o.keys(): if spark(o[s]) != spark(o.Chamber): return Gear.PARTS # these connectors don't fit each other
	if o.get("Barrel", "") in WITH_FOREGRIP: o.Foregrip = o.Barrel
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
	q = roll_quality(r) if q < 0 else q; var all := can_have(slot); return part(slot, from[r.randi() % from.size()], q, snappedf(r.randf_range(-.04, .06), .01), all[r.randi() % all.size()] if r.randf() < ODDS[q] else "")
## A barrel, stock or sight for our own guns.
static func random_spark(r: RandomNumberGenerator) -> Dictionary:
	var all := []; for g in SPARK: for s in SLOTS: if s != "Chamber" and SPARK[g].has(s): all.append([s, g])
	var a: Array = all[r.randi() % all.size()]; var q := roll_quality(r); var can := can_have(a[0]); return part(a[0], a[1], q, snappedf(r.randf_range(-.04, .06), .01), can[r.randi() % can.size()] if r.randf() < ODDS[q] else "")
static func random_gun(r: RandomNumberGenerator, luck := 0.0) -> Dictionary:
	var x := r.randf(); var kind := "smg" if x < .30 else "rifle" if x < .55 else "pistol" if x < .72 else "shotgun" if x < .85 else "sniper" if x < .95 else "flamethrower"; var q := roll_quality(r, luck); var p := {}
	for s in SLOTS:
		if s == "Barrel" and p.Chamber.g in FUSED or s == "Stock" and r.randf() < (.55 if kind == "pistol" else .08) or s == "Sight" and r.randf() < .22: continue
		p[s] = random_part(r, s, kind if s == "Chamber" or r.randf() < .55 else "", clampi(q + [0, 0, 0, -1, 1][r.randi() % 5], 0, 4))
	var g := {"n": "", "p": p}; g.n = title(r, g); return g
## A gun is named after its strongest effect and its core.
static func title(r: RandomNumberGenerator, g: Dictionary) -> String:
	var best := {}
	for s in g.p: var p: Dictionary = g.p[s]; if p.x != "" and (best.is_empty() or p.q > best.q): best = p
	var a: Array = FX[best.x].w if not best.is_empty() else [["Rustbitten", "Ragged", "Scarred", "Salvaged"], ["Ironclad", "Grim", "Stubborn", "Oilblooded"], ["Vicious", "Gilded", "Nightforged", "Savage"], ["Blackforged", "Dread", "Royal"], ["Deathless", "Godless", "Last"]][grade(g)]
	return "%s %s" % [a[r.randi() % a.size()], LINE[g.p.Chamber.g]]
static func part_name(p: Dictionary) -> String: return "%s %s %s" % [QUALITY[p.q], LINE[p.g], (TITLE[p.s] as String).to_lower()]
## A saved or received part that makes sense, or nothing. Loose magazines from before they were built in become handles.
static func clean(p) -> Dictionary:
	if not p is Dictionary or not p.get("s") is String or not p.get("g") is String: return {}
	var s: String = p.s; var g: String = p.g; var q := clampi(int(p.get("q", 0)), 0, 4)
	if s == "Magazine" and LINE.has(g): s = "Grip"; if not g in pool(s): g = pool(s).filter(func(x): return family(x) == family(g))[0]
	if not s in SLOTS or not known(s, g): return {}
	var x = p.get("x"); var can := can_have(s)
	if x == null: var h := absi((g + s + str(p.get("r", 0))).hash()); x = can[h % can.size()] if h / 64 % 100 < ODDS[q] * 100 else "" # from before there were effects
	return part(s, g, q, clampf(float(p.get("r", 0)), -.1, .1), x if x is String and x in can else "")
