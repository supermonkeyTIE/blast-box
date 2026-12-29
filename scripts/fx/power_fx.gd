class_name PowerFx
extends Node3D
## Shield bubble, pickup bursts and rocket exhaust. One sphere and one MultiMesh of sparks,
## created once and reused.

const CAPACITY: int = 96
const LIFETIME: float = 0.65
const BUBBLE_SIZE: float = 2.1
const SHIELD_SHADER: Shader = preload("res://assets/shaders/shield.gdshader")

var _shield: MeshInstance3D = MeshInstance3D.new()
var _shield_material: ShaderMaterial = ShaderMaterial.new()
var _shield_on: bool = false
## Counts down while a spent shield swells and fades.
var _pop: float = 0.0
var _size: float = 0.0
var _view: MultiMeshInstance3D
var _pos: PackedVector3Array = PackedVector3Array()
var _vel: PackedVector3Array = PackedVector3Array()
var _age: PackedFloat32Array = PackedFloat32Array()
var _color: PackedColorArray = PackedColorArray()
var _next: int = 0


func _ready() -> void:
	_shield_material.shader = SHIELD_SHADER
	_shield.mesh = MeshLib.unit_sphere(_shield_material, 20, 10)
	_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield.visible = false
	add_child(_shield)
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	var spark: BoxMesh = BoxMesh.new()
	spark.size = Vector3.ONE * 0.24
	spark.material = glow
	_view = MeshLib.make_multimesh(spark, CAPACITY, true)
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_view)
	_pos.resize(CAPACITY)
	_vel.resize(CAPACITY)
	_color.resize(CAPACITY)
	_age.resize(CAPACITY)
	_age.fill(LIFETIME)


func warm_up(warmup: ShaderWarmup) -> void:
	warmup.add(_shield.mesh, null, false)
	warmup.add(_view.multimesh.mesh, null, true)


func clear() -> void:
	_age.fill(LIFETIME)
	_shield_on = false
	_pop = 0.0
	_shield.visible = false


func show_shield() -> void:
	_shield_on = true
	_size = 0.2


func pop_shield() -> void:
	_shield_on = false
	_pop = 1.0
	burst(_shield.position, Powerups.COLORS[Powerups.Kind.SHIELD])


func burst(at: Vector3, color: Color) -> void:
	for i: int in 22:
		var angle: float = TAU * i / 22.0
		var out: Vector3 = Vector3(cos(angle), sin(angle), randf_range(0.0, 0.5))
		_emit(at + out * 0.5, out * randf_range(6.0, 11.0), color.lerp(Color.WHITE, 0.6 * float(i % 3 == 0)))


## Call every physics step of a rocket flight.
func exhaust(at: Vector3) -> void:
	for i: int in 2:
		_emit(at + Vector3(randf_range(-0.3, 0.3), -0.7, 0.0), Vector3(randf_range(-2.5, 2.5), randf_range(-9.0, -5.0), 0.0),
				Color("ffd23c").lerp(Color("ff5a1a"), randf()))


func follow(at: Vector3, delta: float) -> void:
	_pop = maxf(_pop - delta * 3.5, 0.0)
	_shield.visible = _shield_on or _pop > 0.0
	if _shield.visible:
		_size = move_toward(_size, 1.0, delta * 5.0)
		_shield.position = at
		_shield.scale = Vector3.ONE * BUBBLE_SIZE * (_size if _shield_on else 1.0 + (1.0 - _pop) * 0.9)
		_shield_material.set_shader_parameter("power", 1.0 if _shield_on else _pop)
	var shown: int = 0
	for i: int in CAPACITY:
		if _age[i] >= LIFETIME:
			continue
		_age[i] += delta
		_vel[i] *= exp(-3.0 * delta)
		_pos[i] += _vel[i] * delta
		var size: float = maxf(1.0 - _age[i] / LIFETIME, 0.01)
		var turn: Basis = Basis(Vector3.BACK, _age[i] * 9.0 + i).scaled(Vector3.ONE * size)
		_view.multimesh.set_instance_transform(shown, Transform3D(turn, _pos[i]))
		_view.multimesh.set_instance_color(shown, _color[i])
		shown += 1
	_view.multimesh.visible_instance_count = shown


func _emit(at: Vector3, velocity: Vector3, color: Color) -> void:
	_pos[_next] = at
	_vel[_next] = velocity
	_age[_next] = 0.0
	_color[_next] = color
	_next = (_next + 1) % CAPACITY
