class_name DebugDraw extends MeshInstance3D
## F3: lines that show what the animation works from. For you and for every other player.
##   white capsule  the physics body          green   velocity (where you will be in a fifth of a second)
##   orange         push: acceleration along the ground, which the body leans into
##   blue           the way you face          red     where the barrel points
##   teal           the wheel the legs roll on. Its four spokes are the four poses, the white one is the left foot down
##   yellow         hold points on the gun    pink    the hand bones, which should sit exactly on the yellow ones

const AHEAD := .2
const WHITE := Color(1, 1, 1, .55)
const GREEN := Color(.2, 1, .3)
const ORANGE := Color(1, .55, .1)
const BLUE := Color(.3, .6, 1)
const RED := Color(1, .2, .15)
const TEAL := Color(.1, .95, .85)
const YELLOW := Color(1, .9, .1)
const PINK := Color(1, .3, .9)

var world
var on := false
var _m := ImmediateMesh.new()

func _ready():
	top_level = true; mesh = _m; cast_shadow = SHADOW_CASTING_SETTING_OFF; ignore_occlusion_culling = true; custom_aabb = AABB(Vector3.ONE * -1000, Vector3.ONE * 2000)
	var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.vertex_color_use_as_albedo = true; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.no_depth_test = true; s.disable_fog = true; material_override = s
	RenderingServer.frame_pre_draw.connect(_draw) # after the skeletons have moved, so nothing is a frame behind

func _process(_dt):
	if Inp.tap("debug"): on = not on; visible = on
	if Inp.tap("oldrun") and not Avatar.fresh: Avatar.rolling = not Avatar.rolling; world.hud.toast("New body" if Avatar.rolling else "Old body")

## How far the hands are from where they should hold the gun, in centimetres: right, left. Empty without a gun in hand.
static func gap(a: Avatar) -> Array:
	if not a._gun.visible: return []
	var o := []
	for s in ["r", "l"]: var h: Dictionary = a._hold.right_hold if s == "r" else a._hold.left_hold; o.append(_hand(a, s).distance_to(a._gun.global_transform * (h.at as Transform3D).origin) * 100 if not h.is_empty() else 0.0)
	return o
## Read through an attachment: asking the skeleton itself gives the bone as it was before the hands were put on the gun.
static func _hand(a: Avatar, s: String) -> Vector3:
	var n := "debug_hand_" + s; var b: BoneAttachment3D = a._sk.get_node_or_null(n)
	if b == null: b = BoneAttachment3D.new(); b.name = n; b.bone_name = "hand_" + s; a._sk.add_child(b)
	return b.global_position

func _draw():
	_m.clear_surfaces(); if not on: return
	_m.surface_begin(Mesh.PRIMITIVE_LINES); var p: Player = world.player
	var h := p as Hero; var at := h.soft_pos if h else p.global_position
	if h and world.view.on: _balls(h, at)
	_body(world.own, at, p.rotation.y, p._shape.height + p._col.position.y - p._shape.height * .5, p._shape.radius, world.view.on)
	for a in world.net.avatars.values(): if a.visible: _body(a, a.global_position, a.rotation.y, 1.25 if a._flags & 4 else 1.8, .38, true)
	_m.surface_end()

func _body(a: Avatar, at: Vector3, yaw: float, h: float, r: float, all: bool):
	var mid := at + Vector3.UP * h * .5; _arrow(mid, a.velocity * AHEAD, GREEN)
	if not all: return # from inside your own head the rest would only be in the way
	_arrow(mid + Vector3.UP * .1, a.push * .03, ORANGE); _arrow(mid, Basis(Vector3.UP, yaw) * Vector3(0, 0, -.8), BLUE); if not (a.own and a.puppet): _capsule(at, h, r)
	if a._loco == Stride.NAME or a.puppet and a.puppet.ground: _wheel(a, at, r)
	if not a._gun.visible or not a.visible: return
	var g := a._gun.global_transform; var m: Vector3 = a._gun.get_meta("muzzle"); _line(g * m, g * (m + Vector3(0, 0, -6)), RED)
	for k in ["right_hold", "left_hold", "mag_hold"]: var d: Dictionary = a._hold.get(k); if not d.is_empty(): _cross(g * (d.at as Transform3D).origin, .05, YELLOW)
	for s in ["r", "l"]: _cross(_hand(a, s), .03, PINK)

