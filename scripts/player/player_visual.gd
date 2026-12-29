class_name PlayerVisual
extends Node3D
## Draws the player at its interpolated position with squash-and-stretch and an aiming nozzle.
## Kept apart from the rigid body so scaling never touches physics.

const SPRING: float = 320.0
const DAMPING: float = 15.0
## Chained blasts must not launch the toast into orbit.
const POP_LIMIT: float = 0.42

@export var player: Player

## Nozzle direction in world space.
var aim: Vector3 = Vector3.DOWN
## Menu mode: hover at `showcase_at` and ignore the physics body.
var showcase: bool = false
## Flies figure eights while hovering, to show off trails.
var showcase_loop: bool = false
var showcase_at: Vector3 = Vector3.ZERO

var _stretch: float = 0.0
var _stretch_speed: float = 0.0
var _axis: Vector3 = Vector3.UP
var _nozzle_angle: float = 0.0
var _kick: float = 0.0
var _pop_height: float = 0.0
var _pop_speed: float = 0.0
var _clock: float = 0.0
var _body: MeshInstance3D
var _pop: MeshInstance3D
var _nozzle: Node3D


func _ready() -> void:
	_body = $Model.find_child("Body", true, false)
	_pop = MeshInstance3D.new()
	_body.add_child(_pop)
	_nozzle = $Model.find_child("Nozzle", true, false)


## Swaps the drawn meshes only; collision and nozzle stay the same for every skin.
func set_skin(skin: SkinDef) -> void:
	var root: Node = skin.scene.instantiate()
	_body.mesh = (root.find_child("Body", true, false) as MeshInstance3D).mesh
	var pop: MeshInstance3D = root.find_child("Pop", true, false) as MeshInstance3D
	_pop.mesh = pop.mesh if pop != null else null
	root.free()


## Positive stretches along `axis`, negative squashes.
func pulse(axis: Vector3, amount: float) -> void:
	_axis = axis
	_stretch = amount
	_stretch_speed = 0.0


func kick_nozzle() -> void:
	_kick = 1.0
	_pop_speed = 5.5


## Also snaps into place: the camera follows this node, and a stale position after a respawn
## would make the spawner stream chunks around the previous run.
func reset() -> void:
	global_position = player.global_position
	_stretch = 0.0
	_stretch_speed = 0.0
	_kick = 0.0
	_pop_height = 0.0
	_pop_speed = 0.0


func _process(delta: float) -> void:
	visible = player.visible or showcase
	_clock += delta
	var step: float = minf(delta, 0.033)
	_stretch_speed += (-SPRING * _stretch - DAMPING * _stretch_speed) * step
	_stretch += _stretch_speed * step
	_kick = maxf(_kick - delta * 6.0, 0.0)
	_pop_speed -= 34.0 * step
	_pop_height = clampf(_pop_height + _pop_speed * step, 0.0, POP_LIMIT)
	if _pop_height <= 0.0:
		_pop_speed = maxf(_pop_speed, 0.0)
	elif _pop_height >= POP_LIMIT:
		_pop_speed = minf(_pop_speed, 0.0)
	_pop.position.y = _pop_height

	var xform: Transform3D = _hover_transform() if showcase else player.display_transform()
	global_position = xform.origin
	var along: float = 1.0 + _stretch
	var across: float = 1.0 - _stretch * 0.5
	var turn: Basis = Basis(Vector3.BACK, atan2(_axis.y, _axis.x))
	var squash: Basis = turn * Basis.from_scale(Vector3(along, across, across)) * turn.inverse()
	if showcase:
		_body.basis = squash * xform.basis
		_nozzle.basis = squash * xform.basis
		_nozzle.position = Vector3.UP * _kick * 0.2
		return
	_body.basis = squash * xform.basis.orthonormalized()

	var target: float = atan2(aim.y, aim.x) + PI * 0.5
	_nozzle_angle = lerp_angle(_nozzle_angle, target, 1.0 - exp(-30.0 * TimeFx.real_delta(delta)))
	_nozzle.basis = squash * Basis(Vector3.BACK, _nozzle_angle)
	_nozzle.position = -aim * _kick * 0.2


func _hover_transform() -> Transform3D:
	var turn: Basis = Basis(Vector3.UP, sin(_clock * 0.7) * 0.65) * Basis(Vector3.BACK, sin(_clock * 1.1) * 0.07)
	var offset: Vector3 = Vector3.UP * sin(_clock * 1.8) * 0.13
	if showcase_loop:
		offset = Vector3(sin(_clock * 3.4) * 0.8, sin(_clock * 6.8) * 0.5, 0.0)
	return Transform3D(Basis(Vector3.RIGHT, 0.12) * turn, showcase_at + offset)
