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


## Rough radius used to keep the player clear of the obstacle after a flight.
func clearance() -> float:
	return 1.4


## True when a coin at this offset would sit inside the obstacle.
func blocks_coin(offset: Vector3) -> bool:
	return absf(offset.x) < clearance() + 0.4 and absf(offset.y) < clearance()


## Where a blast from `origin` would strike first.
func nearest_point(_origin: Vector3) -> Vector3:
	return position