func _line(a: Vector3, b: Vector3, c: Color): _m.surface_set_color(c); _m.surface_add_vertex(a); _m.surface_set_color(c); _m.surface_add_vertex(b)
func _cross(p: Vector3, r: float, c: Color): for v in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]: _line(p - v * r, p + v * r, c)
func _arrow(p: Vector3, v: Vector3, c: Color):
	if v.length() < .02: return
	var e := p + v; var s := v.cross(Vector3.UP if absf(v.normalized().y) < .95 else Vector3.RIGHT).normalized() * .07; var back := v.normalized() * .14
	_line(p, e, c); _line(e, e - back + s, c); _line(e, e - back - s, c)
## The two things that make up your physics body: the bumper, and the lifter under it on its spring.
func _balls(h: Hero, at: Vector3):
	var low := h._col.position.y - h._shape.height * .5; _m.surface_set_color(WHITE); _capsule(at + Vector3.UP * low, h._shape.height, h._shape.radius)
	var c := at + Vector3.UP * Hero.BALL; for ax in [[Vector3.RIGHT, Vector3.UP], [Vector3.BACK, Vector3.UP], [Vector3.RIGHT, Vector3.BACK]]: for i in 20: _line(c + (ax[0] * cos(TAU * i / 20) + ax[1] * sin(TAU * i / 20)) * Hero.BALL, c + (ax[0] * cos(TAU * (i + 1) / 20) + ax[1] * sin(TAU * (i + 1) / 20)) * Hero.BALL, GREEN)
	var hips := at + Vector3.UP * h.soft_leg(); for i in 24: var a := i / 24.0; var b := (i + 1) / 24.0; _line(at.lerp(hips, a) + Vector3(cos(a * 30), 0, sin(a * 30)) * .07, at.lerp(hips, b) + Vector3(cos(b * 30), 0, sin(b * 30)) * .07, ORANGE)
## Rolls along beside you, on the side your right hand is.
func _wheel(a: Avatar, at: Vector3, r: float):
	var v := a.velocity; v.y = 0; if v.length() < .5: return
	var f := v.normalized(); var R := (Puppet.stride(v.length(), 0) if a.puppet else Stride.length(v.length())) / TAU; var turned := a.puppet.wheel if a.puppet else a.wheel; var c := at + f.cross(Vector3.UP) * (r + .25) + Vector3.UP * R
	for i in 32: _line(c + (f * sin(TAU * i / 32) + Vector3.UP * cos(TAU * i / 32)) * R, c + (f * sin(TAU * (i + 1) / 32) + Vector3.UP * cos(TAU * (i + 1) / 32)) * R, TEAL)
	for i in 4: var t := TAU * (turned - i * .25) + PI; _line(c, c + (f * sin(t) + Vector3.UP * cos(t)) * R, Color.WHITE if i == 0 else TEAL)
func _capsule(at: Vector3, h: float, r: float):
	for i in 16:
		var a := TAU * i / 16; var b := TAU * (i + 1) / 16
		for y in [r, h - r]: _line(at + Vector3(cos(a) * r, y, sin(a) * r), at + Vector3(cos(b) * r, y, sin(b) * r), WHITE)
		var up := i < 8; var o := Vector3.UP * (h - r if up else r)
		for s in [Vector3.RIGHT, Vector3.BACK]: _line(at + o + s * cos(a) * r + Vector3.UP * sin(a) * r, at + o + s * cos(b) * r + Vector3.UP * sin(b) * r, WHITE)
	for s in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]: _line(at + s * r + Vector3.UP * r, at + s * r + Vector3.UP * (h - r), WHITE)
