class_name Ledge
extends Obstacle
## Safe platform. Any touch refills the player's shells.

const MODEL_WIDTH: float = 4.0
const TOP_OFFSET: float = 0.24

## One material for every ledge, so a map can change grip globally.
const SURFACE: PhysicsMaterial = preload("res://assets/materials/ledge_surface.tres")

var width: float = MODEL_WIDTH

@onready var _model: Node3D = $Model
@onready var _shape: BoxShape3D = ($Shape as CollisionShape3D).shape


func set_width(value: float) -> void:
	width = value
	_model.scale.x = value / MODEL_WIDTH
	_shape.size = Vector3(value, 0.46, 2.0)


func clearance() -> float:
	return width * 0.5


func blocks_coin(offset: Vector3) -> bool:
	return absf(offset.x) < clearance() + 0.4 and absf(offset.y) < 0.9
