class_name Guns
## Guns are built from parts, and every part brings numbers with it. This is the place to tune them.
## They run on spark and are loaded by hand, cell by cell. The models come from art/spark_guns.py.
## A part is {"s": slot, "g": the gun it was made for, "q": quality 0-4, "r": how lucky this one is, "x": its effect}. A gun is {"n": name, "p": {slot: part}}. Only the core has to be there.
const SLOTS := ["Chamber", "Barrel", "Stock", "Sight", "Foregrip"] # a foregrip needs a barrel to sit on
const TITLE := {"Chamber": "Core", "Barrel": "Barrel", "Stock": "Stock", "Sight": "Sight", "Foregrip": "Foregrip"}
const QUALITY := ["Scrap", "Tempered", "Infused", "Masterwork", "Mythic"]
const TINT := [Color(.62, .58, .56), Color(.36, .70, .38), Color(.26, .56, .90), Color(.66, .36, .88), Color(.96, .56, .16)]
# every gun. n: its name, line: what its parts are called, cells: how many go in, shots: what one is worth. Then what each part is like:
#   Chamber: damage, shots a second, pellets, spread, kg     Barrel: range, spread, kg     Stock: shove damage, steadiness, kg     Sight: zoom, spread while aiming, kg     Foregrip: how much steadier, kg
# A core can also have m: "missile", "grenade" or "flame" if it doesn't fire bullets (see _special in weapons.gd), with far: how far that reaches, and blast: how wide it blows up
const SPARK := {
	"mist_rifle": {"n": "Rifle", "line": "Spark", "cells": 3, "shots": 10, "Chamber": [34.0, 8.0, 1, 1.0, 2.0], "Barrel": [44.0, 1.0, .45], "Stock": [36.0, 1.0, .5], "Sight": [.72, 1.0, .1], "Foregrip": [1.12, .15]}}
# what you get without one of the others
const NO_BARREL := [28.0, 1.3, 0.0] # shoots less far and less straight
const NO_STOCK := [18.0, .78, 0.0]  # weak in a scuffle and jumpy, but quick in the hand:
const LIGHT := 1.14
const NO_SIGHT := [.84, 1.35, 0.0]
const NO_FOREGRIP := [1.0, 0.0]
# loading a cell by hand, in seconds: letting go and throwing out the spent ones, every cell, and back to the gun. CELL_IN: when it is home, as a share of EACH
const CELL_START := .40
const CELL_EACH := .60
const CELL_END := .36
const CELL_IN := .62
const MOST_RANGE := 110.0
# what a part can do besides its numbers. d: what it says, v: how strong at each quality, c: its colour, w: what it calls the gun
const FX := {
	"ember": {"s": "Chamber", "n": "Emberheart", "d": "Hits set enemies on fire for %d%% extra damage", "v": [25, 30, 40, 50, 65], "c": Color(1.0, .42, .12), "w": ["Hellfire", "Ashen", "Burning", "Cinderborn"]},
	"storm": {"s": "Chamber", "n": "Stormcoil", "d": "Lightning jumps to 2 more enemies for %d%% damage", "v": [20, 25, 35, 45, 60], "c": Color(.25, .90, .95), "w": ["Stormcalled", "Thunderous", "Livewire", "Skyborn"]},
	"boom": {"s": "Chamber", "n": "Boilerburst", "d": "Hits explode, hurting everyone close by for %d%%", "v": [20, 25, 35, 45, 60], "c": Color(1.0, .78, .22), "w": ["Volcanic", "Howling", "Cataclysmic", "Overboiled"]},
	"chill": {"s": "Chamber", "n": "Mistchill", "d": "Hits slow enemies by %d%% for 2 seconds", "v": [25, 30, 40, 50, 60], "c": Color(.62, .78, 1.0), "w": ["Mistborn", "Frostbitten", "Drowned", "Pale"]},
	"bounce": {"s": "Barrel", "n": "Ricochet", "d": "Bullets bounce off walls towards enemies. Bounces: %d", "v": [1, 1, 2, 2, 3], "c": Color(.70, .85, .35), "w": ["Restless", "Crooked", "Trickster's"]},
	"lance": {"s": "Barrel", "n": "Skewer", "d": "Bullets go straight through enemies, up to %d", "v": [1, 1, 2, 3, 5], "c": Color(.85, .55, .95), "w": ["Impaling", "Piercing", "Spiteful"]},
	"twin": {"s": "Barrel", "n": "Doubletap", "d": "%d%% chance to fire a second bullet for free", "v": [10, 15, 20, 28, 40], "c": Color(.95, .60, .35), "w": ["Twinborn", "Two-headed", "Greedy"]},
	"last": {"s": "Chamber", "n": "Last Word", "d": "Your last third of shots hits %d%% harder", "v": [20, 25, 35, 50, 75], "c": Color(.95, .35, .40), "w": ["Desperate", "Doomed", "Final"]},
	"feast": {"s": "Chamber", "n": "Bloodfeed", "d": "A kill puts %d%% of your shots back", "v": [15, 20, 30, 40, 60], "c": Color(.85, .18, .28), "w": ["Ravenous", "Bloodfed", "Hungering"]},
	"steam": {"s": "Chamber", "n": "Full Steam", "d": "Fires up to %d%% faster the longer you hold the trigger", "v": [15, 20, 28, 36, 50], "c": Color(.80, .82, .86), "w": ["Roaring", "Runaway", "Screaming"]},
	"leech": {"s": "Stock", "n": "Soulsip", "d": "A kill heals you for %d", "v": [6, 8, 12, 16, 25], "c": Color(.40, .85, .50), "w": ["Soulbound", "Vampiric", "Undying"]},
	"quake": {"s": "Stock", "n": "Quake", "d": "Shoving slams everyone around you for %d damage", "v": [20, 25, 35, 45, 60], "c": Color(.80, .62, .40), "w": ["Earthshaker", "Titan's", "Warbound"]},
	"chase": {"s": "Stock", "n": "Wild Hunt", "d": "A kill makes you %d%% faster for 4 seconds", "v": [10, 12, 16, 20, 28], "c": Color(.35, .75, .60), "w": ["Swift", "Hunting", "Wolfblooded"]},
	"dead": {"s": "Sight", "n": "Deadeye", "d": "Headshots hit %d%% harder", "v": [10, 15, 22, 30, 45], "c": Color(.95, .40, .60), "w": ["Merciless", "Skullseeking", "Unblinking"]},
	"first": {"s": "Sight", "n": "First Blood", "d": "Unhurt enemies take %d%% more damage", "v": [15, 20, 30, 40, 60], "c": Color(.90, .30, .25), "w": ["Ambushing", "Predator's", "Silent"]}}
