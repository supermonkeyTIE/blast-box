class_name Lava
extends Node3D
## Rising slag. Speeds up gently with height and never falls hopelessly far behind.

const START_Y: float = -9.0
const PALETTE: ShaderMaterial = preload("res://assets/materials/palette.tres")

var surface_y: float = START_Y
var rising: bool = false
## Seconds the hazard waits, e.g. after a revive.
var hold: float = 0.0

var _map: MapDef = Catalog.MAPS[0]

@onready var _top: MeshInstance3D = $Top
@onready var _front: MeshInstance3D = $Front
@onready var _embers: CPUParticles3D = $Embers


func set_map(map: MapDef) -> void:
	_map = map
	for sheet: MeshInstance3D in [_top, _front]:
		var material: ShaderMaterial = (sheet.mesh as PlaneMesh).material
		material.set_shader_parameter("deep", map.hazard_deep)
		material.set_shader_parameter("mid", map.hazard_mid)
		material.set_shader_parameter("hot", map.hazard_hot)
		material.set_shader_parameter("flow", map.hazard_flow)
		material.set_shader_parameter("veins", map.hazard_veins)
	((_embers.mesh as BoxMesh).material as StandardMaterial3D).albedo_color = map.hazard_hot
	PALETTE.set_shader_parameter("lava_color", map.hazard_glow)


func reset() -> void:
	surface_y = START_Y
	rising = false
	hold = 0.0
	_apply()


func advance(delta: float, player_y: float) -> void:
	hold = maxf(hold - delta, 0.0)
	if rising and hold <= 0.0:
		surface_y = maxf(surface_y + _map.speed_at(player_y) * delta, player_y - _map.hazard_max_lag)


func _process(_delta: float) -> void:
	_apply()


func _apply() -> void:
	position.y = surface_y
	PALETTE.set_shader_parameter("lava_y", surface_y)
