class_name View extends Camera3D
## Third person: the same game seen from behind your shoulder. F5 switches, holding Alt swings the camera round you without turning you.
## It only looks. Aiming, shooting and moving still go through the player's own camera, so nothing plays differently.

const SHOULDER := Vector3(.55, .20, 2.4)   # right, up and back from the eyes
const SKIN := .20                          # how far it stays from walls
const SWING_BACK := 10.0                   # how fast it returns when Alt is let go

var world
var on := false
var _orbit := Vector2.ZERO
var _ball := SphereShape3D.new()

func _ready():
	top_level = true; process_priority = 100; near = .05; far = 600; _ball.radius = SKIN

func toggle(to := not on):
	on = to; _orbit = Vector2.ZERO; world.own.outside(on); world.weapons.visible = not on
	if on: _place(0); make_current()
	else: world.player.cam.make_current()

func _input(e):
	if on and e is InputEventMouseMotion and Input.is_key_pressed(KEY_ALT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_orbit -= e.relative * world.player.sens; _orbit.y = clampf(_orbit.y, -1.4, 1.4); get_viewport().set_input_as_handled()

func _process(dt):
	if Inp.tap("view"): toggle()
	if on: _place(dt)

func _place(dt: float):
	var p: Player = world.player; fov = p.cam.fov
	if not Input.is_key_pressed(KEY_ALT): _orbit.x = wrapf(_orbit.x, -PI, PI); _orbit *= exp(-SWING_BACK * dt)
	var b := Basis.from_euler(Vector3(clampf(p.head.rotation.x + _orbit.y, -1.5, 1.5), p.rotation.y + _orbit.x, 0))
	var eyes := p.global_position + Vector3.UP * p._eye; var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _ball; q.transform.origin = eyes; q.motion = b * SHOULDER; q.collision_mask = 1
	global_transform = Transform3D(b, eyes + q.motion * p.get_world_3d().direct_space_state.cast_motion(q)[0])
