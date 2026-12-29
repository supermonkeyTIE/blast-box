extends Node
## Headless suite:
##   godot --headless --path . --fixed-fps 60 res://tests/test_runner.tscn
## Exit code is the number of failed checks. Shards (see run_tests.sh) pass, after "--":
##   --only=_test_a,_test_b   --layouts=0,1   --seeds=100,101   --shard=name

const MAIN: PackedScene = preload("res://scenes/main.tscn")
const ALL_SEEDS: int = 8

var failures: int = 0
var checks: int = 0
var game: Game
var save_path: String = "user://test_blast_box.cfg"
var only: PackedStringArray = PackedStringArray()
var layouts: Array[int] = []
var seeds: Array[int] = []


func _ready() -> void:
	_run.call_deferred()


func _parse_args() -> void:
	for index: int in ChunkLibrary.CHUNKS.size():
		layouts.append(index)
	for i: int in ALL_SEEDS:
		seeds.append(100 + i)
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		if arg.begins_with("--only="):
			only = value.split(",")
		elif arg.begins_with("--layouts="):
			layouts.assign(Array(value.split(",")).map(func(s: String) -> int: return int(s)))
		elif arg.begins_with("--seeds="):
			seeds.assign(Array(value.split(",")).map(func(s: String) -> int: return int(s)))
		elif arg.begins_with("--shard="):
			save_path = "user://test_blast_box_%s.cfg" % value


func _run() -> void:
	_parse_args()
	for test: Callable in [
		_test_models, _test_boot, _test_recoil_and_shell_limit, _test_ledge_refill, _test_bumper, _test_crate,
		_test_fan, _test_slowmo, _test_mouse_and_touch, _test_coins, _test_game_over_and_retry,
		_test_sdk_guard, _test_all_layouts_climbable, _test_climb,
	]:
		if not only.is_empty() and not only.has(test.get_method()):
			continue
		_boot()
		await _ticks(2)
		var before: int = failures
		await test.call()
		print("%s %s" % ["ok  " if failures == before else "FAIL", test.get_method()])
		game.free()
		Engine.time_scale = 1.0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	print("%d checks, %d failures" % [checks, failures])
	get_tree().quit(failures)


func _boot() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	game = MAIN.instantiate() as Game
	game.save = SaveData.new(save_path)
	add_child(game)


