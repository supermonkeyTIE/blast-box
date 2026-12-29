class_name DebrisField
extends Node3D
## Crate splinters or ice shards in a single MultiMesh with a tiny ballistic simulation.

const CAPACITY: int = 72
const LIFETIME: float = 0.95

@export var piece: PackedScene = preload("res://assets/models/crate_chunk.glb")

var gravity: float = 22.0

var _pos: PackedVector3Array = PackedVector3Array()
var _vel: PackedVector3Array = PackedVector3Array()
var _axis: PackedVector3Array = PackedVector3Array()
var _age: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
var _view: MultiMeshInstance3D


func _ready() -> void:
	_pos.resize(CAPACITY)
	_vel.resize(CAPACITY)
	_axis.resize(CAPACITY)
	_age.resize(CAPACITY)
	_age.fill(LIFETIME * 2.0)
	_view = MeshLib.make_multimesh(MeshLib.first_mesh(piece), CAPACITY)
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_view)


func clear() -> void:
	_age.fill(LIFETIME * 2.0)


func burst(at: Vector3, push: Vector3, amount: int = 14) -> void:
	for i: int in amount:
		var out: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 1.0), randf_range(-0.2, 0.9))
		_pos[_next] = at + out * 0.4
		_vel[_next] = out.normalized() * randf_range(5.0, 12.0) + push * 0.35
		_axis[_next] = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 1.0).normalized()
		_age[_next] = randf_range(0.0, 0.2)
		_next = (_next + 1) % CAPACITY


func _process(delta: float) -> void:
	var multimesh: MultiMesh = _view.multimesh
	var shown: int = 0
	for i: int in CAPACITY:
		if _age[i] >= LIFETIME:
			continue
		_age[i] += delta
		_vel[i] += Vector3.DOWN * gravity * delta
		_pos[i] += _vel[i] * delta
		var size: float = clampf((LIFETIME - _age[i]) * 3.0, 0.01, 1.0)
		var turn: Basis = Basis(_axis[i], _age[i] * 13.0 + i).scaled(Vector3.ONE * size)
		multimesh.set_instance_transform(shown, Transform3D(turn, _pos[i]))
		shown += 1
	multimesh.visible_instance_count = shown
