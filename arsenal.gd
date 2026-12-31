class_name Arsenal
## What each kind of skeleton carries and how it fights. Add a weapon or an attack here and the camps can use it.
##
## An attack is one animation cut into three parts: the wind-up you can see coming, the strike, and the pause after it.
##   clip, at    the animation, and the moments (in its own seconds) where the strike starts, where it ends, and where the attack ends
##   wind, strike, rest   how long those three parts take in the game
##   hits        moments in the strike when it can hurt you. dmg for each, reach in metres, arc: 1 is dead ahead, -1 is all round
##   near, far, rate      used when you are this far away, and how eager it is to (99: at once)
##   go          speed it moves at while striking, and glide: for how much of it (.35 unless given). push: how hard it knocks you
##   does        anything special: leap, charge, whirl, slam, shot, volley, erupt

const SWORD := 0; const DAGGERS := 1; const SPEAR := 2; const AXE := 3; const HAMMER := 4; const HATCHET := 5; const BOW := 6; const CROSSBOW := 7; const STAFF := 8

const KINDS := [
	{"name": "Swordsman", "arms": ["Arming_Sword", "Scimitar", "Falchion", "Cutlass", "Kopesh", "Leaf_Blade", "Orc_Sword", "Macuahuitl", "Kriegmesser"], "hold": "Sword_Hold", "hp": 80.0, "run": 7.2, "attacks": [
		{"clip": "Sword_Combo", "at": [.56, 1.30, 1.90], "wind": .52, "strike": .74, "rest": .60, "hits": [.12, .60], "dmg": 11.0, "reach": 2.25, "arc": .25, "near": 0.0, "far": 2.2, "rate": 99.0, "go": 3.2, "push": 1.0},
		{"clip": "Sword_Lunge", "at": [.56, .92, 1.45], "wind": .60, "strike": .36, "rest": .75, "hits": [.14], "dmg": 15.0, "reach": 2.4, "arc": .72, "near": 3.2, "far": 5.8, "rate": 1.5, "go": 17.0, "glide": .6, "push": 1.2}]},
	{"name": "Cutthroat", "arms": ["Dagger", "Kukri", "Bone_Shiv"], "both": true, "hold": "Dagger_Hold", "hp": 55.0, "run": 8.6, "attacks": [
		{"clip": "Dagger_Flurry", "at": [.40, 1.08, 1.45], "wind": .45, "strike": .68, "rest": .50, "hits": [.08, .28, .50], "dmg": 7.0, "reach": 1.75, "arc": .45, "near": 0.0, "far": 1.8, "rate": 99.0, "go": 3.0, "push": .5},
		{"clip": "Dagger_Leap", "at": [.52, 1.10, 1.65], "wind": .52, "strike": .58, "rest": .75, "hits": [.40], "dmg": 16.0, "reach": 1.7, "arc": .1, "near": 3.6, "far": 8.0, "rate": 2.0, "go": 0.0, "push": 1.2, "does": "leap"}]},
	{"name": "Spearman", "arms": ["Spear", "Flared_Spear", "Halberd", "Pitchfork"], "hold": "Spear_Hold", "hp": 70.0, "run": 7.0, "attacks": [
		{"clip": "Spear_Thrust", "at": [.56, .82, 1.30], "wind": .55, "strike": .26, "rest": .55, "hits": [.09], "dmg": 14.0, "reach": 3.4, "arc": .88, "near": 1.6, "far": 3.3, "rate": 99.0, "go": 4.0, "push": 1.0},
		{"clip": "Spear_Sweep", "at": [.62, 1.02, 1.50], "wind": .58, "strike": .40, "rest": .60, "hits": [.14], "dmg": 9.0, "reach": 2.5, "arc": -.2, "near": 0.0, "far": 1.7, "rate": 99.0, "go": 0.0, "push": 2.2},
		{"clip": "Spear_Couch", "at": [.5, .5, .9], "wind": .75, "strike": 1.25, "rest": .95, "hits": [0.0], "dmg": 20.0, "reach": 2.1, "arc": .6, "near": 6.5, "far": 13.0, "rate": .7, "go": 11.0, "push": 2.4, "does": "charge"}]},
	{"name": "Reaver", "arms": ["Double_Axe", "Great_Sword", "Bearded_Axe"], "hold": "Axe_Hold", "hp": 115.0, "run": 6.2, "tough": true, "attacks": [
		{"clip": "Axe_Chop", "at": [.62, 1.05, 1.60], "wind": .72, "strike": .43, "rest": .80, "hits": [.13], "dmg": 24.0, "reach": 2.6, "arc": .78, "near": 0.0, "far": 2.5, "rate": 5.0, "go": 3.5, "push": 1.4},
		{"clip": "Axe_Sweep", "at": [.62, 1.05, 1.60], "wind": .66, "strike": .43, "rest": .75, "hits": [.14], "dmg": 17.0, "reach": 2.7, "arc": -.1, "near": 0.0, "far": 2.5, "rate": 5.0, "go": 2.5, "push": 1.8},
		{"clip": "Axe_Whirl", "at": [.55, 2.10, 2.90], "wind": .70, "strike": 1.50, "rest": 1.30, "hits": [.22, .72, 1.22], "dmg": 13.0, "reach": 2.5, "arc": -1.0, "near": 2.6, "far": 6.0, "rate": .8, "go": 5.2, "push": 1.6, "does": "whirl"}]},
	{"name": "Crusher", "arms": ["War_Hammer", "Double_Hammer", "Anvil_Hammer", "Spiked_Club"], "hold": "Axe_Hold", "hp": 130.0, "run": 5.6, "tough": true, "attacks": [
		{"clip": "Hammer_Slam", "at": [.86, 1.40, 2.05], "wind": .95, "strike": .54, "rest": 1.0, "hits": [.13], "dmg": 26.0, "reach": 2.3, "arc": .7, "near": 0.0, "far": 5.0, "rate": 2.2, "go": 0.0, "push": 1.5, "does": "slam"},
		{"clip": "Hammer_Swing", "at": [.66, 1.12, 1.70], "wind": .68, "strike": .46, "rest": .80, "hits": [.17], "dmg": 18.0, "reach": 2.6, "arc": .1, "near": 0.0, "far": 2.5, "rate": 5.0, "go": 3.0, "push": 3.0}]},
	{"name": "Axe thrower", "arms": ["Hatchet"], "hold": "Sword_Hold", "hp": 65.0, "run": 7.0, "keep": [6.5, 14.0], "attacks": [
		{"clip": "Hatchet_Throw", "at": [.70, .90, 1.40], "wind": .75, "strike": .20, "rest": .75, "hits": [0.0], "near": 4.0, "far": 19.0, "rate": 99.0, "does": "shot", "shot": 2},
		{"clip": "Hatchet_Chop", "at": [.54, .86, 1.35], "wind": .55, "strike": .32, "rest": .60, "hits": [.10], "dmg": 13.0, "reach": 2.0, "arc": .5, "near": 0.0, "far": 2.0, "rate": 99.0, "go": 4.0, "push": 1.0}]},
	{"name": "Archer", "arms": ["Bow"], "left": true, "hold": "Bow_Hold", "hp": 50.0, "run": 6.6, "keep": [9.0, 20.0], "attacks": [
		{"clip": "Bow_Shot", "at": [1.05, 1.30, 1.75], "wind": 1.0, "strike": .25, "rest": .55, "hits": [0.0], "near": 4.0, "far": 28.0, "rate": 2.0, "does": "shot", "shot": 0},
		{"clip": "Bow_High", "at": [1.25, 1.50, 2.00], "wind": 1.15, "strike": .25, "rest": .60, "hits": [0.0], "near": 7.0, "far": 28.0, "rate": 1.0, "does": "volley"},
		{"clip": "Bow_Bash", "at": [.50, .78, 1.25], "wind": .52, "strike": .28, "rest": .60, "hits": [.10], "dmg": 8.0, "reach": 1.9, "arc": .3, "near": 0.0, "far": 1.9, "rate": 99.0, "go": 3.0, "push": 2.0}]},
	{"name": "Crossbowman", "arms": ["Crossbow"], "hold": "Cross_Hold", "hp": 60.0, "run": 6.0, "keep": [8.0, 22.0], "attacks": [
		{"clip": "Cross_Shot", "at": [.80, 1.02, 1.35], "wind": 1.05, "strike": .22, "rest": 1.50, "after": "Cross_Load", "hits": [0.0], "near": 4.0, "far": 32.0, "rate": 3.0, "does": "shot", "shot": 1},
		{"clip": "Cross_Bash", "at": [.50, .80, 1.30], "wind": .52, "strike": .30, "rest": .60, "hits": [.10], "dmg": 9.0, "reach": 1.9, "arc": .4, "near": 0.0, "far": 1.9, "rate": 99.0, "go": 4.0, "push": 2.0}]},
	{"name": "Hexer", "arms": ["Wizard_Staff"], "hold": "Staff_Hold", "hp": 60.0, "run": 5.8, "keep": [8.0, 17.0], "attacks": [
		{"clip": "Staff_Cast", "at": [.80, 1.05, 1.50], "wind": .85, "strike": .25, "rest": .65, "hits": [0.0], "near": 4.0, "far": 24.0, "rate": 2.0, "does": "shot", "shot": 3},
		{"clip": "Staff_Slam", "at": [.85, 1.45, 2.00], "wind": .80, "strike": .55, "rest": .55, "hits": [.10], "near": 5.0, "far": 22.0, "rate": 1.2, "does": "erupt"},
		{"clip": "Staff_Slam", "at": [.85, 1.45, 2.00], "wind": .62, "strike": .50, "rest": .60, "hits": [.10], "dmg": 12.0, "near": 0.0, "far": 3.0, "rate": 99.0, "push": 2.4, "does": "slam"}]},
]
## Things that fly: speed, how fast they fall, damage, and the model.
const SHOTS := [{"name": "arrow", "speed": 27.0, "fall": 9.0, "dmg": 13.0, "mesh": "Broadhead_Arrow", "sound": "twang"}, {"name": "bolt", "speed": 50.0, "fall": 2.0, "dmg": 19.0, "mesh": "Piercing_Arrow", "sound": "twang"},
	{"name": "hatchet", "speed": 17.0, "fall": 14.0, "dmg": 15.0, "mesh": "Hatchet", "sound": "throw"}, {"name": "orb", "speed": 9.5, "fall": 0.0, "dmg": 14.0, "mesh": "", "sound": "orb"}]
const LOOPS := ["Spear_Hold", "Spear_Couch", "Axe_Hold", "Dagger_Hold", "Bow_Hold", "Cross_Hold", "Staff_Hold", "Sword_Hold"]

static var _mesh := {}
static func mesh(n: String) -> Mesh:
	if _mesh.is_empty():
		var s: Node = load("res://models/weapons.glb").instantiate(); for i in s.find_children("*", "MeshInstance3D", true, false): _mesh[String(i.name)] = i.mesh
		s.free()
	return _mesh[n]
