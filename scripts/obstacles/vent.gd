class_name Vent
extends Obstacle
## Cold-air vent behind the play plane. It breathes on a fixed beat: calm, a warning of thin
## streaks, then a column of air that carries the player up. The beat can be predicted.

signal blew(vent: Vent)

const HALF_WIDTH: float = 1.5
const CALM_TIME: float = 1.5
const WARNING_TIME: float = 0.9
const BLOW_TIME: float = 2.6
const PERIOD: float = CALM_TIME + WARNING_TIME + BLOW_TIME
const LIFT: float = 48.0
const TOP_SPEED: float = 13.0
const STREAKS: int = 22
const STREAK_SHADER: Shader = preload("res://assets/shaders/streak.gdshader")

static var _quad: QuadMesh

var column: float = 8.0
var clock: float = 0.0

var _shown: float = 0.0
var _view: MultiMeshInstance3D
var _material: ShaderMaterial = ShaderMaterial.new()


func _ready() -> void:
	_material.shader = STREAK_SHADER
	_material.set_shader_parameter("tint", Color(0.5, 1.0, 1.0))
	_view = MeshLib.make_multimesh(streak_mesh(), STREAKS)
	_view.material_override = _material
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_view)


static func streak_mesh() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(2.6, 0.27)
	return _quad


func set_column(height: float, start: float) -> void:
	column = height
	clock = start
	_shown = 0.0


func is_blowing(ahead: float = 0.0) -> bool:
	return fposmod(clock + ahead, PERIOD) >= CALM_TIME + WARNING_TIME


## Upward acceleration for a box at `at` moving at `speed_y`, `ahead` seconds from now.
func lift(at: Vector3, speed_y: float, ahead: float = 0.0) -> float:
	var offset: Vector3 = at - position
	if absf(offset.x) > HALF_WIDTH or offset.y < 0.0 or offset.y > column or not is_blowing(ahead):
		return 0.0
	return LIFT * clampf((TOP_SPEED - speed_y) / 6.0, 0.0, 1.0)


## Air never blocks anything.
func clearance() -> float:
	return -9.0


func blocks_coin(_offset: Vector3) -> bool:
	return false


func _physics_process(delta: float) -> void:
	var was_blowing: bool = is_blowing()
	clock += delta
	if is_blowing() and not was_blowing:
		blew.emit(self)


func _process(delta: float) -> void:
	var beat: float = fposmod(clock, PERIOD)
	var blowing: bool = beat >= CALM_TIME + WARNING_TIME
	_shown = move_toward(_shown, 1.0 if blowing else (0.6 if beat >= CALM_TIME else 0.0), delta * 2.4)
	_view.visible = _shown > 0.0
	if not _view.visible:
		return
	_material.set_shader_parameter("strength", _shown)
	var speed: float = 15.0 if blowing else 5.0
	for i: int in STREAKS:
		var spread: float = fposmod(i * 0.618, 1.0)
		var y: float = fposmod(clock * speed * (0.75 + 0.5 * spread) + i * 1.7, column)
		var size: float = (1.0 if blowing else 0.45) * minf(minf(y, column - y) + 0.1, 1.0)
		var turn: Basis = Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(Vector3(size, 1.0, 1.0))
		var at: Vector3 = Vector3(lerpf(-1.3, 1.3, fposmod(i * 0.382, 1.0)), y, lerpf(-1.6, 1.1, spread))
		_view.multimesh.set_instance_transform(i, Transform3D(turn, at))
	_view.multimesh.visible_instance_count = STREAKS
