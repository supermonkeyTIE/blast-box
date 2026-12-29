class_name IcePane
extends Obstacle
## Thin sheet of ice. It stops a slow box, and shatters on a blast or a fast hit.

signal shattered(pane: IcePane)

const BREAK_SPEED: float = 7.0
const THICKNESS: float = 0.2
const SHADER: Shader = preload("res://assets/shaders/ice_pane.gdshader")

static var _mesh: BoxMesh

var length: float = 3.0

@onready var _view: MeshInstance3D = $View
@onready var _shape: BoxShape3D = ($Shape as CollisionShape3D).shape


func _ready() -> void:
	_view.mesh = shared_mesh()


static func shared_mesh() -> BoxMesh:
	if _mesh == null:
		var ice: ShaderMaterial = ShaderMaterial.new()
		ice.shader = SHADER
		_mesh = BoxMesh.new()
		_mesh.size = Vector3(1.0, THICKNESS, 1.9)
		_mesh.material = ice
	return _mesh


func set_length(value: float) -> void:
	length = value
	_view.scale.x = value
	_shape.size = Vector3(value, THICKNESS, 2.0)


func shatter() -> void:
	if not active:
		return
	active = false
	visible = false
	set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)
	shattered.emit(self)


func nearest_point(origin: Vector3) -> Vector3:
	var along: Vector3 = Vector3(cos(rotation.z), sin(rotation.z), 0.0)
	return position + along * clampf((origin - position).dot(along), -length * 0.5, length * 0.5)


func clearance() -> float:
	return length * 0.5


func blocks_coin(offset: Vector3) -> bool:
	return (position + offset).distance_to(nearest_point(position + offset)) < 0.5
