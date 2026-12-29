class_name Bumper
extends Obstacle
## Neon pad that launches the player along its own up axis.

const LAUNCH_SPEED: float = 17.5
const HEADROOM: float = 5.5
## Weaker rebound off the sides and underside.
const BACK_SPEED: float = 9.0
const GLOWING: PackedScene = preload("res://assets/models/bumper_abyss.glb")

static var _plain_mesh: Mesh
static var _glowing_mesh: Mesh

var launch_speed: float = LAUNCH_SPEED

var _squash: float = 0.0

@onready var _model: Node3D = $Model
@onready var _pad: MeshInstance3D = _model.find_children("*", "MeshInstance3D", true, false)[0] if not _model is MeshInstance3D else _model


func _ready() -> void:
	set_process(false)


## Bioluminescent look for the underwater map; the shape is the same.
func set_glowing(value: bool) -> void:
	if _glowing_mesh == null:
		_plain_mesh = _pad.mesh
		_glowing_mesh = MeshLib.first_mesh(GLOWING)
	_pad.mesh = _glowing_mesh if value else _plain_mesh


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


func _process(delta: float) -> void:
	_squash = maxf(_squash - delta * 3.5, 0.0)
	var wobble: float = _squash * cos(_squash * 14.0) * 0.4
	_model.scale = Vector3(1.0 + wobble * 0.35, 1.0 - wobble, 1.0 + wobble * 0.35)
	if _squash <= 0.0:
		_model.scale = Vector3.ONE
		set_process(false)
