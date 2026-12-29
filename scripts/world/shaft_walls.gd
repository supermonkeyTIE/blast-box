class_name ShaftWalls
extends Node3D
## Draws and collides the shaft outline from a ShaftPath. Each wall segment is cut into pieces of
## about 4 m, and one sheared transform per piece bends panel, pillar and frame together, so any
## shape stays in the same few MultiMesh draws and never opens a gap.

const HALF_WIDTH: float = ShaftPath.HALF
const ROW: float = 4.0
const ROWS: int = 11
const BACK_COLUMNS: int = 5
const FRAME_COLUMNS: int = 5
const MAX_PIECES: int = 30
const BACK_Z: float = -2.5
const FRONT_Z: float = 1.5
const MIDDLE_Z: float = (BACK_Z + FRONT_Z) * 0.5
## Colliders reach this far out, so nothing can tunnel through a wall.
const COLLIDER_X: float = 16.0

const PANEL: PackedScene = preload("res://assets/models/wall_panel.glb")
const TRIM: PackedScene = preload("res://assets/models/wall_trim.glb")
const ROCK_PANEL: PackedScene = preload("res://assets/models/env/rock_panel.glb")
const ROCK_TRIM: PackedScene = preload("res://assets/models/env/rock_trim.glb")
const CRYO_PANEL: PackedScene = preload("res://assets/models/env/cryo_panel.glb")
const CRYO_TRIM: PackedScene = preload("res://assets/models/env/cryo_trim.glb")
const SCAFFOLD: PackedScene = preload("res://assets/models/env/scaffold.glb")

var path: ShaftPath

var _map: MapDef
var _back: MultiMeshInstance3D
var _sides: MultiMeshInstance3D
var _trims: MultiMeshInstance3D
var _strips: MultiMeshInstance3D
var _scaffolds: MultiMeshInstance3D
var _panel_meshes: Dictionary[int, Mesh] = {}
var _trim_meshes: Dictionary[int, Mesh] = {}
var _strip_material: StandardMaterial3D = StandardMaterial3D.new()
var _drawn_row: int = -100_000
var _drawn_revision: int = -1
var _collided_revision: int = -1
## Collision shapes in use, by knot number; two per segment.
var _built: Dictionary[int, Array] = {}
var _spare: Array[CollisionShape3D] = []

@onready var _colliders: StaticBody3D = $Colliders


func _ready() -> void:
	_panel_meshes = {
		MapDef.Setting.SHAFT: MeshLib.first_mesh(PANEL),
		MapDef.Setting.TRENCH: MeshLib.first_mesh(ROCK_PANEL),
		MapDef.Setting.CRYO: MeshLib.first_mesh(CRYO_PANEL),
	}
	_trim_meshes = {
		MapDef.Setting.SHAFT: MeshLib.first_mesh(TRIM),
		MapDef.Setting.TRENCH: MeshLib.first_mesh(ROCK_TRIM),
		MapDef.Setting.CRYO: MeshLib.first_mesh(CRYO_TRIM),
	}
	var panel: Mesh = _panel_meshes[MapDef.Setting.SHAFT]
	_back = _layer(panel, BACK_COLUMNS * ROWS, true)
	_sides = _layer(panel, MAX_PIECES * 2 * (2 + FRAME_COLUMNS), true)
	_trims = _layer(_trim_meshes[MapDef.Setting.SHAFT], MAX_PIECES * 2, true)
	# Lit strips in the pillar slots give each map its own accent light.
	var strip: BoxMesh = BoxMesh.new()
	strip.size = Vector3(0.09, 2.4, 0.03)
	_strip_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	strip.material = _strip_material
	_strips = _layer(strip, MAX_PIECES * 2, false)
	_scaffolds = _layer(MeshLib.first_mesh(SCAFFOLD), MAX_PIECES * 2, false)


