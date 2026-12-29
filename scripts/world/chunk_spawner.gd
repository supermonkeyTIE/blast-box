class_name ChunkSpawner
extends Node3D
## Streams obstacle chunks above the camera and returns the ones under the slag to pools.
## Also paces the climb: no recent layout comes back, and a setpiece appears at least every 100 m.

signal crate_smashed(crate: Crate)
signal fan_hit(fan: HazardFan)
signal pane_shattered(pane: IcePane)
signal vent_blew(vent: Vent)

const SPAWN_AHEAD: float = 26.0
const RECYCLE_MARGIN: float = 3.0
## Layouts that must pass before one may return.
const MEMORY: int = 3
## A setpiece is due this far after the last one began; the tallest chunk then still fits in 100 m.
const SETPIECE_DUE: float = 76.0
const SETPIECE_REST: float = 36.0
const POWERED_SHARE: float = 0.25
const POOL_SIZES: Dictionary[int, int] = {
	ChunkLibrary.Kind.LEDGE: 28,
	ChunkLibrary.Kind.BUMPER: 20,
	ChunkLibrary.Kind.FAN: 14,
	ChunkLibrary.Kind.CRATE: 42,
	ChunkLibrary.Kind.RAMP: 12,
	ChunkLibrary.Kind.VENT: 8,
	ChunkLibrary.Kind.PANE: 6,
}
const SCENES: Dictionary[int, PackedScene] = {
	ChunkLibrary.Kind.LEDGE: preload("res://scenes/obstacles/ledge.tscn"),
	ChunkLibrary.Kind.BUMPER: preload("res://scenes/obstacles/bumper.tscn"),
	ChunkLibrary.Kind.FAN: preload("res://scenes/obstacles/hazard_fan.tscn"),
	ChunkLibrary.Kind.CRATE: preload("res://scenes/obstacles/crate.tscn"),
	ChunkLibrary.Kind.RAMP: preload("res://scenes/obstacles/ice_ramp.tscn"),
	ChunkLibrary.Kind.VENT: preload("res://scenes/obstacles/vent.tscn"),
	ChunkLibrary.Kind.PANE: preload("res://scenes/obstacles/ice_pane.tscn"),
}


class Chunk:
	var id: StringName = &""
	var bottom: float = 0.0
	var top: float = 0.0
	var setpiece: bool = false
	var kinds: PackedInt32Array = PackedInt32Array()
	var nodes: Array[Obstacle] = []


@export var coins: CoinField

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var map: MapDef = Catalog.MAPS[0]
var chunks: Array[Chunk] = []
var path: ShaftPath = ShaftPath.new()

var _pools: Dictionary[int, NodePool] = {}
var _next_y: float = 0.0
var _recent: Array[int] = []
var _last_setpiece_y: float = 0.0


func _ready() -> void:
	rng.randomize()
	for kind: int in SCENES:
		_pools[kind] = NodePool.new(SCENES[kind], self, POOL_SIZES[kind])
	for child: Node in get_children():
		_connect_obstacle(child)
	child_entered_tree.connect(_connect_obstacle)


func warm_up(warmup: ShaderWarmup) -> void:
	warmup.add(IcePane.shared_mesh(), null, false)
	var streaks: ShaderMaterial = ShaderMaterial.new()
	streaks.shader = Vent.STREAK_SHADER
	warmup.add(Vent.streak_mesh(), streaks, true)


func clear() -> void:
	while not chunks.is_empty():
		_recycle(chunks.pop_front())
	path.reset()
	_next_y = 0.0
	_recent.clear()
	_last_setpiece_y = 0.0


func reset() -> void:
	clear()
	_spawn(ChunkLibrary.INTRO, false)


func update(view_y: float, lava_y: float) -> void:
	while _next_y < view_y + SPAWN_AHEAD:
		_spawn(_pick_layout(), rng.randf() < 0.5)
	while chunks.size() > 1 and chunks[0].top < lava_y - RECYCLE_MARGIN:
		_recycle(chunks.pop_front())
		path.trim_below(chunks[0].bottom)


