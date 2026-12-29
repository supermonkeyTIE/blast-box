class_name AimInput
extends Node
## Turns mouse and touch into one aim direction plus a fire event.
## Mouse: points at the cursor, fires on release. Touch: drag sets the direction, a tap fires
## towards the tapped point.

signal fired(direction: Vector3)

const DRAG_DEADZONE: float = 24.0

@export var player: Player
@export var camera: Camera3D

var enabled: bool = false
var holding: bool = false
var direction: Vector3 = Vector3.DOWN

var _touch_index: int = -1
var _touch_start: Vector2 = Vector2.ZERO
var _touch_drag: Vector2 = Vector2.ZERO
var _mouse_active: bool = false


func cancel() -> void:
	holding = false
	_touch_index = -1


func _unhandled_input(event: InputEvent) -> void:
	# Touches also arrive as emulated mouse events; the real touch is handled below.
	if not enabled or (event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION):
		return
	if event is InputEventMouseMotion:
		_mouse_active = true
	elif event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		_mouse_active = true
		direction = _towards(button.position)
		if button.pressed:
			holding = true
		elif holding:
			_release()
	elif event is InputEventScreenTouch:
		_on_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		if drag.index == _touch_index:
			_touch_drag = drag.position - _touch_start
			if _touch_drag.length() > DRAG_DEADZONE:
				direction = Vector3(_touch_drag.x, -_touch_drag.y, 0.0).normalized()


func _process(_delta: float) -> void:
	# The player moves under a still cursor, so re-aim every frame.
	if enabled and _mouse_active and _touch_index < 0:
		direction = _towards(get_viewport().get_mouse_position())


func _on_touch(touch: InputEventScreenTouch) -> void:
	_mouse_active = false
	if touch.pressed and _touch_index < 0:
		_touch_index = touch.index
		_touch_start = touch.position
		_touch_drag = Vector2.ZERO
		holding = true
	elif not touch.pressed and touch.index == _touch_index:
		_touch_index = -1
		if touch.canceled:
			holding = false
			return
		if _touch_drag.length() <= DRAG_DEADZONE:
			direction = _towards(touch.position)
		_release()


func _release() -> void:
	holding = false
	fired.emit(direction)


func _towards(screen: Vector2) -> Vector3:
	var hit: Variant = Plane(Vector3.BACK, 0.0).intersects_ray(
			camera.project_ray_origin(screen), camera.project_ray_normal(screen))
	if hit == null:
		return direction
	var offset: Vector3 = (hit as Vector3) - player.display_transform().origin
	offset.z = 0.0
	return direction if offset.length() < 0.05 else offset.normalized()
