class_name SkinDef
extends Resource
## Cosmetic box. `scene` holds a "Body" mesh and optionally a "Pop" mesh that hops on blasts.
## Collision and nozzle never change, so every skin plays identically.

@export var id: StringName = &"foundry_bot"
@export var display_name: String = ""
@export var description: String = ""
@export var cost: int = 0
@export var scene: PackedScene