func set_map(map: MapDef) -> void:
	_map = map
	var open_air: bool = map.theme == MapDef.Setting.SKY
	_back.visible = not open_air
	_sides.visible = not open_air
	_trims.visible = not open_air
	_strips.visible = map.theme == MapDef.Setting.SHAFT
	_scaffolds.visible = open_air
	if not open_air:
		_back.multimesh.mesh = _panel_meshes[map.theme]
		_sides.multimesh.mesh = _panel_meshes[map.theme]
		_trims.multimesh.mesh = _trim_meshes[map.theme]
		_layout_back()
	_strip_material.albedo_color = map.accent
	_drawn_revision = -1


func follow(view_y: float) -> void:
	var row: int = roundi(view_y / ROW)
	if row == _drawn_row and path.revision == _drawn_revision:
		return
	_drawn_row = row
	_drawn_revision = path.revision
	_back.position.y = row * ROW
	_draw_sides(row * ROW - ROWS * ROW * 0.5, row * ROW + ROWS * ROW * 0.5)


## Keeps one convex block per wall segment. Only new segments cost anything.
func sync_colliders() -> void:
	if path.revision == _collided_revision:
		return
	_collided_revision = path.revision
	var last: int = path.first + path.ys.size() - 1
	for id: int in _built.keys():
		if id < path.first or id > last or (_built[id][2] as float) != _segment_top(id - path.first):
			_release(id)
	for i: int in path.ys.size():
		if not _built.has(path.first + i):
			_build(path.first + i, i)


func _segment_top(i: int) -> float:
	return path.ys[i + 1] if i + 1 < path.ys.size() else path.ys[i] + 200.0


func _build(id: int, i: int) -> void:
	var next: int = mini(i + 1, path.ys.size() - 1)
	var bottom: float = path.ys[i]
	var top: float = _segment_top(i)
	var pair: Array = []
	for side: float in [-1.0, 1.0]:
		var walls: PackedFloat32Array = path.lefts if side < 0.0 else path.rights
		var points: PackedVector3Array = PackedVector3Array()
		for z: float in [-4.0, 4.0]:
			points.append(Vector3(walls[i], bottom, z))
			points.append(Vector3(walls[next], top, z))
			points.append(Vector3(side * COLLIDER_X, bottom, z))
			points.append(Vector3(side * COLLIDER_X, top, z))
		var node: CollisionShape3D
		if _spare.is_empty():
			node = CollisionShape3D.new()
			node.shape = ConvexPolygonShape3D.new()
			_colliders.add_child(node)
		else:
			node = _spare.pop_back()
		(node.shape as ConvexPolygonShape3D).points = points
		node.disabled = false
		pair.append(node)
	pair.append(top)
	_built[id] = pair


func _release(id: int) -> void:
	for i: int in 2:
		var node: CollisionShape3D = _built[id][i]
		node.disabled = true
		_spare.append(node)
	_built.erase(id)


func _layout_back() -> void:
	var rocky: float = 1.14 if _map.theme == MapDef.Setting.TRENCH else 1.0
	for i: int in BACK_COLUMNS * ROWS:
		var x: float = (i % BACK_COLUMNS - (BACK_COLUMNS - 1) * 0.5) * 4.0 * rocky
		var y: float = (floori(float(i) / BACK_COLUMNS) - (ROWS - 1) * 0.5) * ROW
		_back.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(rocky, 1.0, 1.0)), Vector3(x, y, BACK_Z)))
		_back.multimesh.set_instance_color(i, _shade(0.7 if _map.theme == MapDef.Setting.CRYO else 0.92))
	_back.multimesh.visible_instance_count = -1


