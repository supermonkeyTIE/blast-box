class_name Backdrop
extends Node3D
## Scenery behind and around the shaft for the open-air and underwater maps. Each layer is a
## single draw; layers of other maps stay hidden and cost nothing.

const CLOUDS: int = 16
const SPIRES: int = 9
const BUBBLES: int = 34
const MOTES: int = 44
const CLOUD_SPAN: float = 66.0
const BUBBLE_SPAN: float = 26.0
## Height at which the sunset has turned to night.
const NIGHT_AT: float = 320.0

const CLOUD: PackedScene = preload("res://assets/models/env/cloud.glb")
const SPIRE: PackedScene = preload("res://assets/models/env/spire.glb")
const CLOUD_SHADER: Shader = preload("res://assets/shaders/cloud.gdshader")
const SKY_SHADER: Shader = preload("res://assets/shaders/sky.gdshader")
const SHAFTS_SHADER: Shader = preload("res://assets/shaders/light_shafts.gdshader")
const BUBBLE_SHADER: Shader = preload("res://assets/shaders/bubble.gdshader")

var _theme: MapDef.Setting = MapDef.Setting.SHAFT
var _clock: float = 0.0
var _sky: MeshInstance3D
var _sky_material: ShaderMaterial
var _clouds: MultiMeshInstance3D
var _cloud_material: ShaderMaterial
var _spires: MultiMeshInstance3D
var _shafts: MeshInstance3D
var _bubbles: MultiMeshInstance3D
var _motes: MultiMeshInstance3D
var _cloud_seeds: PackedVector3Array = PackedVector3Array()
var _mote_seeds: PackedVector3Array = PackedVector3Array()
var _bubble_seeds: PackedVector3Array = PackedVector3Array()


func _ready() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	_sky_material = _shader_material(SKY_SHADER)
	_sky = _quad(Vector2(190.0, 95.0), -44.0, _sky_material)
	_shafts = _quad(Vector2(13.0, 34.0), -1.6, _shader_material(SHAFTS_SHADER))

	_cloud_material = _shader_material(CLOUD_SHADER)
	_cloud_material.set_shader_parameter("top", Color(1.0, 0.83, 0.74))
	_cloud_material.set_shader_parameter("base", Color(0.74, 0.42, 0.6))
	_clouds = _layer(MeshLib.first_mesh(CLOUD), CLOUDS, _cloud_material, false)
	for i: int in CLOUDS:
		# Evenly spread heights; x alternates sides so the climb stays readable.
		var depth: float = rng.randf_range(-36.0, -14.0)
		_cloud_seeds.append(Vector3(rng.randf_range(-34.0, 34.0), CLOUD_SPAN * i / CLOUDS, depth))

	var tower: ShaderMaterial = _shader_material(CLOUD_SHADER)
	tower.set_shader_parameter("top", Color(0.6, 0.34, 0.52))
	tower.set_shader_parameter("base", Color(0.47, 0.25, 0.46))
	_spires = _layer(MeshLib.first_mesh(SPIRE), SPIRES, tower, false)
	for i: int in SPIRES:
		var x: float = lerpf(-46.0, 46.0, i / (SPIRES - 1.0)) + rng.randf_range(-2.5, 2.5)
		var size: float = rng.randf_range(0.8, 1.35)
		_spires.multimesh.set_instance_transform(i, Transform3D(
				Basis.from_scale(Vector3(size, 1.0, size)), Vector3(x, rng.randf_range(-7.0, 7.0), -39.0)))
	_spires.multimesh.visible_instance_count = SPIRES

	_bubbles = _layer(MeshLib.unit_sphere(_shader_material(BUBBLE_SHADER), 10, 6), BUBBLES, null, true)
	for i: int in BUBBLES:
		_bubble_seeds.append(Vector3(rng.randf_range(-5.7, 5.7), rng.randf_range(0.0, BUBBLE_SPAN), rng.randf_range(-2.0, 1.3)))
		_bubbles.multimesh.set_instance_color(i, Color(0.5, 0.95, 1.0))
	_build_motes(rng)