const ODDS := [0.0, .30, .70, 1.0, 1.0] # how often a part of each quality has one
const HAS := {"Barrel": .75, "Stock": .65, "Sight": .65, "Foregrip": .65} # how often a gun you find has one on it

## How a core fires: "gun" for plain bullets, or one of the special ways.
static func mode_of(g: String) -> String: return SPARK[g].get("m", "gun")
## Every gun that has this part.
static func pool(slot: String) -> Array: return SPARK.keys().filter(func(g): return SPARK[g].has(slot))
static func known(slot: String, g: String) -> bool: return slot in SLOTS and SPARK.has(g) and SPARK[g].has(slot)
static func part(slot: String, g: String, q := 0, luck := 0.0, fx := "") -> Dictionary: return {"s": slot, "g": g, "q": q, "r": luck, "x": fx}
static func can_have(slot: String) -> Array: return FX.keys().filter(func(k): return FX[k].s == slot)
## How strong the effect of a part is.
static func power(p: Dictionary) -> float: return FX[p.x].v[p.q] if p.x != "" else 0.0
static func tells(p: Dictionary) -> String: return FX[p.x].d % int(power(p)) if p.x != "" else ""
## How long it takes to load this many cells.
static func cell_time(n: int) -> float: return CELL_START + CELL_EACH * n + CELL_END
## The gun you start with: the bare rifle core, with nothing on it yet.
static func first() -> Dictionary: return {"n": "Spark Rifle", "p": {"Chamber": part("Chamber", "mist_rifle")}}
## The same with everything on it.
static func rifle() -> Dictionary:
	var p := {}; for s in SLOTS: p[s] = part(s, "mist_rifle")
	return {"n": "Spark Rifle", "p": p}
## How much better than plain this part is: quality counts most, luck a little.
static func lift(p: Dictionary) -> float: return 1.0 + .07 * p.q + p.r
## Everything the parts add up to.
static func stats(gun: Dictionary) -> Dictionary:
	var P: Dictionary = gun.p; var c: Dictionary = P.Chamber; var G: Dictionary = SPARK[c.g]; var C: Array = G.Chamber; var k := lift(c); var o := {"fx": {}, "cells": G.cells, "shots": G.shots, "mag": G.cells * G.shots, "mode": mode_of(c.g), "blast": G.get("blast", 0.0), "kind": G.n}
	var of := func(s: String, none: Array) -> Array: return SPARK[P[s].g][s] if P.has(s) else none
	var up := func(s: String) -> float: return lift(P[s]) if P.has(s) else 1.0
	var B: Array = of.call("Barrel", NO_BARREL); var S: Array = of.call("Stock", NO_STOCK); var Z: Array = of.call("Sight", NO_SIGHT); var F: Array = of.call("Foregrip", NO_FOREGRIP)
	o.damage = C[0] * k; o.rate = C[1] * (1 + (k - 1) * .35); o.pellets = int(C[2]); o.dps = o.damage * o.pellets * o.rate
	o.range = minf(G.get("far", B[0]) * up.call("Barrel"), MOST_RANGE - 8); o.spread = C[3] * B[1] / up.call("Barrel")
	o.melee = S[0] * up.call("Stock"); o.steady = S[1] * up.call("Stock") * F[0] * up.call("Foregrip"); o.swap = 1.0 if P.has("Stock") else LIGHT; o.reload = cell_time(o.cells) / o.swap
	o.zoom = Z[0]; o.aimed = Z[1] / up.call("Sight"); o.weight = C[4] + B[2] + S[2] + Z[2] + F[1]
	for s in P: if P[s].x != "": o.fx[P[s].x] = power(P[s]) * (1.0 if P[s].x in ["bounce", "lance", "leech", "quake"] else .01)
	return o
