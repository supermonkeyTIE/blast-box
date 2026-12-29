class_name BlastStyle
extends Resource
## One unlockable blast look. New styles are just new .tres files using this resource.

@export var id: StringName = &"foundry"
@export var display_name: String = "Foundry Blast"

@export_group("Flash")
@export var flash_color: Color = Color("ff9a26")
@export var flash_size: float = 3.4
@export var flash_time: float = 0.13

@export_group("Sparks")
@export var spark_mesh: Mesh
@export var spark_ramp: Gradient
@export var spark_amount: int = 26
@export var spark_speed: Vector2 = Vector2(9.0, 20.0)
@export var spark_spread: float = 24.0
@export var spark_lifetime: float = 0.5
@export var spark_gravity: Vector3 = Vector3(0.0, -16.0, 0.0)
@export var spark_damping: float = 10.0
@export var spark_spin: float = 500.0

@export_group("Puffs")
@export var puff_mesh: Mesh
@export var puff_ramp: Gradient
@export var puff_amount: int = 9
@export var puff_speed: Vector2 = Vector2(2.5, 8.0)
@export var puff_spread: float = 42.0
@export var puff_lifetime: float = 0.55
@export var puff_gravity: Vector3 = Vector3(0.0, 2.5, 0.0)

@export_group("Feel")
@export var shake: float = 0.38
