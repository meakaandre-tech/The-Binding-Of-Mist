class_name Limp
## Half a ragdoll, for sliding: what David Rosen calls animation matching. Every part of the body has its own weight. It falls, hits the ground
## and gets dragged along it, while weak muscles keep pulling it towards a pose. Nothing here can move you: the hips are held by the mass in hero.gd.

const MUSCLE := 11.0            # how hard each part tries to hold the pose. Lower: limper
const LOOSE := .32              # damping. Lower: it flops about for longer
const GRAVITY := 22.0
const DRAG := 16.0              # the ground pulling back on whatever touches it
const BUMPS := .11              # stones and tufts: how hard the ground kicks at speed
const SIZE := {"chest": .15, "head": .13, "knee": .09, "foot": .07, "elbow": .06, "hand": .06}

var at := {}                    # every part, in the world
var vel := {}
var _rng := RandomNumberGenerator.new()
var _left := 0.0
var want := {}
var _body := Vector3.ZERO        # how fast you are going

## Starts from wherever the body is now, so going down is a real fall from whatever you were doing.
func start(from: Dictionary, v: Vector3):
	at = from.duplicate(); vel = {}; for k in at: vel[k] = v

## to: where the pose has each part. ground: gives the height under a place.
func step(to: Dictionary, v: Vector3, ground: Callable, dt: float):
	want = to; _body = v; var n := maxi(1, ceili(dt * 120)); var h := dt / n; var floor_ := {}; var sp := v.length(); _left -= sp * dt; var jolt := _left < 0
	if jolt: _left = _rng.randf_range(1.6, 4.5)
	for k in at:
		floor_[k] = (ground.call(to[k]) as float) + SIZE[(k as String).get_slice("_", 0)]; if at[k].distance_to(to[k]) > 1.5: at[k] = to[k]; vel[k] = v
	for i in n:
		var behind := v * (dt - h * (i + 1)) # the pose moves along with you during the frame
		for k in at:
			var m := MUSCLE * (1.5 if k in ["chest", "head"] else 1.0); var a: Vector3 = (to[k] - behind - at[k]) * m * m - (vel[k] - v) * 2 * LOOSE * m + Vector3.DOWN * GRAVITY * .35; vel[k] += a * h; at[k] += vel[k] * h
			if at[k].y < floor_[k]:
				at[k].y = floor_[k]; vel[k].y = maxf(vel[k].y, -vel[k].y * .25); var flat := Vector3(vel[k].x, 0, vel[k].z); vel[k] -= flat.limit_length(DRAG * h)
				if jolt and i == 0: vel[k] += Vector3(_rng.randf_range(-.5, .5), _rng.randf_range(.5, 1), _rng.randf_range(-.5, .5)) * sp * BUMPS * 1.6

## Keeps a limb in one piece: the part can only be so far from the joint it hangs on.
func tie(k: String, joint: Vector3, length_: float):
	var d: Vector3 = at[k] - joint; if d.length() < .001: return
	var p := joint + d.normalized() * length_; var n := d.normalized(); var out: float = ((vel[k] as Vector3) - _body).dot(n); at[k] = p; vel[k] -= n * out * .5
