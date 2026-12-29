class_name Lava
extends Node3D
## Rising slag. Speeds up gently with height and never falls hopelessly far behind.

const START_Y: float = -9.0
const BASE_SPEED: float = 1.3
const SPEED_PER_METRE: float = 0.011
const MAX_SPEED: float = 4.6
const MAX_LAG: float = 20.0
const PALETTE: ShaderMaterial = preload("res://assets/materials/palette.tres")

var surface_y: float = START_Y
var rising: bool = false


static func speed_at(height: float) -> float:
	return minf(BASE_SPEED + maxf(height, 0.0) * SPEED_PER_METRE, MAX_SPEED)


func reset() -> void:
	surface_y = START_Y
	rising = false
	_apply()


func advance(delta: float, player_y: float) -> void:
	if rising:
		surface_y = maxf(surface_y + speed_at(player_y) * delta, player_y - MAX_LAG)


func _process(_delta: float) -> void:
	_apply()


func _apply() -> void:
	position.y = surface_y
	PALETTE.set_shader_parameter("lava_y", surface_y)
