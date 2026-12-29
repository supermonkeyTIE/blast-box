class_name FlightTrail
extends Node3D
## The equipped trail: one MultiMesh draw fed from fixed arrays, so it never allocates in a run.

const CAPACITY: int = 128
const BEHIND: float = -0.35
const BUBBLE_SHADER: Shader = preload("res://assets/shaders/bubble.gdshader")

var style: TrailDef

var _pos: PackedVector3Array = PackedVector3Array()
var _from: PackedVector3Array = PackedVector3Array()
var _vel: PackedVector3Array = PackedVector3Array()
var _tint: PackedColorArray = PackedColorArray()
var _scale: PackedFloat32Array = PackedFloat32Array()
var _age: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
var _last: Vector3 = Vector3.ZERO
var _emitting: bool = false
var _view: MultiMeshInstance3D
var _meshes: Dictionary[int, Mesh] = {}


func _ready() -> void:
	_pos.resize(CAPACITY)
	_from.resize(CAPACITY)
	_vel.resize(CAPACITY)
	_tint.resize(CAPACITY)
	_scale.resize(CAPACITY)
	_age.resize(CAPACITY)
	_build_meshes()
	_view = MeshLib.make_multimesh(_meshes[TrailDef.Shape.PUFF], CAPACITY, true)
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_view)
	clear()


func equip(value: TrailDef) -> void:
	if value == style:
		return
	style = value
	_view.multimesh.mesh = _meshes[style.shape]
	clear()


func clear() -> void:
	_age.fill(1.0e6)
	_emitting = false
	_view.multimesh.visible_instance_count = 0


## Call every frame. Drops pieces along the way since the last call while `active`.
func follow(at: Vector3, active: bool, delta: float) -> void:
	at.z += BEHIND
	# A jump this long is a respawn, not flight.
	if active and _emitting and at.distance_to(_last) < 6.0:
		while at.distance_to(_last) >= style.spacing:
			var from: Vector3 = _last
			_last = _last.move_toward(at, style.spacing)
			_emit(from, _last)
	else:
		_last = at
	_emitting = active
	_draw(delta)


func warm_up(warmup: ShaderWarmup) -> void:
	warmup.add(_view.multimesh.mesh, null, true)


func live_count() -> int:
	return _view.multimesh.visible_instance_count


func _emit(from: Vector3, to: Vector3) -> void:
	var loose: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-0.6, 0.2))
	_from[_next] = from
	_pos[_next] = to if style.shape == TrailDef.Shape.RIBBON else to + loose * style.scatter
	_vel[_next] = loose * style.drift
	_tint[_next] = style.tints.sample(randf()) if style.tints != null else Color.WHITE
	_scale[_next] = randf_range(1.0 - style.size_jitter, 1.0 + style.size_jitter)
	_age[_next] = 0.0
	_next = (_next + 1) % CAPACITY


func _draw(delta: float) -> void:
	var multimesh: MultiMesh = _view.multimesh
	var shown: int = 0
	for i: int in CAPACITY:
		if _age[i] >= style.lifetime:
			continue
		_age[i] += delta
		var life: float = minf(_age[i] / style.lifetime, 1.0)
		var size: float = maxf(lerpf(style.size.x, style.size.y, life) * _scale[i], 0.001)
		if style.shape == TrailDef.Shape.RIBBON:
			multimesh.set_instance_transform(shown, _segment(_from[i], _pos[i], size))
		else:
			_vel[i].y += style.gravity * delta
			_pos[i] += _vel[i] * delta
			var turn: Basis = Basis(Vector3.BACK, style.spin * _age[i] + i)
			multimesh.set_instance_transform(shown, Transform3D(turn.scaled(Vector3.ONE * size), _pos[i]))
		multimesh.set_instance_color(shown, style.ramp.sample(life) * _tint[i])
		shown += 1
	multimesh.visible_instance_count = shown


## Unit box stretched from `a` to `b`, overlapping its neighbours a little.
func _segment(a: Vector3, b: Vector3, width: float) -> Transform3D:
	var along: Vector3 = b - a
	var turn: Basis = Basis(Vector3.BACK, atan2(along.y, along.x))
	return Transform3D(turn * Basis.from_scale(Vector3(along.length() + width * 0.35, width, 0.05)), (a + b) * 0.5)


func _build_meshes() -> void:
	var flat: StandardMaterial3D = StandardMaterial3D.new()
	flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flat.vertex_color_use_as_albedo = true
	var glossy: ShaderMaterial = ShaderMaterial.new()
	glossy.shader = BUBBLE_SHADER
	_meshes[TrailDef.Shape.PUFF] = MeshLib.unit_sphere(flat, 10, 5)
	_meshes[TrailDef.Shape.BUBBLE] = MeshLib.unit_sphere(glossy, 12, 7)
	var cube: BoxMesh = BoxMesh.new()
	cube.material = flat
	_meshes[TrailDef.Shape.CUBE] = cube
	_meshes[TrailDef.Shape.RIBBON] = cube
