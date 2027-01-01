class_name Spring extends RefCounted
## A weight on a spring with a shock absorber. Solved exactly, so it moves the same at any frame rate.
## speed: how quickly it gets there. damp: below 1 it overshoots and settles, 1 and above it eases in without overshooting.
var at := Vector3.ZERO
var vel := Vector3.ZERO
var speed: float
var damp: float

func _init(speed_ := 12.0, damp_ := .7): speed = speed_; damp = damp_

func step(to: Vector3, dt: float) -> Vector3:
	var y := at - to; var w := speed
	if damp < .999:
		var d := w * sqrt(1 - damp * damp); var k := damp * w; var e := exp(-k * dt); var c := cos(d * dt); var s := sin(d * dt)
		at = to + e * (y * c + (vel + k * y) / d * s); vel = e * (vel * c - (k * vel + w * w * y) / d * s)
	else:
		var b := vel + w * y; var e := exp(-w * dt); at = to + (y + b * dt) * e; vel = (vel - b * w * dt) * e
	return at
