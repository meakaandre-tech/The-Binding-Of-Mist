class_name Sfx extends Node
## Every sound is made in code, so there are no audio files to load.
const R := 22050
var bank := {}
var pool: Array[AudioStreamPlayer] = []
var pool3: Array[AudioStreamPlayer3D] = []
var _i := 0
var _j := 0
func _ready():
	for i in 10: var p := AudioStreamPlayer.new(); add_child(p); pool.append(p)
	for i in 14: var p := AudioStreamPlayer3D.new(); p.unit_size = 9; p.max_distance = 70; add_child(p); pool3.append(p)
	# name: length, noise cutoff, noise level, tone start, tone end, tone level, decay, wobble
	for s in [["swing", .34, 330, 1.7, 118, 52, .85, 2.2, 0], ["heavy", .46, 260, 1.9, 92, 38, 1.0, 1.9, 0], ["zap", .46, 5200, 1.0, 74, 40, 1.0, 1.5, 0], ["thud", .20, 700, .8, 190, 48, 1.0, 2.6, 0], ["crunch", .30, 1100, 1.0, 150, 34, 1.2, 2.2, 0], ["clang", .32, 5200, .35, 1250, 1180, .5, 3.4, 0],
		["shot", .20, 3600, 1.25, 330, 58, 1.0, 3.8, 0], ["empty", .05, 4200, .6, 0, 0, 0, 2.0, 0], ["reload", .09, 2600, .7, 420, 300, .3, 2.0, 0], ["hurt", .26, 480, .8, 170, 70, .9, 1.8, 0], ["rattle", .42, 3200, 1.0, 1500, 900, .9, .5, 0], ["bones", .95, 2600, 1.2, 1100, 420, 1.1, .8, 0], ["clack", .05, 2400, .8, 900, 600, .5, 2.4, 0], ["twang", .26, 900, .3, 230, 140, 1.0, 2.6, 15], ["creak", .50, 1500, .16, 120, 210, .45, .6, 46], ["orb", .50, 1200, .15, 260, 560, .7, 1.1, 11], ["boom", .60, 420, 1.7, 105, 28, 1.3, 1.7, 0], ["thock", .11, 1500, 1.0, 420, 150, .9, 3.2, 0],
		["pop", .18, 2400, .7, 300, 720, .7, 2.4, 0], ["throw", .16, 1300, .6, 260, 420, .3, 1.6, 0], ["hit", .05, 0, 0, 1500, 1300, .8, 1.6, 0], ["cloth", .16, 1300, .5, 0, 0, 0, 1.4, 0], ["magout", .09, 3400, 1.0, 300, 190, .7, 3.0, 0], ["magin", .13, 1900, 1.2, 210, 95, 1.2, 3.4, 0], ["rack", .15, 4200, 1.0, 520, 260, .35, 1.4, 60], ["charge", .42, 5000, .10, 190, 760, .55, .9, 22], ["wood", .16, 950, 1.1, 240, 120, 1.1, 3.4, 0], ["step", .09, 380, 1.0, 90, 60, .4, 2.2, 0], ["clear", .9, 0, 0, 523, 523, .0, 1.4, 0]]: bank[s[0]] = _make(s)
	for k in ["bird1", "bird2", "bird3", "cricket"]: bank[k] = _chirp(k)
func _make(s) -> AudioStreamWAV:
	var n := int(s[1] * R); var b := PackedByteArray(); b.resize(n * 2); var y := 0.0; var ph := 0.0; var gate := 1.0; var a := 1 - exp(-TAU * s[2] / R); var nxt := 0; var at0 := 0; var hz := 900.0; var amp := 1.0
	for i in n:
		var t := float(i) / n; y += (randf_range(-1, 1) - y) * a; ph += TAU * (lerpf(s[4], s[5], t) * (1 + (.10 * sin(t * s[1] * TAU * s[8]) if s[8] > 0 else 0.0))) / R
		var v: float = y * 2.4 * s[3] + (sin(ph) + .35 * sin(ph * 2) + .2 * sin(ph * 3)) * .6 * s[6]
		if s[0] == "zap": # crackle: noise chopped into random sparks over a low thump
			if i % 90 == 0: gate = 1.0 if randf() < .55 - .3 * t else randf_range(.02, .2)
			v = y * 1.9 * gate + sin(ph) * .8 * exp(-t * 9) + sign(sin(ph * 13.0 + y * 6)) * .16 * gate
		if s[0] == "rattle" or s[0] == "bones": # dry clicks, thick and fast at first
			if i >= nxt: nxt = i + int(R * randf_range(.012, .045) * (1 + 2.2 * t)); at0 = i; hz = randf_range(s[5], s[4]); amp = randf_range(.4, 1)
			var q := float(i - at0) / R; v = (sin(TAU * hz * q) + .6 * sin(TAU * hz * 2.31 * q) + y * 1.5) * amp * exp(-q * 190) * s[6]
		if s[0] == "clear": var k := int(t * 4.0); v = sin(TAU * [523.25, 659.25, 783.99, 1046.5][mini(k, 3)] * i / R) * .5 * exp(-fmod(t * 4.0, 1.0) * (1.6 if k < 3 else .8))
		b.encode_s16(i * 2, int(clampf(v * minf(1, t * 40) * pow(1 - t, s[7]), -1, 1) * 28000))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = R; w.data = b; return w
