class_name PlayerVisual
extends Node3D
## Draws the player at its interpolated position with squash-and-stretch and an aiming nozzle.
## Kept apart from the rigid body so scaling never touches physics.

const SPRING: float = 320.0
const DAMPING: float = 15.0

@export var player: Player

## Nozzle direction in world space.
var aim: Vector3 = Vector3.DOWN

var _stretch: float = 0.0
var _stretch_speed: float = 0.0
var _axis: Vector3 = Vector3.UP
var _nozzle_angle: float = 0.0
var _kick: float = 0.0
var _body: Node3D
var _nozzle: Node3D


func _ready() -> void:
	_body = $Model.find_child("Body", true, false)
	_nozzle = $Model.find_child("Nozzle", true, false)


## Positive stretches along `axis`, negative squashes.
func pulse(axis: Vector3, amount: float) -> void:
	_axis = axis
	_stretch = amount
	_stretch_speed = 0.0


func kick_nozzle() -> void:
	_kick = 1.0


## Also snaps into place: the camera follows this node, and a stale position after a respawn
## would make the spawner stream chunks around the previous run.
func reset() -> void:
	global_position = player.global_position
	_stretch = 0.0
	_stretch_speed = 0.0
	_kick = 0.0


func _process(delta: float) -> void:
	visible = player.visible
	var step: float = minf(delta, 0.033)
	_stretch_speed += (-SPRING * _stretch - DAMPING * _stretch_speed) * step
	_stretch += _stretch_speed * step
	_kick = maxf(_kick - delta * 6.0, 0.0)

	var xform: Transform3D = player.display_transform()
	global_position = xform.origin
	var along: float = 1.0 + _stretch
	var across: float = 1.0 - _stretch * 0.5
	var turn: Basis = Basis(Vector3.BACK, atan2(_axis.y, _axis.x))
	var squash: Basis = turn * Basis.from_scale(Vector3(along, across, across)) * turn.inverse()
	_body.basis = squash * xform.basis.orthonormalized()

	var target: float = atan2(aim.y, aim.x) + PI * 0.5
	_nozzle_angle = lerp_angle(_nozzle_angle, target, 1.0 - exp(-30.0 * TimeFx.real_delta(delta)))
	_nozzle.basis = squash * Basis(Vector3.BACK, _nozzle_angle)
	_nozzle.position = -aim * _kick * 0.2
