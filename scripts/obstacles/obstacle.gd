class_name Obstacle
extends CollisionObject3D
## Base for pooled shaft obstacles. Disabling processing also removes it from physics.

var active: bool = false


func activate(at: Vector3, angle: float = 0.0) -> void:
	active = true
	position = at
	rotation = Vector3(0.0, 0.0, angle)
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	reset_physics_interpolation()


func deactivate() -> void:
	active = false
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED


## Rough radius used to keep coins out of the obstacle.
func clearance() -> float:
	return 1.4
