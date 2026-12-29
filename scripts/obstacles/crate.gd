class_name Crate
extends Obstacle
## Breakable trigger volume: the player ploughs straight through it.

signal smashed(crate: Crate)


func _ready() -> void:
	(self as CollisionObject3D as Area3D).body_entered.connect(_on_body_entered)


func smash() -> void:
	if not active:
		return
	active = false
	visible = false
	set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)
	smashed.emit(self)


func _on_body_entered(_body: Node3D) -> void:
	smash()
