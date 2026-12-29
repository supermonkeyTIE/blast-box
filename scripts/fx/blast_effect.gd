class_name BlastEffect
extends Node3D
## One pooled muzzle blast, fully described by a BlastStyle.

var _style: BlastStyle
var _flash_age: float = 1.0
var _flash_material: ShaderMaterial

@onready var _flash: MeshInstance3D = $Flash
@onready var _sparks: CPUParticles3D = $Sparks
@onready var _puffs: CPUParticles3D = $Puffs


func _ready() -> void:
	_flash_material = _flash.material_override
	_flash.visible = false
	set_process(false)


func play(style: BlastStyle, origin: Vector3, direction: Vector3) -> void:
	if style != _style:
		_apply_style(style)
	global_position = origin
	_sparks.direction = direction
	_puffs.direction = direction
	_sparks.restart()
	_puffs.restart()
	_flash.position = direction * 0.35
	_flash.visible = true
	_flash_age = 0.0
	set_process(true)
	_process(0.0)


func _process(delta: float) -> void:
	_flash_age += delta
	var t: float = _flash_age / _style.flash_time
	if t >= 1.0:
		_flash.visible = false
		set_process(false)
		return
	_flash.scale = Vector3.ONE * _style.flash_size * (0.6 + 0.4 * sqrt(t))
	_flash_material.set_shader_parameter("power", 1.5 * (1.0 - t))


func _apply_style(style: BlastStyle) -> void:
	_style = style
	_flash_material.set_shader_parameter("tint", style.flash_color)
	_sparks.mesh = style.spark_mesh
	_sparks.amount = style.spark_amount
	_sparks.lifetime = style.spark_lifetime
	_sparks.color_ramp = style.spark_ramp
	_sparks.spread = style.spark_spread
	_sparks.initial_velocity_min = style.spark_speed.x
	_sparks.initial_velocity_max = style.spark_speed.y
	_sparks.gravity = style.spark_gravity
	_sparks.damping_min = style.spark_damping
	_sparks.damping_max = style.spark_damping
	_sparks.angular_velocity_max = style.spark_spin
	_puffs.mesh = style.puff_mesh
	_puffs.amount = style.puff_amount
	_puffs.lifetime = style.puff_lifetime
	_puffs.color_ramp = style.puff_ramp
	_puffs.spread = style.puff_spread
	_puffs.initial_velocity_min = style.puff_speed.x
	_puffs.initial_velocity_max = style.puff_speed.y
	_puffs.gravity = style.puff_gravity
