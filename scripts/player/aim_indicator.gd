class_name AimIndicator
extends Node3D
## Arrow, shell pips, slow-mo meter and recoil preview dots that hover around the player.

const DOTS: int = 14
const DOT_STEP: float = 0.055

@export var player: Player
@export var visual: PlayerVisual
@export var time_fx: TimeFx
@export var aim_input: AimInput

var path: ShaftPath

## Pulses the arrow to invite the first aim.
var coaching: bool = false

var _pip_pop: float = 0.0
var _pip_shake: float = 0.0
var _clock: float = 0.0
var _dots: MultiMeshInstance3D
var _pips: Array[MeshInstance3D] = []
var _lit: StandardMaterial3D = _flat(Color("ffd23c"))
var _spent: StandardMaterial3D = _flat(Color("39435a"))

@onready var _arrow: Node3D = $Arrow
@onready var _pip_root: Node3D = $Pips
@onready var _meter: MeshInstance3D = $Meter


func _ready() -> void:
	for child: Node in _pip_root.get_children():
		_pips.append(child as MeshInstance3D)
	layout_pips()
	for mesh: Node in _arrow.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_meter.material_override = _flat(Color("14e3f2"))
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.1
	sphere.height = 0.2
	sphere.radial_segments = 8
	sphere.rings = 4
	sphere.material = _flat(Color("fff1c4"))
	_dots = MeshLib.make_multimesh(sphere, DOTS)
	_dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dots.top_level = true
	add_child(_dots)
	player.shells_changed.connect(_on_shells_changed)
	player.dry_fired.connect(func() -> void: _pip_shake = 1.0)
	_on_shells_changed(player.shells)


## Shows one pip per shell the player can carry.
func layout_pips() -> void:
	for i: int in _pips.size():
		_pips[i].visible = i < player.max_shells
		_pips[i].position.x = (i - (player.max_shells - 1) * 0.5) * 0.36
	_on_shells_changed(player.shells)


func _process(delta: float) -> void:
	visible = player.visible
	if not visible:
		return
	var real: float = TimeFx.real_delta(delta)
	_clock += real
	_pip_pop = maxf(_pip_pop - real * 5.0, 0.0)
	_pip_shake = maxf(_pip_shake - real * 3.0, 0.0)
	global_position = visual.global_position

	var aim: Vector3 = aim_input.direction
	var armed: bool = player.shells > 0
	var size: float = (1.15 + 0.08 * sin(_clock * 9.0)) if aim_input.holding else 0.95
	var reach: float = 1.05
	if coaching and not aim_input.holding:
		var beat: float = 0.5 + 0.5 * sin(_clock * 5.0)
		size = lerpf(0.95, 1.3, beat)
		reach = lerpf(1.05, 1.25, beat)
	_arrow.position = aim * reach + Vector3(0.0, 0.0, 0.3)
	_arrow.basis = Basis(Vector3.BACK, atan2(aim.y, aim.x) - PI * 0.5).scaled(
			Vector3.ONE * (size if armed else 0.5))

	_pip_root.position.x = sin(_clock * 50.0) * _pip_shake * 0.14
	_pip_root.scale = Vector3.ONE * (1.0 + _pip_pop * 0.6)

	var slow: bool = time_fx.is_slow()
	_meter.visible = slow
	_meter.scale.x = maxf(time_fx.budget / time_fx.max_budget, 0.01)
	_update_dots(aim, armed and aim_input.holding)


func _update_dots(aim: Vector3, show_dots: bool) -> void:
	var count: int = 0
	if show_dots:
		var velocity: Vector3 = player.predict_velocity(aim)
		var gravity: float = player.gravity_strength()
		for i: int in DOTS:
			var t: float = DOT_STEP * (i + 1.5)
			var at: Vector3 = global_position + Player.flight_offset(velocity, gravity, player.linear_damp, t)
			var span: Vector2 = path.span(at.y)
			if at.x < span.x + Player.HALF_SIZE or at.x > span.y - Player.HALF_SIZE:
				break
			var dot: Basis = Basis.from_scale(Vector3.ONE * (1.0 - 0.055 * i))
			_dots.multimesh.set_instance_transform(i, Transform3D(dot, at))
			count += 1
	_dots.multimesh.visible_instance_count = count


func _on_shells_changed(count: int) -> void:
	_pip_pop = 1.0
	for i: int in _pips.size():
		_pips[i].material_override = _lit if i < count else _spent


static func _flat(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material
