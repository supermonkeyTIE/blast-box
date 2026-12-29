class_name BlastEffect
extends Node3D
## One pooled muzzle blast, fully described by a BlastStyle.

var _style: BlastStyle
var _flash_age: float = 1.0
var _flash_material: ShaderMaterial
var _ring_material: ShaderMaterial

@onready var _flash: MeshInstance3D = $Flash
@onready var _ring: MeshInstance3D = $Ring
@onready var _sparks: CPUParticles3D = $Sparks
@onready var _puffs: CPUParticles3D = $Puffs


func _ready() -> void:
	_flash_material = _flash.material_override
	_ring_material = _ring.material_override
	_flash.visible = false
	_ring.visible = false
	set_process(false)


## The particles use local coordinates on purpose: in world space a recycled emitter spawns
## its first particles at the previous blast.
func play(style: BlastStyle, origin: Vector3, direction: Vector3) -> void:
	if style != _style:
		set_style(style)
	global_position = origin
	_sparks.direction = direction
	_puffs.direction = direction
	_sparks.restart()
	_puffs.restart()
	_flash.position = direction * 0.35
	_flash.visible = true
	_ring.visible = style.ring_size > 0.0
	_flash_age = 0.0
	set_process(true)
	_process(0.0)


func _process(delta: float) -> void:
	_flash_age += delta
	var t: float = _flash_age / _style.flash_time
	if t < 1.0:
		_flash.scale = Vector3.ONE * _style.flash_size * (0.6 + 0.4 * sqrt(t))
		_flash_material.set_shader_parameter("power", 1.5 * (1.0 - t))
	else:
		_flash.visible = false
	if _ring.visible:
		var r: float = _flash_age / _style.ring_time
		_ring_material.set_shader_parameter("progress", minf(r, 1.0))
		_ring.visible = r < 1.0
	if not _flash.visible and not _ring.visible:
		set_process(false)


func set_style(style: BlastStyle) -> void:
	_style = style
	_flash_material.set_shader_parameter("tint", style.flash_color)
	_ring.scale = Vector3.ONE * maxf(style.ring_size, 0.01)
	_ring_material.set_shader_parameter("inner", style.ring_inner)
	_ring_material.set_shader_parameter("outer", style.ring_outer)
	_sparks.mesh = MeshLib.first_mesh(style.spark_scene) if style.spark_scene != null else style.spark_mesh
	_sparks.material_override = style.spark_material
	_sparks.color_initial_ramp = style.spark_colors
	_sparks.scale_amount_min = style.spark_scale.x
	_sparks.scale_amount_max = style.spark_scale.y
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


func warm_up(warmup: ShaderWarmup) -> void:
	warmup.add(_flash.mesh, _flash_material, false)
	warmup.add(_ring.mesh, _ring_material, false)
	warmup.add(_sparks.mesh, _sparks.material_override, true)
	warmup.add(_puffs.mesh, null, true)
