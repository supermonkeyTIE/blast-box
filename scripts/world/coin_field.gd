class_name CoinField
extends Node3D
## Every coin in one MultiMesh, simulated from flat arrays. Live coins stay packed at the
## front, so spawning and collecting never touches the scene tree.

signal collected(at: Vector3)

const CAPACITY: int = 192
const PICKUP_RADIUS: float = 0.95
const MAGNET_RADIUS: float = 2.4
const MAGNET_SPEED: float = 24.0
const BURST_FLOAT_TIME: float = 0.3
const COIN: PackedScene = preload("res://assets/models/coin.glb")

enum { IDLE, BURST, MAGNET }

var count: int = 0

var _pos: PackedVector3Array = PackedVector3Array()
var _vel: PackedVector3Array = PackedVector3Array()
var _state: PackedInt32Array = PackedInt32Array()
var _age: PackedFloat32Array = PackedFloat32Array()
var _view: MultiMeshInstance3D
var _clock: float = 0.0


func _ready() -> void:
	_pos.resize(CAPACITY)
	_vel.resize(CAPACITY)
	_state.resize(CAPACITY)
	_age.resize(CAPACITY)
	_view = MeshLib.make_multimesh(MeshLib.first_mesh(COIN), CAPACITY)
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_view)


func clear() -> void:
	count = 0


func spawn(at: Vector3) -> void:
	_add(at, Vector3.ZERO, IDLE)


## Coins that pop out of a crate, then home in on the player.
func burst(at: Vector3, amount: int) -> void:
	for i: int in amount:
		var angle: float = lerpf(0.25, PI - 0.25, (i + 0.5) / amount)
		_add(at, Vector3(cos(angle), sin(angle), 0.0) * 9.0, BURST)


func position_of(index: int) -> Vector3:
	return _pos[index]


func step(delta: float, player_pos: Vector3, lava_y: float) -> void:
	var i: int = 0
	while i < count:
		_age[i] += delta
		var to_player: Vector3 = player_pos - _pos[i]
		var distance: float = to_player.length()
		match _state[i]:
			IDLE:
				if distance < MAGNET_RADIUS:
					_state[i] = MAGNET
			BURST:
				_pos[i] += _vel[i] * delta
				_vel[i] *= exp(-6.0 * delta)
				if _age[i] > BURST_FLOAT_TIME:
					_state[i] = MAGNET
			MAGNET:
				_pos[i] += to_player.limit_length(MAGNET_SPEED * delta)
		if _state[i] != BURST and distance < PICKUP_RADIUS:
			var at: Vector3 = _pos[i]
			_remove(i)
			collected.emit(at)
		elif _pos[i].y < lava_y - 0.5:
			_remove(i)
		else:
			i += 1


func _process(delta: float) -> void:
	_clock += delta
	var multimesh: MultiMesh = _view.multimesh
	for i: int in count:
		var spin: Basis = Basis(Vector3.UP, _clock * 3.2 + _pos[i].y * 0.35)
		multimesh.set_instance_transform(i, Transform3D(spin, _pos[i]))
	multimesh.visible_instance_count = count


func _add(at: Vector3, velocity: Vector3, state: int) -> void:
	if count >= CAPACITY:
		return
	_pos[count] = at
	_vel[count] = velocity
	_state[count] = state
	_age[count] = 0.0
	count += 1


func _remove(index: int) -> void:
	count -= 1
	_pos[index] = _pos[count]
	_vel[index] = _vel[count]
	_state[index] = _state[count]
	_age[index] = _age[count]