func _loop(kind: String) -> AudioStreamWAV:
	var len_: float = {"engine": TAU / 2.4, "fire": 3.0, "spark": 2.0}[kind]; var n := int(len_ * R); var b := PackedByteArray(); b.resize(n * 2); var y := 0.0; var z := 0.0; var pop := 0.0
	for i in n:
		var t := float(i) / R; var v := 0.0; var w := randf_range(-1, 1)
		if kind == "engine": # two steam chuffs and one soft clank for each turn of the flywheel
			var u := fmod(t, len_ * .5) / (len_ * .5); y += (w - y) * .16; v = y * 1.5 * pow(maxf(0, 1 - u * 1.9), 2.2) * minf(1, u * 40) + sin(TAU * 52 * t) * .22 * exp(-u * 7) + sin(TAU * 610 * t) * .10 * exp(-fmod(t + .4, len_) * 26)
		elif kind == "fire": y += (w - y) * .05; z += (w - z) * .5; pop = maxf(0, pop - .0035); if randf() < .0004: pop = randf_range(.4, 1)
		else: v = (sin(TAU * 110 * t) + .5 * sin(TAU * 220 * t) + .3 * sin(TAU * 331 * t)) * .12 * (1 + .3 * sin(TAU * 3 * t))
		if kind == "fire": v = y * 1.1 + z * pop * .9
		var e := minf(1, minf(t, len_ - t) * 60); b.encode_s16(i * 2, int(clampf(v * e, -1, 1) * 26000))
	var s := AudioStreamWAV.new(); s.format = AudioStreamWAV.FORMAT_16_BITS; s.mix_rate = R; s.data = b; s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_end = n; return s
func shared_loop(kind: String) -> AudioStreamWAV:
	if not bank.has("~" + kind): bank["~" + kind] = _loop(kind)
	return bank["~" + kind]
func place(kind: String, pos: Vector3, vol := .6, near := 6.0, far := 45.0):
	var p := AudioStreamPlayer3D.new(); p.stream = shared_loop(kind); p.volume_db = linear_to_db(vol); p.unit_size = near; p.max_distance = far; add_child(p); p.global_position = pos; p.play()
# birds by day, crickets at night, somewhere around you
var world
var _next := 3.0
func _process(dt):
	_next -= dt; if _next > 0 or world == null: return
	var a := randf() * TAU; var q: Vector3 = world.player.global_position + Vector3(cos(a) * 22, 8, sin(a) * 22)
	if world.hour == 2: _next = randf_range(.8, 2.4); at("cricket", q, .30, randf_range(.95, 1.05))
	else: _next = randf_range(2.0, 7.0); at(["bird1", "bird2", "bird3"].pick_random(), q, .35)
func _chirp(kind: String) -> AudioStreamWAV:
	var L: float = {"bird1": .42, "bird2": .55, "bird3": .30, "cricket": .34}[kind]; var n := int(L * R); var b := PackedByteArray(); b.resize(n * 2); var ph := 0.0
	for i in n:
		var t := float(i) / R; var u := fmod(t, L / 3) / (L / 3); var fr := 0.0; var am := sin(PI * u)
		match kind:
			"bird1": fr = 2600 + 900 * sin(PI * u) + 200 * floorf(t / (L / 3))
			"bird2": fr = 3400 - 1300 * u
			"bird3": fr = 2100 + 260 * sin(TAU * 34 * t); am = sin(PI * t / L)
			"cricket": fr = 4300; am = sin(PI * t / L) * maxf(0, sin(TAU * 32 * t))
		ph += TAU * fr / R; b.encode_s16(i * 2, int(sin(ph) * am * 11000))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = R; w.data = b; return w
func play(n: String, vol := .5, pitch := 1.0):
	var p := pool[_i]; _i = (_i + 1) % pool.size(); p.stream = bank[n]; p.volume_db = linear_to_db(vol); p.pitch_scale = pitch * randf_range(.93, 1.07); p.play()
func at(n: String, pos: Vector3, vol := .8, pitch := 1.0):
	var p := pool3[_j]; _j = (_j + 1) % pool3.size(); p.stream = bank[n]; p.global_position = pos; p.volume_db = linear_to_db(vol); p.pitch_scale = pitch * randf_range(.92, 1.08); p.play()
