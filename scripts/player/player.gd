class_name Player
extends RigidBody3D
## Recoil-driven cannon cube. It never walks: every move is a blast.

signal blasted(origin: Vector3, direction: Vector3)
signal dry_fired
signal shells_changed(count: int)
signal refilled
signal landed(speed: float)
signal bumped(bumper: Bumper)

## Share of existing momentum kept when a new blast goes off.
const CARRY: float = 0.55
const MAX_SPEED: float = 23.0
const HALF_SIZE: float = 0.47
## Blasting off a ledge must cost a shell even though the box still touches it for a moment.
const REFILL_LOCKOUT: float = 0.12
const LANDING_SPEED: float = 4.0
const RIGHTING_STRENGTH: float = 38.0

## Set from upgrades before each run.
var max_shells: int = 2
var recoil_speed: float = 15.5
var shells: int = 2
var grounded: bool = false
## Ammo Frenzy: blasts cost nothing while this is on.
var free_shells: bool = false

var _prev_velocity: Vector3 = Vector3.ZERO
var _since_fire: float = 1.0
var _since_bump: float = 1.0
var _touched_ledge: Object = null
var _respawn_frame: int = -10


func gravity_strength() -> float:
	return float(ProjectSettings.get_setting("physics/3d/default_gravity")) * gravity_scale


## Displacement after `t` seconds of free flight, including water drag.
static func flight_offset(velocity: Vector3, gravity: float, drag: float, t: float) -> Vector3:
	if drag < 0.001:
		return velocity * t + Vector3.DOWN * 0.5 * gravity * t * t
	var sink: Vector3 = Vector3.DOWN * gravity / drag
	return (velocity - sink) * (1.0 - exp(-drag * t)) / drag + sink * t


## Velocity the player would have right after blasting towards `direction`.
func predict_velocity(direction: Vector3) -> Vector3:
	var recoil: Vector3 = -direction
	var kept: Vector3 = linear_velocity
	# Momentum fighting the recoil is cancelled, so a blast always saves a fall.
	kept -= recoil * minf(kept.dot(recoil), 0.0)
	return (kept * CARRY + recoil * recoil_speed).limit_length(MAX_SPEED)


## Smooth transform for anything drawn. The engine keeps returning the pre-teleport transform
## for a frame after a respawn, so use the real one until interpolation catches up.
func display_transform() -> Transform3D:
	if Engine.get_process_frames() - _respawn_frame <= 2:
		return global_transform
	return get_global_transform_interpolated()


func fire(direction: Vector3) -> bool:
	direction.z = 0.0
	if freeze or direction.is_zero_approx():
		return false
	if shells <= 0:
		dry_fired.emit()
		return false
	direction = direction.normalized()
	apply_central_impulse((predict_velocity(direction) - linear_velocity) * mass)
	angular_velocity.z += direction.x * 5.0
	_since_fire = 0.0
	grounded = false
	if not free_shells:
		_set_shells(shells - 1)
	blasted.emit(global_position + direction * 0.85, direction)
	return true


func refill() -> void:
	refilled.emit()
	_set_shells(max_shells)


func knock(velocity: Vector3) -> void:
	linear_velocity = velocity
	_prev_velocity = velocity
	angular_velocity.z = -signf(velocity.x) * 10.0


## Small upward help so ploughing through a crate never stalls the climb.
func crate_pop() -> void:
	linear_velocity.y = clampf(linear_velocity.y + 3.0, 7.0, MAX_SPEED)


func respawn(at: Vector3) -> void:
	freeze = false
	global_transform = Transform3D(Basis.IDENTITY, at)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_prev_velocity = Vector3.ZERO
	_since_fire = 1.0
	_since_bump = 1.0
	grounded = true
	visible = true
	reset_physics_interpolation()
	_respawn_frame = Engine.get_process_frames()
	_set_shells(max_shells)


## Hands the body over to a scripted flight; respawn() gives it back.
func hover() -> void:
	freeze = true
	grounded = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


func die() -> void:
	visible = false
	_freeze_if_dead.call_deferred()


## Deferred for physics safety, so a respawn in the same frame has to win.
func _freeze_if_dead() -> void:
	if not visible:
		freeze = true


func _set_shells(count: int) -> void:
	if count != shells:
		shells = count
		shells_changed.emit(shells)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	_since_fire += state.step
	_since_bump += state.step
	var was_grounded: bool = grounded
	grounded = false
	var touched: Object = null
	for i: int in state.get_contact_count():
		var collider: Object = state.get_contact_collider_object(i)
		if collider is Bumper:
			_hit_bumper(collider as Bumper, state.get_contact_local_normal(i), state)
			break
		if collider is IcePane:
			# The pane has already stopped the box; a fast hit gets most of its speed back.
			if -_prev_velocity.dot(state.get_contact_local_normal(i)) > IcePane.BREAK_SPEED:
				state.linear_velocity = _prev_velocity * 0.85
				(collider as IcePane).shatter()
				break
		if collider is Ledge:
			touched = collider
			if collider == _touched_ledge and _since_fire < REFILL_LOCKOUT:
				continue
			if state.get_contact_local_normal(i).y > 0.5:
				grounded = true
			if shells < max_shells:
				refill()
	_touched_ledge = touched
	if grounded and not was_grounded and _prev_velocity.y < -LANDING_SPEED:
		landed.emit(-_prev_velocity.y)
	# Soft spring back to upright keeps the face readable between tumbles.
	var tilt: float = wrapf(state.transform.basis.get_euler().z, -PI, PI)
	state.angular_velocity.z -= tilt * RIGHTING_STRENGTH * state.step
	state.linear_velocity = state.linear_velocity.limit_length(MAX_SPEED + 2.0)
	_prev_velocity = state.linear_velocity


func _hit_bumper(bumper: Bumper, normal: Vector3, state: PhysicsDirectBodyState3D) -> void:
	if _since_bump < 0.1:
		return
	_since_bump = 0.0
	state.linear_velocity = bumper.bounce(_prev_velocity, normal)
	state.angular_velocity.z = -signf(state.linear_velocity.x) * 7.0
	refill()
	bumped.emit(bumper)
