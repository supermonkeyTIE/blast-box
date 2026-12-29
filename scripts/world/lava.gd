class_name Lava
extends Node3D
## Rising slag. Speeds up gently with height and never falls hopelessly far behind.

const START_Y: float = -9.0
## How far the bank reaches beyond the shaft on the open-air map.
const OPEN_WIDTH: float = 6.0
## Covers the widest chamber and bend; the walls hide whatever sticks out.
const SHAFT_WIDTH: float = 1.9
const PUFFS: int = 34
const CLOUD: PackedScene = preload("res://assets/models/env/cloud.glb")
const BOLT: PackedScene = preload("res://assets/models/fx/bolt.glb")
const CLOUD_SHADER: Shader = preload("res://assets/shaders/cloud.gdshader")
const PALETTE: ShaderMaterial = preload("res://assets/materials/palette.tres")

signal thunder

var surface_y: float = START_Y
var rising: bool = false
## Seconds the hazard waits, e.g. after a revive.
var hold: float = 0.0

## 0 to 1 brightness of the current lightning flash.
var flash: float = 0.0

var _map: MapDef = Catalog.MAPS[0]
var _next_flash: float = 3.0
var _puffs: MultiMeshInstance3D
var _puff_material: ShaderMaterial = ShaderMaterial.new()
var _bolt: MeshInstance3D = MeshInstance3D.new()

@onready var _top: MeshInstance3D = $Top
@onready var _front: MeshInstance3D = $Front
@onready var _embers: CPUParticles3D = $Embers


func _ready() -> void:
	_puff_material.shader = CLOUD_SHADER
	_puffs = MeshLib.make_multimesh(MeshLib.first_mesh(CLOUD), PUFFS)
	_puffs.material_override = _puff_material
	_puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_puffs)
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.95, 0.92, 1.0)
	_bolt.mesh = MeshLib.first_mesh(BOLT)
	_bolt.material_override = glow
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.visible = false
	add_child(_bolt)


func set_map(map: MapDef) -> void:
	_map = map
	var open_air: bool = map.theme == MapDef.Setting.SKY
	_top.scale = Vector3(OPEN_WIDTH, 1.0, OPEN_WIDTH) if open_air else Vector3(SHAFT_WIDTH, 1.0, 1.0)
	_top.position.z = ShaftWalls.FRONT_Z - 2.0 * _top.scale.z - (0.0 if open_air else 0.3)
	_front.position.z = _top.position.z + 2.0 * _top.scale.z
	_front.scale.x = _top.scale.x
	flash = 0.0
	_bolt.visible = false
	_layout_puffs(map)
	for sheet: MeshInstance3D in [_top, _front]:
		var material: ShaderMaterial = (sheet.mesh as PlaneMesh).material
		material.set_shader_parameter("deep", map.hazard_deep)
		material.set_shader_parameter("mid", map.hazard_mid)
		material.set_shader_parameter("hot", map.hazard_hot)
		material.set_shader_parameter("flow", map.hazard_flow)
		material.set_shader_parameter("veins", map.hazard_veins)
		material.set_shader_parameter("stretch", _top.scale.x)
	((_embers.mesh as BoxMesh).material as StandardMaterial3D).albedo_color = map.hazard_hot
	PALETTE.set_shader_parameter("lava_color", map.hazard_glow)


func warm_up(warmup: ShaderWarmup) -> void:
	warmup.add(_bolt.mesh, _bolt.material_override, false)


func reset() -> void:
	surface_y = START_Y
	rising = false
	hold = 0.0
	_apply()


func advance(delta: float, player_y: float) -> void:
	hold = maxf(hold - delta, 0.0)
	if rising and hold <= 0.0:
		surface_y = maxf(surface_y + _map.speed_at(player_y) * delta, player_y - _map.hazard_max_lag)


func _process(delta: float) -> void:
	_apply()
	if _map.theme == MapDef.Setting.SKY:
		_step_lightning(delta)


## Billows riding on the surface: a wide storm front, or a boiling plume inside the trench.
func _layout_puffs(map: MapDef) -> void:
	_puffs.visible = map.theme == MapDef.Setting.SKY or map.theme == MapDef.Setting.TRENCH
	_puff_material.set_shader_parameter("top", map.hazard_hot)
	_puff_material.set_shader_parameter("base", map.hazard_deep if map.theme == MapDef.Setting.TRENCH else map.hazard_mid)
	_puff_material.set_shader_parameter("bob", 0.16 if map.theme == MapDef.Setting.TRENCH else 0.08)
	_puff_material.set_shader_parameter("flash", 0.0)
	var amount: int = 0
	if map.theme == MapDef.Setting.SKY:
		amount = PUFFS
		for i: int in PUFFS:
			var layer: int = i % 3
			var size: float = [1.15, 1.9, 2.8][layer]
			var x: float = lerpf(-34.0, 34.0, float(i) / (PUFFS - 1)) * (1.0 + layer * 0.25)
			var at: Vector3 = Vector3(x, [-0.7, -0.6, 0.1][layer], [1.0, -7.0, -15.0][layer])
			_puffs.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI * (i % 2)).scaled(Vector3.ONE * size), at))
	elif map.theme == MapDef.Setting.TRENCH:
		amount = 14
		for i: int in amount:
			var x: float = lerpf(-5.0, 5.0, fposmod(i * 0.618, 1.0))
			var at: Vector3 = Vector3(x, -0.35, [1.0, -0.6, -1.8][i % 3])
			var size: float = 0.42 + 0.3 * fposmod(i * 0.37, 1.0)
			_puffs.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI * (i % 2)).scaled(Vector3.ONE * size), at))
	_puffs.multimesh.visible_instance_count = amount


## Soft flashes, never more than one every couple of seconds.
func _step_lightning(delta: float) -> void:
	_next_flash -= delta
	flash = maxf(flash - delta * 2.4, 0.0)
	if _next_flash <= 0.0:
		_next_flash = randf_range(2.8, 6.0)
		flash = 1.0
		_bolt.position = Vector3(randf_range(5.0, 15.0) * (-1.0 if randf() < 0.5 else 1.0), 4.5, -16.0)
		_bolt.scale = Vector3(7.0, randf_range(9.0, 13.0), 1.0)
		thunder.emit()
	_bolt.visible = flash > 0.55
	_puff_material.set_shader_parameter("flash", flash)
	for sheet: MeshInstance3D in [_top, _front]:
		((sheet.mesh as PlaneMesh).material as ShaderMaterial).set_shader_parameter("flash", flash)


func _apply() -> void:
	position.y = surface_y
	PALETTE.set_shader_parameter("lava_y", surface_y)
