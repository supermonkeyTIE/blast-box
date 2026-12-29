class_name HazardFan
extends Obstacle
## Spinning blades that swat the player away and give no shells back.

signal hit(fan: HazardFan)

const RADIUS: float = 1.3
const KNOCKBACK_SPEED: float = 13.0
const REHIT_DELAY: float = 0.35

var spin_speed: float = 6.0
var _cooldown: float = 0.0

@onready var _model: Node3D = $Model
@onready var _shape: CylinderShape3D = ($Shape as CollisionShape3D).shape
@onready var _blades: Node3D = $Model.find_child("Blades", true, false)


func knockback_for(at: Vector3) -> Vector3:
	var away: Vector3 = at - global_position
	away.z = 0.0
	if away.length_squared() < 0.01:
		away = Vector3.DOWN
	return away.normalized() * KNOCKBACK_SPEED


func set_size(value: float) -> void:
	_model.scale = Vector3.ONE * value
	_shape.radius = RADIUS * value


func clearance() -> float:
	return 2.0


func _process(delta: float) -> void:
	_blades.rotate_z(spin_speed * delta)


func _physics_process(delta: float) -> void:
	_cooldown -= delta
	if _cooldown <= 0.0 and (self as CollisionObject3D as Area3D).has_overlapping_bodies():
		_cooldown = REHIT_DELAY
		hit.emit(self)
