class_name ShaftWalls
extends Node3D
## Endless shaft: two MultiMesh draws whose identical rows snap along with the camera.

const HALF_WIDTH: float = 6.0
const ROW: float = 4.0
const ROWS: int = 11
const BACK_Z: float = -2.5
const FRONT_Z: float = 1.5
const COLLIDER_STEP: float = 50.0

const PANEL: PackedScene = preload("res://assets/models/wall_panel.glb")
const TRIM: PackedScene = preload("res://assets/models/wall_trim.glb")

@onready var _colliders: StaticBody3D = $Colliders


func _ready() -> void:
	var slots: Array[Transform3D] = []
	var tints: Array[Color] = []
	for x: float in [-4.0, 0.0, 4.0]:
		slots.append(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, BACK_Z)))
		tints.append(Color.WHITE * 0.78)
	for side: float in [-1.0, 1.0]:
		var middle: float = (BACK_Z + FRONT_Z) * 0.5
		slots.append(Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3(side * HALF_WIDTH, 0.0, middle)))
		tints.append(Color.WHITE)
		for i: int in 4:
			slots.append(Transform3D(Basis.IDENTITY, Vector3(side * (HALF_WIDTH + 2.4 + 4.0 * i), 0.0, FRONT_Z)))
			tints.append(Color.WHITE * (0.45 - 0.07 * i))

	var panels: MultiMeshInstance3D = MeshLib.make_multimesh(
			MeshLib.first_mesh(PANEL), slots.size() * ROWS, true)
	var trims: MultiMeshInstance3D = MeshLib.make_multimesh(MeshLib.first_mesh(TRIM), 2 * ROWS)
	trims.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panels.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(panels)
	add_child(trims)
	var n: int = 0
	for row: int in ROWS:
		var lift: Vector3 = Vector3.UP * ROW * (row - (ROWS - 1) * 0.5)
		for i: int in slots.size():
			panels.multimesh.set_instance_transform(n, slots[i].translated(lift))
			panels.multimesh.set_instance_color(n, Color(tints[i], 1.0))
			n += 1
		for side: int in 2:
			var x: float = (HALF_WIDTH + 0.25) * (side * 2 - 1)
			trims.multimesh.set_instance_transform(row * 2 + side,
					Transform3D(Basis.IDENTITY, lift + Vector3(x, 0.0, FRONT_Z)))
	panels.multimesh.visible_instance_count = -1
	trims.multimesh.visible_instance_count = -1


func follow(view_y: float) -> void:
	position.y = snappedf(view_y, ROW)


func follow_colliders(player_y: float) -> void:
	var target: float = snappedf(player_y, COLLIDER_STEP)
	if not is_equal_approx(_colliders.position.y, target):
		_colliders.position.y = target