func _draw_sides(bottom: float, top: float) -> void:
	var pieces: int = 0
	for i: int in path.ys.size():
		var from: float = path.ys[i]
		var to: float = path.ys[i + 1] if i + 1 < path.ys.size() else maxf(top, from) + ROW
		if to <= bottom or from >= top:
			continue
		var amount: int = maxi(ceili((to - from) / (ROW + 0.4)), 1)
		var tall: float = (to - from) / amount
		if i + 1 == path.ys.size():
			tall = ROW  # the open end above the last chunk keeps whole panels
		for n: int in amount:
			var y: float = from + tall * n
			if y + tall <= bottom or y >= top or pieces >= MAX_PIECES:
				continue
			_draw_piece(pieces, y, y + tall)
			pieces += 1
	for layer: MultiMeshInstance3D in [_trims, _strips, _scaffolds]:
		layer.multimesh.visible_instance_count = pieces * 2
	_sides.multimesh.visible_instance_count = pieces * 2 * (2 + FRAME_COLUMNS)


## Places everything that belongs to one stretch of wall, on both sides.
func _draw_piece(index: int, y0: float, y1: float) -> void:
	# Sampled just inside the piece, so a corner of the outline never bleeds into it.
	var low: Vector2 = path.span(y0 + 0.001)
	var high: Vector2 = path.span(y1 - 0.001)
	var trench: bool = _map.theme == MapDef.Setting.TRENCH
	var cryo: bool = _map.theme == MapDef.Setting.CRYO
	for s: int in 2:
		var side: float = s * 2.0 - 1.0
		var x0: float = low.x if s == 0 else low.y
		var x1: float = high.x if s == 0 else high.y
		var bend: Transform3D = Transform3D(
				Basis(Vector3.RIGHT, Vector3((x1 - x0) / ROW, (y1 - y0) / ROW, 0.0), Vector3.BACK),
				Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, 0.0))
		var slot: int = index * 2 + s
		if _scaffolds.visible:
			_scaffolds.multimesh.set_instance_transform(slot, bend * Transform3D(Basis(Vector3.UP, PI * (1 - s)), Vector3(0.0, 0.0, MIDDLE_Z)))
			continue
		_trims.multimesh.set_instance_transform(slot, bend * Transform3D(Basis.IDENTITY, Vector3(side * 0.25, 0.0, FRONT_Z)))
		_trims.multimesh.set_instance_color(slot, _shade(1.0))
		_strips.multimesh.set_instance_transform(slot, bend * Transform3D(Basis.IDENTITY, Vector3(side * 0.25, -0.2, FRONT_Z + 0.34)))
		var first: int = slot * (2 + FRAME_COLUMNS)
		var facing: Basis = Basis(Vector3.UP, -side * PI * 0.5)
		if trench:  # uneven rock overlaps the back wall to close the corner
			facing = facing * Basis.from_scale(Vector3(1.32, 1.0, 1.0))
		_put(first, bend * Transform3D(facing, Vector3(0.0, 0.0, MIDDLE_Z)), 1.0)
		# The cryo tube is chamfered; elsewhere this panel hides behind the wall.
		var corner: Basis = Basis(Vector3.UP, -side * PI * 0.25) * Basis.from_scale(Vector3(0.8, 1.0, 1.0))
		_put(first + 1, bend * Transform3D(corner, Vector3(side * (-1.0 if cryo else 3.0), 0.0, BACK_Z + (0.9 if cryo else 0.0))), 0.85)
		for i: int in FRAME_COLUMNS:
			var out: Vector3 = Vector3(side * (2.4 + 4.0 * i), 0.0, FRONT_Z + (0.4 if trench else (0.25 if cryo else 0.0)))
			_put(first + 2 + i, bend * Transform3D(Basis.IDENTITY, out), (0.36 if cryo else 0.45) - 0.07 * i)


func _put(slot: int, at: Transform3D, brightness: float) -> void:
	_sides.multimesh.set_instance_transform(slot, at)
	_sides.multimesh.set_instance_color(slot, _shade(brightness))


func _shade(brightness: float) -> Color:
	return Color(_map.wall_tint * brightness, 1.0)


func _layer(mesh: Mesh, capacity: int, colors: bool) -> MultiMeshInstance3D:
	var node: MultiMeshInstance3D = MeshLib.make_multimesh(mesh, capacity, colors)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