func _check(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("  FAILED: ", what)


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


## Clears the shaft and hangs one obstacle in empty air.
func _isolate(kind: int, at: Vector3, tilt: float = 0.0) -> Obstacle:
	for chunk: ChunkSpawner.Chunk in game.spawner.chunks:
		for node: Obstacle in chunk.nodes:
			node.deactivate()
	game.coins.clear()
	game.spawner._next_y = 1.0e6  # nothing else streams in
	var obstacle: Obstacle = ChunkSpawner.SCENES[kind].instantiate() as Obstacle
	game.spawner.add_child(obstacle)
	obstacle.activate(at, tilt)
	return obstacle


func _drop_player(at: Vector3, velocity: Vector3 = Vector3.ZERO) -> void:
	game.player.respawn(at)
	game.player.grounded = false
	game.player.linear_velocity = velocity


func _test_models() -> void:
	for file: String in ResourceLoader.list_directory("res://assets/models"):
		if not file.ends_with(".glb"):
			continue
		var mesh: Mesh = MeshLib.first_mesh(load("res://assets/models/" + file) as PackedScene)
		var uvs: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		var cells: Dictionary[Vector2i, bool] = {}
		for uv: Vector2 in uvs:
			cells[Vector2i(uv * Vector2(8.0, 4.0))] = true
		_check(cells.size() >= 2, "%s uses several palette colours: %d" % [file, cells.size()])
		_check(mesh.surface_get_material(0) == Lava.PALETTE, "%s shares the palette material" % file)


func _test_boot() -> void:
	_check(game.state == Game.State.READY, "starts ready")
	_check(game.player.shells == 2, "starts with two shells")
	_check(game.spawner.chunks.size() >= 3, "chunks exist above the player")
	await _ticks(60)
	_check(game.player.grounded, "player rests on the start ledge")
	_check(is_equal_approx(game.lava.surface_y, Lava.START_Y), "slag waits for the first blast")


func _test_recoil_and_shell_limit() -> void:
	_drop_player(Vector3(0.0, 100.0, 0.0))
	_isolate(ChunkLibrary.Kind.CRATE, Vector3(0.0, 500.0, 0.0))
	game.fire(Vector3(1.0, -1.0, 0.0))
	await _ticks(2)
	var velocity: Vector3 = game.player.linear_velocity
	_check(velocity.x < -8.0 and velocity.y > 8.0, "recoil is opposite the aim: %s" % velocity)
	_check(game.player.shells == 1, "a blast uses one shell")
	game.fire(Vector3.DOWN)
	_check(game.player.shells == 0, "second blast empties the gun")
	_check(not game.player.fire(Vector3.DOWN), "third blast is refused")
	_check(absf(game.player.position.z) < 0.001, "stays on the 2.5D plane")
	_check(game.lava.rising, "slag rises after the first blast")


func _test_ledge_refill() -> void:
	await _ticks(20)
	game.fire(Vector3(0.0, -1.0, 0.0))
	_check(game.player.shells == 1, "shell spent")
	await _ticks(12)
	_check(game.player.shells == 1, "no refill while airborne")
	await _ticks(130)
	_check(game.player.shells == 2 and game.player.grounded, "landing refills")


func _test_bumper() -> void:
	var bumper: Bumper = _isolate(ChunkLibrary.Kind.BUMPER, Vector3(0.0, 100.0, 0.0), deg_to_rad(-30.0)) as Bumper
	_drop_player(Vector3(0.0, 103.0, 0.0))
	game.fire(Vector3.UP)
	_check(game.player.shells == 1, "shell spent before the bounce")
	var fastest: Vector3 = Vector3.ZERO
	for i: int in 40:
		await _ticks(1)
		if game.player.linear_velocity.y > fastest.y:
			fastest = game.player.linear_velocity
	_check(fastest.length() > 14.0 and fastest.x > 5.0, "launched along the pad: %s" % fastest)
	_check(game.player.shells == 2, "bumper refills")
	_drop_player(bumper.position + Vector3(0.0, -2.2, 0.0), Vector3(0.0, 12.0, 0.0))
	await _ticks(20)
	_check(game.player.position.y < 99.0 and game.player.linear_velocity.y < 0.0, "underside hit rebounds down")


func _test_crate() -> void:
	var crate: Crate = _isolate(ChunkLibrary.Kind.CRATE, Vector3(0.0, 100.0, 0.0)) as Crate
	_drop_player(Vector3(0.0, 97.0, 0.0), Vector3(0.0, 14.0, 0.0))
	game.player.shells = 0
	await _ticks(20)
	_check(not crate.active and not crate.visible, "crate broke")
	_check(game.player.shells == 2, "crate refills")
	_check(game.player.linear_velocity.y > 3.0, "player keeps climbing")
	await _ticks(120)
	_check(game.run_coins == Game.COINS_PER_CRATE, "crate coins collected: %d" % game.run_coins)


func _test_fan() -> void:
	_isolate(ChunkLibrary.Kind.FAN, Vector3(0.0, 100.0, 0.0))
	_drop_player(Vector3(0.6, 102.6, 0.0), Vector3(0.0, -8.0, 0.0))
	game.player.shells = 1
	var fastest: float = 0.0
	for i: int in 30:
		await _ticks(1)
		fastest = maxf(fastest, game.player.linear_velocity.y)
	_check(fastest > 6.0, "fan swats the player away: %f" % fastest)
	_check(game.player.shells == 1, "fan does not refill")


func _test_slowmo() -> void:
	_isolate(ChunkLibrary.Kind.CRATE, Vector3(0.0, 900.0, 0.0))
	_drop_player(Vector3(0.0, 200.0, 0.0))
	game.state = Game.State.PLAYING
	game.aim.holding = true
	for i: int in 30:
		await get_tree().process_frame
	_check(is_equal_approx(Engine.time_scale, 0.25), "holding in mid-air slows time: %f" % Engine.time_scale)
	for i: int in 70:
		await get_tree().process_frame
	_check(is_equal_approx(Engine.time_scale, 1.0), "slow-mo runs out after 1.2 s")
	game.player.refill()
	_check(is_equal_approx(game.time_fx.budget, 1.2), "refill restores slow-mo")


func _test_mouse_and_touch() -> void:
	await _ticks(20)
	var on_player: Vector2 = game.camera.unproject_position(game.player.position)
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = on_player + Vector2(0.0, 120.0)
	press.pressed = true
	game.aim._unhandled_input(press)
	_check(game.aim.holding and game.player.shells == 2, "press aims without firing")
	_check(game.aim.direction.y < -0.95, "mouse below the box aims down: %s" % game.aim.direction)
	press.pressed = false
	game.aim._unhandled_input(press)
	_check(game.player.shells == 1, "release fires")

	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = Vector2(300.0, 300.0)
	game.aim._unhandled_input(touch)
	var drag: InputEventScreenDrag = InputEventScreenDrag.new()
	drag.position = Vector2(220.0, 380.0)
	game.aim._unhandled_input(drag)
	_check(game.aim.direction.x < -0.6 and game.aim.direction.y < -0.6, "drag sets the aim")
	touch.pressed = false
	touch.position = drag.position
	game.aim._unhandled_input(touch)
	_check(game.player.shells == 0, "lifting the finger fires")


func _test_coins() -> void:
	_isolate(ChunkLibrary.Kind.CRATE, Vector3(0.0, 900.0, 0.0))
	_drop_player(Vector3(0.0, 100.0, 0.0))
	game.coins.spawn(Vector3(1.5, 99.0, 0.0))
	game.coins.spawn(Vector3(5.0, 130.0, 0.0))
	await _ticks(20)
	_check(game.run_coins == 1, "nearby coin is pulled in")
	_check(game.coins.count == 1, "distant coin stays")


func _test_game_over_and_retry() -> void:
	game.fire(Vector3.DOWN)
	await _ticks(20)
	var reached: int = game.height
	_check(reached >= 2, "height is tracked: %d" % reached)
	game.run_coins = 4
	var pooled: int = game.spawner.nodes_created()
	game.lava.surface_y = game.player.position.y + 1.0
	await _ticks(2)
	_check(game.state == Game.State.DEAD, "slag ends the run")
	_check((game.hud.get_node("Over") as Control).visible, "results are shown")
	var loaded: SaveData = SaveData.new(save_path)
	_check(loaded.best_height == game.height and loaded.total_coins == 4, "progress is saved")
	await get_tree().create_timer(0.1).timeout
	OS.delay_msec(400)
	var space: InputEventKey = InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	game.hud._input(space)
	_check(game.state == Game.State.READY, "space restarts instantly")
	await _ticks(30)
	_check(game.player.grounded and game.player.visible, "player is back on the start ledge")
	_check(game.run_coins == 0 and game.height == 0, "run counters reset: %d coins, %d m" % [game.run_coins, game.height])
	_check(game.spawner.nodes_created() == pooled, "retry reuses pooled nodes")
	# Dying high up must not leak the old height into the next run's streaming.
	_drop_player(Vector3(0.0, 400.0, 0.0))
	game.state = Game.State.PLAYING
	for i: int in 3:
		await get_tree().process_frame
	game.start_run()
	for i: int in 3:
		await get_tree().process_frame
	_check(game.spawner.chunks.size() < 6 and game.height == 0, "retry from high up starts clean: %d chunks, %d m" % [
		game.spawner.chunks.size(), game.height])


func _test_sdk_guard() -> void:
	_check(not game.sdk.is_available(), "SDK is off outside the web")
	for i: int in 5:
		game.sdk.gameplay_start()
		game.sdk.gameplay_stop()
	game.sdk.happy_time()
	await game.sdk.maybe_midgame_ad()
	_check(not get_tree().paused, "no ad pause on desktop")


## Stacks each layout (both mirrors) on itself. One success in five seeded tries proves the
## geometry is beatable; the autopilot is not a perfect player.
func _test_all_layouts_climbable() -> void:
	for index: int in layouts:
		for mirrored: bool in [false, true]:
			var results: Array[int] = []
			for attempt: int in 5:
				results.append(await _climb_layout(index, mirrored, attempt))
				if results[-1] > 42:
					break
			_check(results[-1] > 42, "layout %d mirrored=%s climbable, got %s m" % [index, mirrored, results])
			print("  layout %d mirrored=%s: %s" % [index, mirrored, results])


func _climb_layout(index: int, mirrored: bool, attempt: int) -> int:
	game.start_run()
	while game.spawner.chunks.size() > 1:
		var extra: ChunkSpawner.Chunk = game.spawner.chunks.pop_back()
		for i: int in extra.nodes.size():
			game.spawner._pools[extra.kinds[i]].release(extra.nodes[i])
	game.spawner.rng.seed = 500 + attempt
	game.spawner._next_y = ChunkLibrary.HEIGHT
	for i: int in 4:
		game.spawner._spawn(ChunkLibrary.CHUNKS[index], mirrored)
	var pilot: Autopilot = Autopilot.new()
	pilot.bias = attempt * 1.3
	for i: int in 60 * 40:
		await _ticks(1)
		pilot.tick(game, 1.0 / 60.0)
		if game.state == Game.State.DEAD or game.height > 42:
			break
	return game.height


func _test_climb() -> void:
	var pooled: int = game.spawner.nodes_created()
	var heights: Array[int] = []
	var most_coins: int = 0
	for run: int in seeds:
		game.spawner.rng.seed = run
		game.start_run()
		var pilot: Autopilot = Autopilot.new()
		for i: int in 60 * 90:
			await _ticks(1)
			pilot.tick(game, 1.0 / 60.0)
			most_coins = maxi(most_coins, game.coins.count)
			if game.state == Game.State.DEAD:
				break
		heights.append(game.height)
		print("  run %d: %d m, %d coins, %d shots, slag %.0f m" % [
			run, game.height, game.run_coins, pilot.shots, game.lava.surface_y])
	heights.sort()
	if heights.size() == ALL_SEEDS:  # shards leave the median to run_tests.sh
		_check(heights[4] > 60, "median autopilot run clears 60 m: %s" % [heights])
	_check(game.spawner.nodes_created() == pooled, "pools never grow: %d -> %d" % [
		pooled, game.spawner.nodes_created()])
	_check(most_coins < CoinField.CAPACITY, "coin capacity holds: %d" % most_coins)
