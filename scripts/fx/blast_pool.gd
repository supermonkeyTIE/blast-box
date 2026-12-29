class_name BlastPool
extends Node3D
## Round-robin pool of blast effects. Swap `style` to equip a different blast.

const SIZE: int = 5
const EFFECT: PackedScene = preload("res://scenes/fx/blast_effect.tscn")

@export var style: BlastStyle

var _effects: Array[BlastEffect] = []
var _next: int = 0


func _ready() -> void:
	for i: int in SIZE:
		var effect: BlastEffect = EFFECT.instantiate() as BlastEffect
		add_child(effect)
		_effects.append(effect)


func play(origin: Vector3, direction: Vector3) -> void:
	_effects[_next].play(style, origin, direction)
	_next = (_next + 1) % SIZE


## Applies a new style to the whole pool now, not in the middle of a run.
func equip(new_style: BlastStyle) -> void:
	if style != new_style:
		style = new_style
		for effect: BlastEffect in _effects:
			effect.set_style(style)


## Draws every blast once, hidden behind the back wall, so shaders compile during load.
func prewarm(at: Vector3) -> void:
	for i: int in SIZE:
		play(at, Vector3.UP)
