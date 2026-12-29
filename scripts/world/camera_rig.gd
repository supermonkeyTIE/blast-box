class_name CameraRig
extends Camera3D
## Vertical follow with upward look-ahead and trauma-based shake.

const BASE_DISTANCE: float = 19.0
const LOOK_AHEAD: float = 3.0
const FOLLOW_SPEED: float = 5.5
const PAN_SPEED: float = 4.0
const MAX_SHAKE: float = 0.55

var view_y: float = LOOK_AHEAD

const SHOWCASE_DISTANCE: float = 7.0

## Sideways pan, used where the shaft bends or opens wider than the screen.
var view_x: float = 0.0

## Resting distance for the current screen shape.
var _distance: float = BASE_DISTANCE
var _showcase: bool = false
var _focus: Vector2 = Vector2.ZERO
var _trauma: float = 0.0
var _clock: float = 0.0


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


## Close-up on the hovering box. `focus` is where it sits on screen: (0, 0) is the centre,
## (1, 1) the top right corner.
func showcase(target_y: float, focus: Vector2) -> void:
	_showcase = true
	_focus = focus
	view_x = 0.0
	view_y = target_y
	_fit()


func snap_to(player_y: float) -> void:
	_showcase = false
	_fit()
	view_y = player_y + LOOK_AHEAD
	view_x = 0.0
	_trauma = 0.0


func shake(amount: float) -> void:
	_trauma = minf(_trauma + amount, 1.0)


func follow(player_y: float, speed_y: float, delta: float) -> void:
	var target: float = player_y + LOOK_AHEAD + clampf(speed_y * 0.08, -1.6, 1.2)
	view_y = lerpf(view_y, target, 1.0 - exp(-FOLLOW_SPEED * delta))
	# A long fall can outrun the smoothing; never let the player leave the frame.
	view_y = clampf(view_y, player_y - 5.0, player_y + 6.0)


## Keeps the shaft in frame: centred where it fits, sliding with the player where it does not.
func pan(player_x: float, span: Vector2, delta: float) -> void:
	var middle: float = (span.x + span.y) * 0.5
	var spare: float = maxf((span.y - span.x) * 0.5 - ShaftPath.HALF, 0.0)
	var target: float = clampf(player_x, middle - spare, middle + spare)
	# Wide screens already show everything and only lean along.
	var wide_screen: bool = _distance <= BASE_DISTANCE
	if wide_screen:
		target *= 0.5
	# Narrow ones step back in a wide chamber until most of it shows.
	var back: float = 1.0 if wide_screen else 1.0 + spare / ShaftPath.HALF * 0.75
	position.z = lerpf(position.z, _distance * back, 1.0 - exp(-PAN_SPEED * 0.6 * delta))
	view_x = lerpf(view_x, target, 1.0 - exp(-PAN_SPEED * delta))


func _process(delta: float) -> void:
	_clock += delta
	_trauma = maxf(_trauma - delta * 2.2, 0.0)
	var power: float = _trauma * _trauma * MAX_SHAKE
	position.x = view_x + sin(_clock * 71.0) * power
	position.y = view_y + sin(_clock * 83.0 + 1.7) * power
	rotation.z = sin(_clock * 59.0 + 0.6) * power * 0.05


## Narrow (portrait) screens pull back until the whole shaft fits.
func _fit() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var half_tan: float = tan(deg_to_rad(fov * 0.5)) * size.x / maxf(size.y, 1.0)
	if _showcase:
		position.z = SHOWCASE_DISTANCE
		h_offset = -_focus.x * half_tan * SHOWCASE_DISTANCE
		v_offset = -_focus.y * tan(deg_to_rad(fov * 0.5)) * SHOWCASE_DISTANCE
		return
	h_offset = 0.0
	v_offset = 0.0
	_distance = maxf(BASE_DISTANCE, (ShaftWalls.HALF_WIDTH + 0.4) / half_tan + ShaftWalls.FRONT_Z)
	position.z = _distance
