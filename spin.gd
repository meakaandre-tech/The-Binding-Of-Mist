extends Node3D
## Flywheel, crank, connecting rod and piston, all moving together.
var rotor: Node3D
var rod: Node3D
var head: Node3D
var a := .8
func _process(d):
	a -= d * 2.4; rotor.rotation.z = a
	var pin := Vector3(cos(a), sin(a), 0) * .62; var L := 2.1; var x := pin.x - sqrt(L * L - pin.y * pin.y)
	head.position = Vector3(x, 0, .20); var m := (pin + Vector3(x, 0, 0)) * .5; rod.position = Vector3(m.x, m.y, .44); rod.rotation.z = atan2(pin.y, pin.x - x); rod.scale = Vector3(L, 1, 1)
