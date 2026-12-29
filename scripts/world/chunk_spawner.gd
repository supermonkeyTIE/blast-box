class_name ChunkSpawner
extends Node3D
## Streams obstacle chunks above the camera and returns the ones under the slag to pools.

signal crate_smashed(crate: Crate)
signal fan_hit(fan: HazardFan)

const SPAWN_AHEAD: float = 26.0
const RECYCLE_MARGIN: float = 3.0
const POOL_SIZES: Dictionary[int, int] = {
	ChunkLibrary.Kind.LEDGE: 26,
	ChunkLibrary.Kind.BUMPER: 16,
	ChunkLibrary.Kind.FAN: 14,
	ChunkLibrary.Kind.CRATE: 38,
}
const SCENES: Dictionary[int, PackedScene] = {
	ChunkLibrary.Kind.LEDGE: preload("res://scenes/obstacles/ledge.tscn"),
	ChunkLibrary.Kind.BUMPER: preload("res://scenes/obstacles/bumper.tscn"),
	ChunkLibrary.Kind.FAN: preload("res://scenes/obstacles/hazard_fan.tscn"),
	ChunkLibrary.Kind.CRATE: preload("res://scenes/obstacles/crate.tscn"),
}


class Chunk:
	var top: float = 0.0
	var kinds: PackedInt32Array = PackedInt32Array()
	var nodes: Array[Obstacle] = []


@export var coins: CoinField

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var map: MapDef = Catalog.MAPS[0]
var chunks: Array[Chunk] = []

var _pools: Dictionary[int, NodePool] = {}
var _next_y: float = 0.0
var _last_pick: int = -1


func _ready() -> void:
	rng.randomize()
	for kind: int in SCENES:
		_pools[kind] = NodePool.new(SCENES[kind], self, POOL_SIZES[kind])
	for child: Node in get_children():
		_connect_obstacle(child)
	child_entered_tree.connect(_connect_obstacle)


func clear() -> void:
	while not chunks.is_empty():
		_recycle_oldest()
	_next_y = 0.0
	_last_pick = -1


func reset() -> void:
	clear()
	_spawn(ChunkLibrary.INTRO, false)


func update(view_y: float, lava_y: float) -> void:
	while _next_y < view_y + SPAWN_AHEAD:
		_spawn(_pick_layout(), rng.randf() < 0.5)
	while chunks.size() > 1 and chunks[0].top < lava_y - RECYCLE_MARGIN:
		_recycle_oldest()


func nodes_created() -> int:
	var total: int = 0
	for pool: NodePool in _pools.values():
		total += pool.created
	return total


## Lets a point-blank blast break crates as well.
func smash_in_cone(origin: Vector3, direction: Vector3, reach: float, min_dot: float) -> void:
	for chunk: Chunk in chunks:
		for node: Obstacle in chunk.nodes:
			if node is Crate and node.active:
				var offset: Vector3 = node.position - origin
				if offset.length() < reach and offset.normalized().dot(direction) > min_dot:
					(node as Crate).smash()


## Nearest x to `from_x` where a box fits between the obstacles at that height.
func clear_x(from_x: float, y: float) -> float:
	var best: float = from_x
	var best_gap: float = -INF
	for x: float in [from_x, 0.0, -1.5, 1.5, -3.0, 3.0, -4.6, 4.6]:
		var gap: float = 9.0
		for chunk: Chunk in chunks:
			for node: Obstacle in chunk.nodes:
				if node.active:
					gap = minf(gap, node.position.distance_to(Vector3(x, y, 0.0)) - node.clearance())
		if gap > 1.0:
			return x
		if gap > best_gap:
			best_gap = gap
			best = x
	return best


func _connect_obstacle(node: Node) -> void:
	if node is Crate:
		(node as Crate).smashed.connect(crate_smashed.emit)
	elif node is HazardFan:
		(node as HazardFan).hit.connect(fan_hit.emit)


