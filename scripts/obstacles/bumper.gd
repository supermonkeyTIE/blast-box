class_name Bumper
extends Obstacle
## Neon pad that launches the player along its own up axis.

const LAUNCH_SPEED: float = 17.5
const HEADROOM: float = 5.5
## Weaker rebound off the sides and underside.
const BACK_SPEED: float = 9.0
## Seconds for one trip there and back.
const SHIFT_PERIOD: float = 3.6
const RAIL: PackedScene = preload("res://assets/models/rail.glb")
const GLOWING: PackedScene = preload("res://assets/models/bumper_abyss.glb")

static var _plain_mesh: Mesh
static var _glowing_mesh: Mesh

var launch_speed: float = LAUNCH_SPEED

## Shifting bumpers slide this far to either side of their home.
var travel: float = 0.0

var _home_x: float = 0.0
var _clock: float = 0.0
var _rail: MeshInstance3D
var _squash: float = 0.0

@onready var _model: Node3D = $Model
@onready var _pad: MeshInstance3D = _model.find_children("*", "MeshInstance3D", true, false)[0] if not _model is MeshInstance3D else _model


func _ready() -> void:
	set_process(false)
	set_physics_process(false)


## Bioluminescent look for the underwater map; the shape is the same.
func set_glowing(value: bool) -> void:
	if _glowing_mesh == null:
		_plain_mesh = _pad.mesh
		_glowing_mesh = MeshLib.first_mesh(GLOWING)
	_pad.mesh = _glowing_mesh if value else _plain_mesh


## Call after activate(); zero makes it a fixed bumper.
func set_travel(value: float) -> void:
	travel = value
	_home_x = position.x
	_clock = 0.0
	var shifting: bool = not is_zero_approx(value)
	set_physics_process(shifting)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON if shifting else Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	if shifting and _rail == null:
		_rail = MeshInstance3D.new()
		_rail.mesh = MeshLib.first_mesh(RAIL)
		_rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rail.top_level = true
		_rail.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_rail)
	if _rail != null:
		_rail.visible = shifting
		_rail.global_transform = Transform3D(Basis.from_scale(Vector3(absf(value) * 2.0 + 1.6, 1.0, 1.0)), position + Vector3(0.0, -0.3, -1.1))


## Where it will be `ahead` seconds from now.
func x_at(ahead: float) -> float:
	return position.x if is_zero_approx(travel) else _home_x + travel * sin(TAU * (_clock + ahead) / SHIFT_PERIOD)


func clearance() -> float:
	return 1.4 + absf(travel)


func launch_direction() -> Vector3:
	return Vector3(-sin(rotation.z), cos(rotation.z), 0.0)


## Velocity after a hit. The pad face always launches along its own axis; any other side
## rebounds off the touched surface, so nobody gets driven up into the pad from below.
func bounce(incoming: Vector3, contact_normal: Vector3) -> Vector3:
	var on_pad: bool = contact_normal.dot(launch_direction()) > 0.4
	var normal: Vector3 = launch_direction() if on_pad else contact_normal
	var least: float = launch_speed if on_pad else BACK_SPEED
	var along: float = incoming.dot(normal)
	var slide: Vector3 = (incoming - normal * along) * 0.45
	return (slide + normal * maxf(absf(along) * 1.05, least)).limit_length(launch_speed + HEADROOM)


func punch() -> void:
	_squash = 1.0
	set_process(true)


func _physics_process(delta: float) -> void:
	_clock += delta
	position.x = x_at(0.0)


func _process(delta: float) -> void:
	_squash = maxf(_squash - delta * 3.5, 0.0)
	var wobble: float = _squash * cos(_squash * 14.0) * 0.4
	_model.scale = Vector3(1.0 + wobble * 0.35, 1.0 - wobble, 1.0 + wobble * 0.35)
	if _squash <= 0.0:
		_model.scale = Vector3.ONE
		set_process(false)