## Takes back the topmost chunk, walls included.
func drop_newest() -> void:
	var chunk: Chunk = chunks.pop_back()
	_next_y = chunk.bottom
	path.trim_above(chunk.bottom)
	_recycle(chunk)


func nodes_created() -> int:
	var total: int = 0
	for pool: NodePool in _pools.values():
		total += pool.created
	return total


## Lets a point-blank blast break crates and ice as well.
func smash_in_cone(origin: Vector3, direction: Vector3, reach: float, min_dot: float) -> void:
	for chunk: Chunk in chunks:
		for node: Obstacle in chunk.nodes:
			if node.active and (node is Crate or node is IcePane):
				var offset: Vector3 = node.nearest_point(origin) - origin
				if offset.length() < reach and offset.normalized().dot(direction) > min_dot:
					_break(node)


## Breaks everything breakable that a flight passes through.
func smash_near(at: Vector3, radius: float) -> void:
	for chunk: Chunk in chunks:
		for node: Obstacle in chunk.nodes:
			if node.active and node.nearest_point(at).distance_to(at) < radius:
				_break(node)


## Upward push of all vents on a box at `at`, `ahead` seconds from now.
func lift(at: Vector3, speed_y: float, ahead: float = 0.0) -> float:
	var total: float = 0.0
	for chunk: Chunk in chunks:
		for node: Obstacle in chunk.nodes:
			if node is Vent and node.active:
				total = maxf(total, (node as Vent).lift(at, speed_y, ahead))
	return total


## Nearest x to `from_x` where a box fits between the obstacles and walls at that height.
func clear_x(from_x: float, y: float) -> float:
	var span: Vector2 = path.span(y)
	var middle: float = (span.x + span.y) * 0.5
	var best: float = clampf(from_x, span.x + 0.9, span.y - 0.9)
	var best_gap: float = -INF
	for x: float in [best, middle, middle - 1.5, middle + 1.5, middle - 3.0, middle + 3.0, span.x + 1.4, span.y - 1.4]:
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


func _break(node: Obstacle) -> void:
	if node is Crate:
		(node as Crate).smash()
	elif node is IcePane:
		(node as IcePane).shatter()


func _connect_obstacle(node: Node) -> void:
	if node is Crate:
		(node as Crate).smashed.connect(crate_smashed.emit)
	elif node is HazardFan:
		(node as HazardFan).hit.connect(fan_hit.emit)
	elif node is IcePane:
		(node as IcePane).shattered.connect(pane_shattered.emit)
	elif node is Vent:
		(node as Vent).blew.connect(vent_blew.emit)


func _pick_layout() -> Dictionary:
	var since: float = _next_y - _last_setpiece_y
	var allowed: Array[int] = []
	for i: int in ChunkLibrary.CHUNKS.size():
		var layout: Dictionary = ChunkLibrary.CHUNKS[i]
		if layout["min"] > _next_y * map.intensity or i in _recent or not ChunkLibrary.can_use(layout, map):
			continue
		if since >= SETPIECE_DUE and not ChunkLibrary.is_setpiece(layout):
			continue
		if since < SETPIECE_REST and ChunkLibrary.is_setpiece(layout):
			continue
		allowed.append(i)
	var pick: int = allowed[rng.randi_range(0, allowed.size() - 1)]
	_recent.append(pick)
	if _recent.size() > MEMORY:
		_recent.pop_front()
	return ChunkLibrary.CHUNKS[pick]


func _spawn(layout: Dictionary, mirrored: bool) -> void:
	var flip: float = -1.0 if mirrored else 1.0
	var is_intro: bool = is_zero_approx(_next_y)
	var chunk: Chunk = Chunk.new()
	chunk.id = layout["id"]
	chunk.setpiece = ChunkLibrary.is_setpiece(layout)
	chunk.bottom = _next_y
	chunk.top = _next_y + ChunkLibrary.height_of(layout) * map.gap_scale
	if chunk.setpiece:
		_last_setpiece_y = _next_y
	path.add(chunk.bottom, 0.0, ShaftPath.HALF)
	for knot: Array in layout.get("shape", []):
		path.add(_next_y + float(knot[0]) * map.gap_scale, flip * float(knot[1]), knot[2])
	path.add(chunk.top, 0.0, ShaftPath.HALF)
	for item: Array in layout["items"]:
		_place(chunk, item, flip, is_intro)
	chunks.append(chunk)
	for run: Array in layout["coins"]:
		_coin_arc(chunk, run, flip)
	for node: Obstacle in chunk.nodes:
		if node is Bumper and is_zero_approx((node as Bumper).travel):
			_coin_bank_shot(chunk, node as Bumper)
	_next_y = chunk.top