func _pick_layout() -> Dictionary:
	var allowed: Array[int] = []
	for i: int in ChunkLibrary.CHUNKS.size():
		var layout: Dictionary = ChunkLibrary.CHUNKS[i]
		if layout["min"] <= _next_y * map.intensity and i != _last_pick and layout.get("map", map.id) == map.id:
			allowed.append(i)
	_last_pick = allowed[rng.randi_range(0, allowed.size() - 1)]
	return ChunkLibrary.CHUNKS[_last_pick]


func _spawn(layout: Dictionary, mirrored: bool) -> void:
	var flip: float = -1.0 if mirrored else 1.0
	var is_intro: bool = is_zero_approx(_next_y)
	var chunk: Chunk = Chunk.new()
	chunk.top = _next_y + ChunkLibrary.HEIGHT * map.gap_scale
	for item: Array in layout["items"]:
		var kind: int = item[0]
		var value: float = item[3]
		var jitter: float = 0.0 if is_intro or kind == ChunkLibrary.Kind.BUMPER else rng.randf_range(-0.3, 0.3)
		var at: Vector3 = Vector3(flip * float(item[1]) + jitter, _next_y + float(item[2]) * map.gap_scale, 0.0)
		var node: Obstacle = _pools[kind].acquire()
		var tilt: float = deg_to_rad(value) * flip if kind == ChunkLibrary.Kind.BUMPER else 0.0
		node.activate(at, tilt)
		if node is Ledge:
			(node as Ledge).set_width(value if is_intro else value * map.ledge_width_scale)
		elif node is HazardFan:
			(node as HazardFan).spin_speed = value * flip * map.fan_speed_scale
			(node as HazardFan).set_size(map.fan_size)
		elif node is Bumper:
			(node as Bumper).launch_speed = map.bumper_launch
			(node as Bumper).set_glowing(map.theme == MapDef.Setting.TRENCH)
		chunk.kinds.append(kind)
		chunk.nodes.append(node)
	chunks.append(chunk)
	for path: Array in layout["coins"]:
		_coin_arc(chunk, path, flip)
	for node: Obstacle in chunk.nodes:
		if node is Bumper:
			_coin_bank_shot(chunk, node as Bumper)
	_next_y += ChunkLibrary.HEIGHT * map.gap_scale


func _coin_arc(chunk: Chunk, path: Array, flip: float) -> void:
	var from: Vector3 = Vector3(flip * float(path[0]), _next_y + float(path[1]) * map.gap_scale, 0.0)
	var to: Vector3 = Vector3(flip * float(path[2]), _next_y + float(path[3]) * map.gap_scale, 0.0)
	var amount: int = path[5]
	for i: int in amount:
		var t: float = float(i) / (amount - 1)
		_try_coin(chunk, from.lerp(to, t) + Vector3.UP * float(path[4]) * 4.0 * t * (1.0 - t))


## Traces the exact flight a clean bumper launch produces.
func _coin_bank_shot(chunk: Chunk, bumper: Bumper) -> void:
	var velocity: Vector3 = bumper.launch_direction() * bumper.launch_speed
	var start: Vector3 = bumper.position + bumper.launch_direction() * 0.8
	for i: int in 6:
		var t: float = 0.1 + 0.095 * i
		var at: Vector3 = start + Player.flight_offset(velocity, map.gravity, map.drag, t)
		if absf(at.x) > ShaftWalls.HALF_WIDTH - 0.7:
			return
		_try_coin(chunk, at)


func _try_coin(chunk: Chunk, at: Vector3) -> void:
	for node: Obstacle in chunk.nodes:
		var gap: Vector3 = at - node.position
		if absf(gap.x) < node.clearance() + 0.4 and absf(gap.y) < minf(node.clearance(), 0.9 if node is Ledge else 9.0):
			return
	coins.spawn(at)


func _recycle_oldest() -> void:
	var chunk: Chunk = chunks.pop_front()
	for i: int in chunk.nodes.size():
		_pools[chunk.kinds[i]].release(chunk.nodes[i])
