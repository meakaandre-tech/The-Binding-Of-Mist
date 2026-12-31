class_name Inp
## Reads the player's keys. Switched off while a menu is open online, because the world keeps going.
static var on := true
static func held(a: String) -> bool: return on and Input.is_action_pressed(a)
static func tap(a: String) -> bool: return on and Input.is_action_just_pressed(a)
static func vec() -> Vector2: return Input.get_vector("left", "right", "fwd", "back") if on else Vector2.ZERO
static func axis(a: String, b: String) -> float: return Input.get_axis(a, b) if on else 0.0
