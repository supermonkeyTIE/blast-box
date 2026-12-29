class_name Crate
extends Obstacle
## Breakable trigger volume: the player ploughs straight through it.
## A powered crate glows, pulses and also grants a powerup.

signal smashed(crate: Crate)

const POWERED: PackedScene = preload("res://assets/models/crate_power.glb")
const GLOW_SHADER: Shader = preload("res://assets/shaders/glow_quad.gdshader")

static var _plain_mesh: Mesh
static var _powered_mesh: Mesh
static var _halo_mesh: QuadMesh

var powered: bool = false

var _clock: float = 0.0
var _halo: MeshInstance3D

@onready var _model: Node3D = $Model
@onready var _view: MeshInstance3D = _model as MeshInstance3D if _model is MeshInstance3D else _model.find_children("*", "MeshInstance3D", true, false)[0]


func _ready() -> void:
	(self as CollisionObject3D as Area3D).body_entered.connect(_on_body_entered)
	set_process(false)
	if _powered_mesh == null:
		_plain_mesh = _view.mesh
		_powered_mesh = MeshLib.first_mesh(POWERED)
		_halo_mesh = QuadMesh.new()
		_halo_mesh.size = Vector2.ONE * 3.6
		var glow: ShaderMaterial = ShaderMaterial.new()
		glow.shader = GLOW_SHADER
		glow.set_shader_parameter("tint", Color(1.0, 0.78, 0.2))
		glow.set_shader_parameter("power", 0.75)
		_halo_mesh.material = glow


func set_powered(value: bool) -> void:
	powered = value
	_view.mesh = _powered_mesh if value else _plain_mesh
	_model.scale = Vector3.ONE
	if value and _halo == null:
		_halo = MeshInstance3D.new()
		_halo.mesh = _halo_mesh
		_halo.position.z = -0.75
		_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_halo)
	if _halo != null:
		_halo.visible = value
	set_process(value)


func smash() -> void:
	if not active:
		return
	active = false
	visible = false
	set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)
	smashed.emit(self)


func _process(delta: float) -> void:
	_clock += delta
	var beat: float = 0.5 + 0.5 * sin(_clock * 5.0)
	_model.scale = Vector3.ONE * (1.0 + 0.09 * beat)
	_halo.scale = Vector3.ONE * (0.85 + 0.3 * beat)


func _on_body_entered(_body: Node3D) -> void:
	smash()
