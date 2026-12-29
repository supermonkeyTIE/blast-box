class_name TrailDef
extends Resource
## One flight trail. New trails are just new .tres files using this resource.

enum Shape { PUFF, CUBE, BUBBLE, RIBBON }

@export var id: StringName = &"none"
@export var display_name: String = ""
@export var description: String = ""
@export var cost: int = 0

@export_group("Look")
@export var shape: Shape = Shape.PUFF
## Colour over a piece's life.
@export var ramp: Gradient
## Optional: each piece picks a random tint from here.
@export var tints: Gradient
## Diameter at birth and at the end of life.
@export var size: Vector2 = Vector2(0.3, 0.05)
@export var size_jitter: float = 0.25

@export_group("Motion")
## Metres flown between pieces.
@export var spacing: float = 0.4
@export var lifetime: float = 0.5
@export var scatter: float = 0.12
@export var drift: float = 0.6
@export var gravity: float = 0.0
@export var spin: float = 0.0