func _build_motes(rng: RandomNumberGenerator) -> void:
	var frost: StandardMaterial3D = StandardMaterial3D.new()
	frost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	frost.vertex_color_use_as_albedo = true
	var flake: BoxMesh = BoxMesh.new()
	flake.size = Vector3(0.12, 0.12, 0.03)
	_motes = _layer(flake, MOTES, frost, true)
	for i: int in MOTES:
		_mote_seeds.append(Vector3(rng.randf_range(-8.0, 8.0), rng.randf_range(0.0, BUBBLE_SPAN), rng.randf_range(-2.2, 1.2)))
		_motes.multimesh.set_instance_color(i, Color(0.62, 0.93, 1.0).lerp(Color.WHITE, rng.randf()))


func set_map(map: MapDef) -> void:
	_theme = map.theme
	_sky.visible = _theme == MapDef.Setting.SKY
	_clouds.visible = _sky.visible
	_spires.visible = _sky.visible
	_shafts.visible = _theme == MapDef.Setting.TRENCH
	_bubbles.visible = _shafts.visible
	_motes.visible = _theme == MapDef.Setting.CRYO


func follow(view_y: float, flash: float, delta: float) -> void:
	_clock += delta
	match _theme:
		MapDef.Setting.SKY:
			_follow_sky(view_y, flash)
		MapDef.Setting.TRENCH:
			_shafts.position.y = view_y
			_rise_bubbles(view_y)
		MapDef.Setting.CRYO:
			_drift_frost(view_y)


func _follow_sky(view_y: float, flash: float) -> void:
	_sky.position.y = view_y
	_sky_material.set_shader_parameter("altitude", clampf(view_y / NIGHT_AT, 0.0, 1.0))
	_sky_material.set_shader_parameter("flash", flash)
	_cloud_material.set_shader_parameter("flash", flash * 0.6)
	# Towers sink slowly, as if they were kilometres away.
	_spires.position.y = view_y * 0.9 - 4.0
	for i: int in CLOUDS:
		var at: Vector3 = _cloud_seeds[i]
		var x: float = wrapf(at.x + _clock * (0.25 + 0.03 * i), -44.0, 44.0)
		var y: float = view_y + wrapf(at.y - view_y * 0.45, -CLOUD_SPAN * 0.5, CLOUD_SPAN * 0.5)
		var size: float = 1.5 + 0.9 * fposmod(i * 0.618, 1.0)
		_clouds.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(size * 1.35, size * 0.8, size)), Vector3(x, y, at.z)))
	_clouds.multimesh.visible_instance_count = CLOUDS


func _rise_bubbles(view_y: float) -> void:
	for i: int in BUBBLES:
		var at: Vector3 = _bubble_seeds[i]
		var y: float = view_y + wrapf(at.y + _clock * (0.9 + 0.05 * i) - view_y, -BUBBLE_SPAN * 0.5, BUBBLE_SPAN * 0.5)
		var x: float = at.x + sin(_clock * 1.7 + i) * 0.18
		var size: float = 0.1 + 0.2 * fposmod(i * 0.618, 1.0)
		_bubbles.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3(x, y, at.z)))
	_bubbles.multimesh.visible_instance_count = BUBBLES


func _drift_frost(view_y: float) -> void:
	for i: int in MOTES:
		var at: Vector3 = _mote_seeds[i]
		var y: float = view_y + wrapf(at.y - _clock * (0.35 + 0.02 * i) - view_y, -BUBBLE_SPAN * 0.5, BUBBLE_SPAN * 0.5)
		var x: float = at.x + sin(_clock * 0.6 + i * 1.7) * 0.7
		var turn: Basis = Basis(Vector3(0.6, 0.8, 0.0), _clock * 1.3 + i).scaled(Vector3.ONE * (0.5 + 0.9 * fposmod(i * 0.618, 1.0)))
		_motes.multimesh.set_instance_transform(i, Transform3D(turn, Vector3(x, y, at.z)))
	_motes.multimesh.visible_instance_count = MOTES


func _shader_material(shader: Shader) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	return material


func _quad(size: Vector2, z: float, material: Material) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	quad.material = material
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = quad
	node.position.z = z
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)
	return node


func _layer(mesh: Mesh, amount: int, material: Material, colors: bool) -> MultiMeshInstance3D:
	var node: MultiMeshInstance3D = MeshLib.make_multimesh(mesh, amount, colors)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-90.0, -1.0e5, -60.0), Vector3(180.0, 2.0e5, 80.0))
	add_child(node)
	return node