## The average quality, for its colour and name.
static func grade(gun: Dictionary) -> int:
	var t := 0.0
	for s in gun.p: t += gun.p[s].q * (2.0 if s == "Chamber" else 1.0)
	return clampi(roundi(t / (gun.p.size() + 1)), 0, 4)
## Which model each slot shows.
static func look(gun: Dictionary) -> Dictionary:
	var o := {}; for s in gun.p: o[s] = gun.p[s].g
	return o
## Only real parts in real places, for looks that come in from other computers.
static func clean_look(d) -> Dictionary:
	var o := {}; if not d is Dictionary: return Gear.PARTS
	for s in SLOTS: if d.get(s) is String and known(s, d[s]): o[s] = d[s]
	if not o.has("Chamber"): return Gear.PARTS
	if not o.has("Barrel"): o.erase("Foregrip")
	return o
## The numbers of a gun that looks like this, as if every part were plain: near enough for how heavy it is and how hard it kicks.
static func plain(d: Dictionary, q := 0, luck := 0.0) -> Dictionary:
	var g := {"p": {}}
	for s in d: if s in SLOTS: g.p[s] = part(s, d[s], q, luck)
	return stats(g)
## How heavy it is in your hands, 1 is usual, and how hard a shot kicks.
static func heft(st: Dictionary) -> float: return clampf(st.weight / 3.2, .5, 2.5)
static func kick(st: Dictionary) -> float: return clampf(sqrt(st.damage * (st.pellets if st.mode == "gun" else 1) / Weapons.SHOT) / st.steady, .5, 2.4) * (.15 if st.mode == "flame" else 1.0)
## The furthest a gun that looks like this could possibly shoot, for the server to check claims against.
static func reach(d: Dictionary) -> float:
	return plain(d, 4, .1).range

# ---- random ones
static func roll_quality(r: RandomNumberGenerator, luck := 0.0) -> int:
	var x := r.randf() - luck; return 0 if x > .60 else 1 if x > .30 else 2 if x > .12 else 3 if x > .035 else 4
## Anything that goes on a core, unless you ask for something else.
static func random_part(r: RandomNumberGenerator, slot := "", q := -1) -> Dictionary:
	if slot == "": slot = SLOTS[1 + r.randi() % (SLOTS.size() - 1)]
	q = roll_quality(r) if q < 0 else q; var from := pool(slot); var can := can_have(slot); return part(slot, from[r.randi() % from.size()], q, snappedf(r.randf_range(-.04, .06), .01), can[r.randi() % can.size()] if not can.is_empty() and r.randf() < ODDS[q] else "")
static func random_gun(r: RandomNumberGenerator, luck := 0.0) -> Dictionary:
	var q := roll_quality(r, luck); var p := {}
	for s in SLOTS: if s == "Chamber" or r.randf() < HAS[s] and (s != "Foregrip" or p.has("Barrel")): p[s] = random_part(r, s, clampi(q + [0, 0, 0, -1, 1][r.randi() % 5], 0, 4))
	var g := {"n": "", "p": p}; g.n = title(r, g); return g
## A gun is named after its strongest effect and its core.
static func title(r: RandomNumberGenerator, g: Dictionary) -> String:
	var best := {}
	for s in g.p: var p: Dictionary = g.p[s]; if p.x != "" and (best.is_empty() or p.q > best.q): best = p
	var a: Array = FX[best.x].w if not best.is_empty() else [["Rustbitten", "Ragged", "Scarred", "Salvaged"], ["Ironclad", "Grim", "Stubborn", "Oilblooded"], ["Vicious", "Gilded", "Nightforged", "Savage"], ["Blackforged", "Dread", "Royal"], ["Deathless", "Godless", "Last"]][grade(g)]
	return "%s %s" % [a[r.randi() % a.size()], SPARK[g.p.Chamber.g].line + " " + SPARK[g.p.Chamber.g].n]
static func part_name(p: Dictionary) -> String: return "%s %s %s" % [QUALITY[p.q], SPARK[p.g].line, (TITLE[p.s] as String).to_lower()]
## A saved or received part that makes sense, or nothing.
static func clean(p) -> Dictionary:
	if not p is Dictionary or not p.get("s") is String or not p.get("g") is String or not known(p.s, p.g): return {}
	var x = p.get("x"); return part(p.s, p.g, clampi(int(p.get("q", 0)), 0, 4), clampf(float(p.get("r", 0)), -.1, .1), x if x is String and x in can_have(p.s) else "")