func _place(chunk: Chunk, item: Array, flip: float, is_intro: bool) -> void:
	var kind: int = item[0]
	var value: float = item[3]
	var shifting: bool = kind == ChunkLibrary.Kind.MOVER
	if shifting:
		kind = ChunkLibrary.Kind.BUMPER
	var loose: bool = kind in [ChunkLibrary.Kind.LEDGE, ChunkLibrary.Kind.CRATE, ChunkLibrary.Kind.FAN]
	var jitter: float = rng.randf_range(-0.3, 0.3) if loose and not is_intro else 0.0
	var y: float = _next_y + float(item[2]) * map.gap_scale
	var at: Vector3 = Vector3(path.center(y) + flip * float(item[1]) + jitter, y, 0.0)
	var tilted: bool = kind in [ChunkLibrary.Kind.BUMPER, ChunkLibrary.Kind.RAMP, ChunkLibrary.Kind.PANE]
	var node: Obstacle = _pools[kind].acquire()
	node.activate(at, deg_to_rad(value) * flip if tilted and not shifting else 0.0)
	if node is Ledge:
		(node as Ledge).set_width(value if is_intro else value * map.ledge_width_scale)
	elif node is HazardFan:
		(node as HazardFan).spin_speed = value * flip * map.fan_speed_scale
		(node as HazardFan).set_size(map.fan_size)
	elif node is Bumper:
		(node as Bumper).launch_speed = map.bumper_launch
		(node as Bumper).set_glowing(map.theme == MapDef.Setting.TRENCH)
		(node as Bumper).set_travel(value * flip if shifting else 0.0)
	elif node is Crate:
		(node as Crate).set_powered(value > 0.5 or rng.randf() < POWERED_SHARE)
	elif node is Vent:
		(node as Vent).set_column(value * map.gap_scale, rng.randf_range(0.0, Vent.PERIOD))
	elif node is IcePane:
		(node as IcePane).set_length(float(item[4]))
	chunk.kinds.append(kind)
	chunk.nodes.append(node)


func _coin_arc(chunk: Chunk, run: Array, flip: float) -> void:
	var amount: int = run[5]
	for i: int in amount:
		var t: float = float(i) / (amount - 1)
		var y: float = _y_in(chunk, lerpf(float(run[1]), float(run[3]), t))
		var x: float = path.center(y) + flip * lerpf(float(run[0]), float(run[2]), t)
		_try_coin(chunk, Vector3(x, y + float(run[4]) * 4.0 * t * (1.0 - t), 0.0))


func _y_in(chunk: Chunk, layout_y: float) -> float:
	return chunk.bottom + layout_y * map.gap_scale


## Traces the exact flight a clean bumper launch produces.
func _coin_bank_shot(chunk: Chunk, bumper: Bumper) -> void:
	var velocity: Vector3 = bumper.launch_direction() * bumper.launch_speed
	var start: Vector3 = bumper.position + bumper.launch_direction() * 0.8
	for i: int in 6:
		var t: float = 0.1 + 0.095 * i
		if not _try_coin(chunk, start + Player.flight_offset(velocity, map.gravity, map.drag, t)):
			return


## Returns false once the coin would be inside a wall.
func _try_coin(chunk: Chunk, at: Vector3) -> bool:
	var span: Vector2 = path.span(at.y)
	if at.x < span.x + 0.7 or at.x > span.y - 0.7:
		return false
	for node: Obstacle in chunk.nodes:
		if node.blocks_coin(at - node.position):
			return true
	coins.spawn(at)
	return true


func _recycle(chunk: Chunk) -> void:
	for i: int in chunk.nodes.size():
		_pools[chunk.kinds[i]].release(chunk.nodes[i])
