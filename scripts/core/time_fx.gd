class_name TimeFx
extends Node
## Sole owner of Engine.time_scale: combines aim slow-mo with hitstop.

const SLOW_SCALE: float = 0.25
const HITSTOP_SCALE: float = 0.05
const SLOW_BUDGET: float = 1.2
const BLEND_SPEED: float = 9.0

## Real seconds of slow-mo left before the next refill.
var budget: float = SLOW_BUDGET
var slowmo_requested: bool = false

var _hitstop: float = 0.0
var _scale: float = 1.0


static func real_delta(delta: float) -> float:
	return delta / maxf(Engine.time_scale, 0.001)


func is_slow() -> bool:
	return slowmo_requested and budget > 0.0


func refill() -> void:
	budget = SLOW_BUDGET


func hitstop(seconds: float) -> void:
	_hitstop = maxf(_hitstop, seconds)


func reset() -> void:
	budget = SLOW_BUDGET
	slowmo_requested = false
	_hitstop = 0.0
	_scale = 1.0
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	var real: float = minf(real_delta(delta), 0.1)
	var target: float = 1.0
	if is_slow():
		budget = maxf(budget - real, 0.0)
		target = SLOW_SCALE
	_scale = move_toward(_scale, target, BLEND_SPEED * real)
	if _hitstop > 0.0:
		_hitstop -= real
		Engine.time_scale = HITSTOP_SCALE
	else:
		Engine.time_scale = _scale


func _exit_tree() -> void:
	Engine.time_scale = 1.0
