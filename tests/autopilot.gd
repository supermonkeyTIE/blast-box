class_name Autopilot
extends RefCounted
## Plays through the public fire() path by simulating candidate shots against live obstacles.

const STEP: float = 1.0 / 30.0
const ANGLES: int = 25

var shots: int = 0
## Degrees added to every candidate, so repeat attempts explore different lines.
var bias: float = 0.0
var _wait: float = 0.0


func tick(game: Game, delta: float) -> void:
	_wait -= delta
	var player: Player = game.player
	if _wait > 0.0 or player.shells == 0 or not game.is_running():
		return
	if not player.grounded:
		if player.linear_velocity.y > 1.0 or _score(game, player.position, player.linear_velocity, 0) > player.position.y - 1.5:
			return
	var best_score: float = -INF
	var best: Vector3 = Vector3.DOWN
	for i: int in ANGLES:
		var angle: float = deg_to_rad(lerpf(20.0, 160.0, float(i) / (ANGLES - 1)) + bias)
		var direction: Vector3 = -Vector3(cos(angle), sin(angle), 0.0)
		var score: float = _score(game, player.position, player.predict_velocity(direction), player.shells - 1)
		if score > best_score:
			best_score = score
			best = direction
	shots += 1
	_wait = 0.25
	game.fire(best)


## Height of the first refill the flight reaches, or a poor score when it reaches none.
## With a spare shell it also tries a second blast from the apex.
func _score(game: Game, at: Vector3, velocity: Vector3, spare: int) -> float:
	var apex: float = at.y
	var apex_at: Vector3 = at
	var apex_velocity: Vector3 = velocity
	var origin: float = at.y
	for i: int in 50:
		velocity.y += (game.spawner.lift(at, velocity.y, i * STEP) - game.map.gravity) * STEP
		velocity.x += game.wind.push(i * STEP) * STEP
		velocity *= 1.0 - game.map.drag * STEP
		at += velocity * STEP
		if at.y > apex:
			apex = at.y
			apex_at = at
			apex_velocity = velocity
		var span: Vector2 = game.spawner.path.span(at.y)
		if at.x < span.x + 0.5 or at.x > span.y - 0.5:
			var side: float = -1.0 if at.x < span.x + 0.5 else 1.0
			at.x = span.x + 0.5 if side < 0.0 else span.y - 0.5
			velocity = _rebound(velocity, game.spawner.path.normal(at.y, side), 0.35)
		if at.y < game.lava.surface_y + 1.0:
			break
		if i < 3:
			continue
		for chunk: ChunkSpawner.Chunk in game.spawner.chunks:
			for node: Obstacle in chunk.nodes:
				if not node.active:
					continue
				if node is Vent:
					continue
				if node is IceRamp or node is IcePane:
					velocity = _hit_ice(node, at, velocity)
					continue
				var center: Vector3 = node.position
				if node is Bumper:
					center.x = (node as Bumper).x_at(i * STEP)
				var gap: Vector3 = (at - center).abs()
				if node is HazardFan and gap.length() < 1.9:
					return origin - 6.0
				if node is Ledge and gap.x < (node as Ledge).width * 0.5 + 0.4 and gap.y < 0.7:
					var lands: bool = velocity.y < 0.0 and at.y > node.position.y + 0.3 \
							and gap.x < (node as Ledge).width * 0.5 + 0.1
					return node.position.y + 0.5 if lands else origin - 4.0
				if node is Bumper and gap.x < 1.4 and gap.y < 0.8:
					return node.position.y + 3.0 if at.y > node.position.y and velocity.y < 0.0 else origin - 4.0
				if node is Crate and gap.x < 1.0 and gap.y < 1.0:
					return node.position.y + 1.5
	var best: float = apex - 12.0
	if spare > 0:
		for i: int in 9:
			var angle: float = deg_to_rad(20.0 + 17.5 * i)
			var recoil: Vector3 = Vector3(cos(angle), sin(angle), 0.0)
			var next: Vector3 = apex_velocity * Player.CARRY + recoil * game.player.recoil_speed
			best = maxf(best, _score(game, apex_at, next, 0) - 1.0)
	return best


## Slabs of ice deflect; a pane gives way to a fast hit.
func _hit_ice(node: Obstacle, at: Vector3, velocity: Vector3) -> Vector3:
	var local: Vector3 = (at - node.position).rotated(Vector3.BACK, -node.rotation.z)
	var long: float = ((node as IcePane).length if node is IcePane else IceRamp.LENGTH) * 0.5
	if absf(local.x) > long + 0.4 or absf(local.y) > 0.72:
		return velocity
	var normal: Vector3 = Vector3.UP.rotated(Vector3.BACK, node.rotation.z) * signf(local.y)
	if node is IcePane and -velocity.dot(normal) > IcePane.BREAK_SPEED:
		return velocity * 0.85
	return _rebound(velocity, normal, 0.12)


static func _rebound(velocity: Vector3, normal: Vector3, bounce: float) -> Vector3:
	var into: float = velocity.dot(normal)
	return velocity if into >= 0.0 else velocity - normal * into * (1.0 + bounce)
