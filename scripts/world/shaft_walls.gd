class_name ShaftWalls
extends Node3D
## Endless shaft: three MultiMesh draws whose identical rows snap along with the camera.

const HALF_WIDTH: float = 6.0
const ROW: float = 4.0
const ROWS: int = 11
const BACK_Z: float = -2.5
const FRONT_Z: float = 1.5
const COLLIDER_STEP: float = 50.0

const PANEL: PackedScene = preload("res://assets/models/wall_panel.glb")
const TRIM: PackedScene = preload("res://assets/models/wall_trim.glb")
const ROCK_PANEL: PackedScene = preload("res://assets/models/env/rock_panel.glb")
const ROCK_TRIM: PackedScene = preload("res://assets/models/env/rock_trim.glb")
const SCAFFOLD: PackedScene = preload("res://assets/models/env/scaffold.glb")

var _tints: Array[Color] = []
var _slots: Array[Transform3D] = []
var _panels: MultiMeshInstance3D
var _trims: MultiMeshInstance3D
var _strips: MultiMeshInstance3D
var _scaffolds: MultiMeshInstance3D
var _panel_meshes: Array[Mesh] = []
var _trim_meshes: Array[Mesh] = []
var _strip_material: StandardMaterial3D = StandardMaterial3D.new()

@onready var _colliders: StaticBody3D = $Colliders


func _ready() -> void:
	for x: float in [-4.0, 0.0, 4.0]:
		_slots.append(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, BACK_Z)))
		_tints.append(Color.WHITE * 0.92)
	for side: float in [-1.0, 1.0]:
		var middle: float = (BACK_Z + FRONT_Z) * 0.5
		_slots.append(Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3(side * HALF_WIDTH, 0.0, middle)))
		_tints.append(Color.WHITE)
		for i: int in 4:
			_slots.append(Transform3D(Basis.IDENTITY, Vector3(side * (HALF_WIDTH + 2.4 + 4.0 * i), 0.0, FRONT_Z)))
			_tints.append(Color.WHITE * (0.45 - 0.07 * i))

	var panels: MultiMeshInstance3D = MeshLib.make_multimesh(
			MeshLib.first_mesh(PANEL), _slots.size() * ROWS, true)
	var trims: MultiMeshInstance3D = MeshLib.make_multimesh(MeshLib.first_mesh(TRIM), 2 * ROWS, true)
	# Lit strips in the pillar slots give each map its own accent light.
	var strip: BoxMesh = BoxMesh.new()
	strip.size = Vector3(0.09, 2.4, 0.03)
	_strip_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	strip.material = _strip_material
	var strips: MultiMeshInstance3D = MeshLib.make_multimesh(strip, 2 * ROWS)
	strips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(strips)
	trims.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panels.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(panels)
	add_child(trims)
	for row: int in ROWS:
		var lift: Vector3 = Vector3.UP * ROW * (row - (ROWS - 1) * 0.5)
		for side: int in 2:
			var x: float = (HALF_WIDTH + 0.25) * (side * 2 - 1)
			trims.multimesh.set_instance_transform(row * 2 + side,
					Transform3D(Basis.IDENTITY, lift + Vector3(x, 0.0, FRONT_Z)))
			strips.multimesh.set_instance_transform(row * 2 + side,
					Transform3D(Basis.IDENTITY, lift + Vector3(x, -0.2, FRONT_Z + 0.34)))
	panels.multimesh.visible_instance_count = -1
	trims.multimesh.visible_instance_count = -1
	strips.multimesh.visible_instance_count = -1
	_panels = panels
	_trims = trims
	_strips = strips
	_panel_meshes = [panels.multimesh.mesh, MeshLib.first_mesh(ROCK_PANEL)]
	_trim_meshes = [trims.multimesh.mesh, MeshLib.first_mesh(ROCK_TRIM)]
	_build_scaffolds()


## Rock faces are uneven, so underwater the inner panels overlap to close the corners.
func _place_panels(rocky: bool) -> void:
	for i: int in _panels.multimesh.instance_count:
		var slot: Transform3D = _slots[i % _slots.size()]
		if rocky and i % _slots.size() < 3:
			slot = Transform3D(Basis.from_scale(Vector3(1.14, 1.0, 1.0)), slot.origin * Vector3(1.14, 1.0, 1.0))
		elif rocky and is_zero_approx(slot.basis.x.x):
			slot.basis = slot.basis * Basis.from_scale(Vector3(1.32, 1.0, 1.0))
		_panels.multimesh.set_instance_transform(i, slot.translated(Vector3.UP * ROW * (floori(float(i) / _slots.size()) - (ROWS - 1) * 0.5)))


## Open steel towers stand in for the side walls on the open-air map.
func _build_scaffolds() -> void:
	_scaffolds = MeshLib.make_multimesh(MeshLib.first_mesh(SCAFFOLD), 2 * ROWS)
	_scaffolds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_scaffolds)
	for row: int in ROWS:
		var y: float = ROW * (row - (ROWS - 1) * 0.5)
		for side: int in 2:
			var at: Vector3 = Vector3(HALF_WIDTH * (side * 2 - 1), y, (BACK_Z + FRONT_Z) * 0.5)
			_scaffolds.multimesh.set_instance_transform(row * 2 + side, Transform3D(Basis(Vector3.UP, PI * (1 - side)), at))
	_scaffolds.multimesh.visible_instance_count = -1


func set_map(map: MapDef) -> void:
	var open_air: bool = map.theme == MapDef.Setting.SKY
	var rock: int = 1 if map.theme == MapDef.Setting.TRENCH else 0
	_panels.visible = not open_air
	_trims.visible = not open_air
	_strips.visible = map.theme == MapDef.Setting.SHAFT
	_scaffolds.visible = open_air
	_panels.multimesh.mesh = _panel_meshes[rock]
	_place_panels(rock == 1)
	_trims.multimesh.mesh = _trim_meshes[rock]
	for i: int in _panels.multimesh.instance_count:
		var shade: Color = _tints[i % _tints.size()] * map.wall_tint
		_panels.multimesh.set_instance_color(i, Color(shade, 1.0))
	for i: int in _trims.multimesh.instance_count:
		_trims.multimesh.set_instance_color(i, Color(map.wall_tint, 1.0))
	_strip_material.albedo_color = map.accent


func follow(view_y: float) -> void:
	position.y = snappedf(view_y, ROW)


func follow_colliders(player_y: float) -> void:
	var target: float = snappedf(player_y, COLLIDER_STEP)
	if not is_equal_approx(_colliders.position.y, target):
		_colliders.position.y = target
