class_name Powerups
extends Node
## Which powerups are running and for how long. Knows nothing about their effects: Game applies
## them when `granted` and `expired` fire.

signal granted(kind: Kind)
signal expired(kind: Kind)

enum Kind { ROCKET, SHIELD, FRENZY, SURGE }

const TITLES: Dictionary[Kind, String] = {
	Kind.ROCKET: "ROCKET BOOST",
	Kind.SHIELD: "ENERGY SHIELD",
	Kind.FRENZY: "AMMO FRENZY",
	Kind.SURGE: "COIN SURGE",
}
const COLORS: Dictionary[Kind, Color] = {
	Kind.ROCKET: Color("ff7a1a"),
	Kind.SHIELD: Color("29cfe0"),
	Kind.FRENZY: Color("ff4fa3"),
	Kind.SURGE: Color("ffc21a"),
}
const SOUNDS: Dictionary[Kind, StringName] = {
	Kind.ROCKET: &"pw_rocket",
	Kind.SHIELD: &"pw_shield",
	Kind.FRENZY: &"pw_frenzy",
	Kind.SURGE: &"pw_surge",
}
const DURATIONS: Dictionary[Kind, float] = { Kind.FRENZY: 6.0, Kind.SURGE: 8.0 }

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var shielded: bool = false

var _left: Dictionary[Kind, float] = {}
var _bag: Array[Kind] = []


func _ready() -> void:
	rng.randomize()


func reset() -> void:
	_bag.clear()
	stop_all()


func stop_all() -> void:
	shielded = false
	for kind: Kind in _left.keys():
		_left.erase(kind)
		expired.emit(kind)


## Draws from a shuffled bag, so all four turn up before any repeats.
## Skips a second shield, and a rocket while already in flight.
func draw(flying: bool) -> Kind:
	for attempt: int in 2:
		for i: int in _bag.size():
			var kind: Kind = _bag[i]
			if (kind == Kind.SHIELD and shielded) or (kind == Kind.ROCKET and flying):
				continue
			_bag.remove_at(i)
			return kind
		_refill_bag()
	return Kind.SURGE


func grant(kind: Kind) -> void:
	if kind == Kind.SHIELD:
		shielded = true
	elif DURATIONS.has(kind):
		_left[kind] = DURATIONS[kind]
	granted.emit(kind)


func step(delta: float) -> void:
	for kind: Kind in _left.keys():
		_left[kind] -= delta
		if _left[kind] <= 0.0:
			_left.erase(kind)
			expired.emit(kind)


func is_on(kind: Kind) -> bool:
	return shielded if kind == Kind.SHIELD else _left.has(kind)


## 1 when fresh, 0 when gone. The shield has no timer and stays at 1.
func share_left(kind: Kind) -> float:
	if kind == Kind.SHIELD:
		return 1.0 if shielded else 0.0
	return _left.get(kind, 0.0) / DURATIONS.get(kind, 1.0)


## Spends the shield. False when there was none.
func use_shield() -> bool:
	var had: bool = shielded
	shielded = false
	return had


func _refill_bag() -> void:
	var fresh: Array[Kind] = [Kind.ROCKET, Kind.SHIELD, Kind.FRENZY, Kind.SURGE]
	while not fresh.is_empty():
		_bag.append(fresh.pop_at(rng.randi_range(0, fresh.size() - 1)))
