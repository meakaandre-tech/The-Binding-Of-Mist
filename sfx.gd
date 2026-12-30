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
	for s in [["swing", .22, 900, .8, 0, 0, 0, 1.6, 0], ["heavy", .34, 520, 1.0, 90, 50, .3, 1.5, 0], ["thud", .20, 700, .8, 190, 48, 1.0, 2.6, 0], ["crunch", .30, 1100, 1.0, 150, 34, 1.2, 2.2, 0], ["clang", .32, 5200, .35, 1250, 1180, .5, 3.4, 0],
		["shot", .26, 2600, 1.3, 210, 46, 1.0, 3.6, 0], ["empty", .05, 4200, .6, 0, 0, 0, 2.0, 0], ["reload", .09, 2600, .7, 420, 300, .3, 2.0, 0], ["hurt", .26, 480, .8, 170, 70, .9, 1.8, 0], ["yelp", .20, 1800, .10, 640, 300, .8, 1.4, 26], ["growl", .42, 900, .25, 170, 290, .8, .7, 31], ["die", .46, 1500, .2, 720, 110, .9, 1.1, 18],
		["pop", .18, 2400, .7, 300, 720, .7, 2.4, 0], ["throw", .16, 1300, .6, 260, 420, .3, 1.6, 0], ["hit", .05, 0, 0, 1500, 1300, .8, 1.6, 0], ["clear", .9, 0, 0, 523, 523, .0, 1.4, 0]]: bank[s[0]] = _make(s)
func _make(s) -> AudioStreamWAV:
	var n := int(s[1] * R); var b := PackedByteArray(); b.resize(n * 2); var y := 0.0; var ph := 0.0; var a := 1 - exp(-TAU * s[2] / R)
	for i in n:
		var t := float(i) / n; y += (randf_range(-1, 1) - y) * a; ph += TAU * (lerpf(s[4], s[5], t) * (1 + (.10 * sin(t * s[1] * TAU * s[8]) if s[8] > 0 else 0.0))) / R
		var v: float = y * 2.4 * s[3] + (sin(ph) + .35 * sin(ph * 2) + .2 * sin(ph * 3)) * .6 * s[6]
		if s[0] == "clear": var k := int(t * 4.0); v = sin(TAU * [523.25, 659.25, 783.99, 1046.5][mini(k, 3)] * i / R) * .5 * exp(-fmod(t * 4.0, 1.0) * (1.6 if k < 3 else .8))
		b.encode_s16(i * 2, int(clampf(v * minf(1, t * 40) * pow(1 - t, s[7]), -1, 1) * 28000))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = R; w.data = b; return w
func play(n: String, vol := .5, pitch := 1.0):
	var p := pool[_i]; _i = (_i + 1) % pool.size(); p.stream = bank[n]; p.volume_db = linear_to_db(vol); p.pitch_scale = pitch * randf_range(.93, 1.07); p.play()
func at(n: String, pos: Vector3, vol := .8, pitch := 1.0):
	var p := pool3[_j]; _j = (_j + 1) % pool3.size(); p.stream = bank[n]; p.global_position = pos; p.volume_db = linear_to_db(vol); p.pitch_scale = pitch * randf_range(.92, 1.08); p.play()
