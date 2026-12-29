class_name Wind
extends Node3D
## Periodic sideways gusts. Streaks drift in first as a warning, then the push begins.
## Runs on its own timeline, so the push can be predicted ahead of time.

signal warned

enum Phase { CALM, WARNING, GUST }

const STREAKS: int = 26
const WARNING_TIME: float = 1.1
const GUST_TIME: float = 2.0
const SPAN: Vector2 = Vector2(17.0, 11.0)
const STREAK_SHADER: Shader = preload("res://assets/shaders/streak.gdshader")

## Sideways acceleration of a full gust; zero switches the wind off.
var strength: float = 0.0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var phase: Phase = Phase.CALM
var side: float = 1.0

var _left: float = 3.0
var _shown: float = 0.0
var _offsets: PackedVector3Array = PackedVector3Array()
var _material: ShaderMaterial = ShaderMaterial.new()
var _view: MultiMeshInstance3D


func _ready() -> void:
	rng.randomize()
	_material.shader = STREAK_SHADER
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(3.6, 0.09)
	quad.material = _material
	_view = MeshLib.make_multimesh(quad, STREAKS)
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_view)
	for i: int in STREAKS:
		_offsets.append(Vector3(randf_range(-SPAN.x, SPAN.x), randf_range(-SPAN.y, SPAN.y), randf_range(-1.8, 2.2)))


func reset() -> void:
	phase = Phase.CALM
	_left = rng.randf_range(3.0, 4.5)
	_shown = 0.0
	_view.visible = false


func warm_up(warmup: ShaderWarmup) -> void:
	warmup.add(_view.multimesh.mesh, null, true)


func step(delta: float) -> void:
	if strength <= 0.0:
		return
	_left -= delta
	if _left > 0.0:
		return
	match phase:
		Phase.CALM:
			phase = Phase.WARNING
			side = -1.0 if rng.randf() < 0.5 else 1.0
			_left = WARNING_TIME
			warned.emit()
		Phase.WARNING:
			phase = Phase.GUST
			_left = GUST_TIME
		Phase.GUST:
			phase = Phase.CALM
			_left = rng.randf_range(4.0, 6.5)


## Sideways acceleration `ahead` seconds from now.
func push(ahead: float = 0.0) -> float:
	var start: float = _left if phase == Phase.WARNING else 0.0
	var end: float = start + GUST_TIME if phase == Phase.WARNING else _left
	if strength <= 0.0 or phase == Phase.CALM or ahead < start or ahead >= end:
		return 0.0
	return side * strength


## Moves the streaks through the view.
func follow(view_y: float, delta: float) -> void:
	var target: float = 0.0
	if strength > 0.0:
		target = [0.0, 0.3, 0.6][phase]
	_shown = move_toward(_shown, target, delta * 1.6)
	_view.visible = _shown > 0.0
	if not _view.visible:
		return
	_material.set_shader_parameter("strength", _shown)
	var speed: float = side * (34.0 if phase == Phase.GUST else 20.0)
	for i: int in STREAKS:
		var at: Vector3 = _offsets[i]
		at.x = wrapf(at.x + speed * (0.7 + 0.6 * fposmod(i * 0.37, 1.0)) * delta, -SPAN.x, SPAN.x)
		_offsets[i] = at
		# World-anchored height, wrapped around the camera.
		var y: float = view_y + wrapf(at.y - view_y, -SPAN.y, SPAN.y)
		_view.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(at.x, y, at.z)))
	_view.multimesh.visible_instance_count = STREAKS
