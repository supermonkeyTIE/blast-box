extends Node
## Headless suite:
##   godot --headless --path . --fixed-fps 60 res://tests/test_runner.tscn
## Exit code is the number of failed checks. Shards (see run_tests.sh) pass, after "--":
##   --only=_test_a,_test_b   --part=0/3 (every third layout)   --seeds=100,101   --shard=name
##   --map=cryo (layout tests cover what that map can spawn, with its physics)   --maxed (all upgrades bought)

const MAIN: PackedScene = preload("res://scenes/main.tscn")
const ALL_SEEDS: int = 8

var failures: int = 0
var checks: int = 0
var game: Game
var save_path: String = "user://test_blast_box.cfg"
var only: PackedStringArray = PackedStringArray()
var part: int = 0
var parts: int = 1
var seeds: Array[int] = []
var map_id: StringName = &"foundry"
var maxed: bool = false


func _ready() -> void:
	_run.call_deferred()


func _parse_args() -> void:
	for i: int in ALL_SEEDS:
		seeds.append(100 + i)
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		if arg.begins_with("--only="):
			only = value.split(",")
		elif arg.begins_with("--part="):
			part = int(value.get_slice("/", 0))
			parts = int(value.get_slice("/", 1))
		elif arg.begins_with("--seeds="):
			seeds.assign(Array(value.split(",")).map(func(s: String) -> int: return int(s)))
		elif arg.begins_with("--map="):
			map_id = StringName(value)
		elif arg == "--maxed":
			maxed = true
		elif arg.begins_with("--shard="):
			save_path = "user://test_blast_box_%s.cfg" % value


func _run() -> void:
	_parse_args()
	for test: Callable in [
		_test_models, _test_boot, _test_recoil_and_shell_limit, _test_ledge_refill, _test_bumper, _test_crate,
		_test_fan, _test_slowmo, _test_mouse_and_touch, _test_coins, _test_game_over_and_retry,
		_test_sdk_guard, _test_skins_and_audio, _test_save_data, _test_menu_to_game_over_flow, _test_revive,
		_test_upgrades_apply, _test_maps_differ, _test_shop_catalog, _test_map_pages, _test_trails, _test_skyway_wind,
		_test_abyss_water, _test_start_grace, _test_tutorial_flow, _test_tutorial_saving, _test_tutorial_layout,
		_test_shop_focus_labels, _test_powerups, _test_powered_share, _test_chunk_pacing, _test_shaft_shapes,
		_test_wall_slides, _test_cryo_mechanics, _test_shifting_bumper, _test_all_layouts_climbable, _test_climb,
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
	OS.delay_msec(120)  # lets the audio thread drop its last playbacks
	await _ticks(4)
	get_tree().quit(failures)


func _boot() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	game = MAIN.instantiate() as Game
	game.save = SaveData.new(save_path)
	add_child(game)
	game.start_run()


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


## Screens ignore input for a moment after opening.
func _disarm_lockout() -> void:
	OS.delay_msec(Screen.LOCKOUT_MSEC + 30)
	await get_tree().process_frame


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
	_check(game.warmup.is_busy(), "effects are drawn during load")
	_check(game.state == Game.State.READY, "starts ready")
	_check(game.player.shells == 2, "starts with two shells")
	_check(not game.menu.visible, "menu is closed during a run")
	_check(game.spawner.chunks.size() >= 3, "chunks exist above the player")
	await _ticks(60)
	_check(not game.warmup.is_busy() and game.warmup.get_child_count() == 0, "warm-up cleans up after itself")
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
	_check(game.run_coins == game.map.coins_per_crate, "crate coins collected: %d" % game.run_coins)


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
	for i: int in 110:
		await get_tree().process_frame
	_check(is_equal_approx(Engine.time_scale, 0.25), "slow-mo still runs after 2.3 s: %f" % Engine.time_scale)
	for i: int in 30:
		await get_tree().process_frame
	_check(is_equal_approx(Engine.time_scale, 1.0), "slow-mo runs out after 2.6 s")
	game.player.refill()
	_check(is_equal_approx(game.time_fx.budget, 2.6), "refill restores slow-mo")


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
	_check(game.state == Game.State.OFFER and game.revive.visible, "slag offers the revive first")
	game.revive.decline()
	_check(game.state == Game.State.OFFER, "an accidental early click does not skip the offer")
	await _disarm_lockout()
	game.revive.decline()
	_check(game.state == Game.State.DEAD, "declining ends the run")
	_check(game.game_over.visible and not game.revive.visible, "results are shown")
	var loaded: SaveData = SaveData.new(save_path)
	_check(loaded.best_for(&"foundry") == game.height and loaded.coins == 4, "progress is saved")
	await _disarm_lockout()
	var space: InputEventKey = InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	game.game_over._unhandled_input(space)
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
	_check(game.sdk.can_reward() and await game.sdk.rewarded_ad(), "desktop simulates rewarded ads")


func _test_skins_and_audio() -> void:
	var nozzle: Node = game.visual.get_node("Model").find_child("Nozzle", true, false)
	for skin: SkinDef in Catalog.SKINS:
		game.visual.set_skin(skin)
		var size: Vector3 = game.visual._body.mesh.get_aabb().size
		_check(size.x > 0.85 and size.x < 1.2 and size.y > 0.75 and size.y < 1.25, "%s fits the box: %s" % [skin.id, size])
		_check(game.visual._body.mesh.surface_get_material(0) == Lava.PALETTE, "%s shares the palette" % skin.id)
	_check(is_instance_valid(nozzle), "nozzle survives skin swaps")
	_check(((game.player.get_node("Shape") as CollisionShape3D).shape as BoxShape3D).size.is_equal_approx(Vector3.ONE * 0.94), "collision never changes")
	for style: BlastStyle in Catalog.BLASTS:
		_check(Sfx.CLIPS.has(style.sound), "%s has a sound" % style.id)
		game.blasts.equip(style)
		# Fire the same pooled effect at two places; particles must follow the second one.
		var effect: BlastEffect = game.blasts._effects[0]
		effect.play(style, Vector3(0.0, 0.0, -40.0), Vector3.DOWN)
		await _ticks(2)
		effect.play(style, Vector3.ZERO, Vector3.DOWN)
		await _ticks(3)
		_check(effect._sparks.local_coords and effect._puffs.local_coords, "%s sparks stay with their blast" % style.id)
	for clip: StringName in Sfx.CLIPS:
		_check(Sfx.CLIPS[clip].get_length() > 0.05, "%s is audible" % clip)
	_check(Sfx.coin_pitch(5) > Sfx.coin_pitch(4) and Sfx.coin_pitch(4) > Sfx.coin_pitch(0), "coin combo climbs")
	game.menu.mute_toggled.emit(true)
	_check(AudioServer.is_bus_mute(0) and SaveData.new(save_path).muted, "mute works and persists")
	game.sfx.set_mute(&"ad", true)
	game.menu.mute_toggled.emit(false)
	_check(AudioServer.is_bus_mute(0), "an ad keeps the game silent")
	game.sfx.set_mute(&"ad", false)
	_check(not AudioServer.is_bus_mute(0), "sound returns")


func _test_save_data() -> void:
	var legacy: ConfigFile = ConfigFile.new()
	legacy.set_value("progress", "best_height", 68)
	legacy.set_value("progress", "total_coins", 28)
	legacy.save(save_path)
	var data: SaveData = SaveData.new(save_path)
	_check(data.coins == 28 and data.best_for(&"foundry") == 68, "Pass 1 saves carry over")
	_check(not data.buy_upgrade(Catalog.AMMO) and data.coins == 28, "cannot overspend")
	_check(not data.owns(Catalog.KIND_MAP, &"cryo"), "cryo is locked below 75 m")
	data.commit_run(&"foundry", 80, 100)
	_check(data.owns(Catalog.KIND_MAP, &"cryo") and not data.owns(Catalog.KIND_MAP, &"scrapyard"), "75 m unlocks cryo for free")
	_check(data.buy_upgrade(Catalog.MAGNET) and data.coins == 78, "upgrade charges its price")
	var again: SaveData = SaveData.new(save_path)
	_check(again.level(Catalog.MAGNET) == 1 and again.coins == 78 and again.best_for(&"foundry") == 80, "purchases persist")

	var json: Array[String] = [""]
	again.saved.connect(func(text: String) -> void: json[0] = text)
	again.add_coins(500)
	_check(not json[0].contains("'") and not json[0].contains("\\"), "cloud text is safe to embed")
	var device: SaveData = SaveData.new(save_path + ".other")
	_check(device.merge_cloud(json[0]) and device.coins == 578 and device.level(Catalog.MAGNET) == 1, "newer cloud save is adopted")
	_check(not again.merge_cloud(json[0]), "equal cloud save is ignored")
	_check(not again.merge_cloud("not json") and not again.merge_cloud(""), "broken cloud data is ignored")
	_check(device.merge_cloud('{"revision":9999,"coins":-5,"levels":{"ammo":99},"owned":{"skin":["nope"]},"equipped":{"skin":"lucky_die"}}'), "tampered save loads")
	_check(device.coins == 0 and device.level(Catalog.AMMO) == 2 and device.equipped[Catalog.KIND_SKIN] == &"foundry_bot", "tampered values are clamped")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path + ".other"))


## Menu, upgrade, map, skin, blast, play, die, double, shop, all through the screens' signals.
func _test_menu_to_game_over_flow() -> void:
	game.open_menu()
	await _ticks(3)
	_check(game.state == Game.State.MENU and game.menu.visible and game.visual.visible, "menu shows the hovering box")
	_check(not game.player.visible and not game.aim.enabled, "no gameplay behind the menu")
	_check(game.spawner.chunks.is_empty(), "showcase shaft is clean")
	_check(not game.menu._badge.visible, "no badge when broke")
	game.save.add_coins(3000)
	game.menu.refresh()
	_check(game.menu._badge.visible, "badge appears when an upgrade is affordable")

	game.menu.shop_pressed.emit()
	_check(game.shop.visible and not game.menu.visible, "shop opens")
	game.shop.buy_upgrade(Catalog.AMMO)
	game.shop.buy_upgrade(Catalog.POWER)
	_check(game.player.max_shells == 3 and is_equal_approx(game.player.recoil_speed, 16.3), "upgrades apply at once")
	game.shop.select_tab(Catalog.KIND_SKIN)
	var bot: Mesh = game.visual._body.mesh
	game.shop.preview(Catalog.KIND_SKIN, &"lucky_die")
	_check(game.visual._body.mesh != bot and game.save.equipped[Catalog.KIND_SKIN] == &"foundry_bot", "preview does not equip")
	game.shop.closed.emit()
	_check(game.visual._body.mesh == bot, "leaving the shop drops the preview")
	game.menu.shop_pressed.emit()
	game.shop.select_tab(Catalog.KIND_SKIN)
	game.shop.buy_or_equip(Catalog.KIND_SKIN, &"retro_crt")
	game.shop.select_tab(Catalog.KIND_BLAST)
	game.shop.buy_or_equip(Catalog.KIND_BLAST, &"plasma")
	_check(game.save.equipped[Catalog.KIND_SKIN] == &"retro_crt" and game.blasts.style.id == &"plasma", "skin and blast equipped")
	_check(game.save.coins == 3000 - 150 - 80 - 300 - 300, "prices add up: %d" % game.save.coins)
	game.shop.closed.emit()

	game.menu.maps_pressed.emit()
	_check(game.map_select.visible, "map select opens")
	game.map_select.choose(&"cryo")
	var ledge: Ledge = game.spawner._pools[ChunkLibrary.Kind.LEDGE]._free[0] as Ledge
	_check(game.map.id == &"cryo", "map switches live")
	_check(is_equal_approx(ledge.physics_material_override.friction, 0.32), "cryo ledges are slippery")
	game.map_select.closed.emit()

	game.menu.play_pressed.emit()
	await _ticks(20)
	_check(game.state == Game.State.READY and game.player.grounded and game.player.shells == 3, "run starts with upgrades")
	_check((game.indicator.get_node("Pips/C") as Node3D).visible and not (game.indicator.get_node("Pips/D") as Node3D).visible, "three pips are shown")
	for i: int in 3:
		game.fire(Vector3.DOWN)
	_check(game.player.shells == 0 and game.state == Game.State.PLAYING, "all three shells fire")
	game.run_coins = 5
	var before: int = game.save.coins
	game.lava.surface_y = game.player.position.y + 1.0
	await _ticks(2)
	await _disarm_lockout()
	game.revive.decline()
	var earned: int = game.save.coins - before
	_check(game.state == Game.State.DEAD and earned == 8, "cryo pays 1.5x: %d" % earned)
	await _disarm_lockout()
	await game.double_coins()
	_check(game.save.coins == before + 16, "rewarded ad doubles the coins")
	_check(game.game_over._double.disabled, "only once per run")
	game.game_over.shop_pressed.emit()
	_check(game.shop.visible and not game.game_over.visible, "shop opens from the results")
	game.shop.closed.emit()
	game.menu.play_pressed.emit()
	await _ticks(2)
	_check(game.state == Game.State.READY and game.player.visible and not game.player.freeze, "and back into a run")


func _test_revive() -> void:
	await _ticks(10)
	game.fire(Vector3.DOWN)
	await _ticks(20)
	game.run_coins = 7
	game.lava.surface_y = game.player.position.y + 1.0
	await _ticks(2)
	var surface: float = game.lava.surface_y
	await _disarm_lockout()
	await game.accept_revive()
	_check(game.state == Game.State.THRUST and not game.revive.visible, "thruster ignites")
	await _ticks(55)
	_check(game.state == Game.State.PLAYING and game.player.shells == game.player.max_shells, "control returns with full shells")
	_check(game.player.position.y > surface + Game.REVIVE_HEIGHT - 1.0, "launched 15 m above the slag: %f" % (game.player.position.y - surface))
	_check(absf(game.player.position.x) < ShaftWalls.HALF_WIDTH and game.run_coins >= 7, "inside the shaft, coins kept")
	game.lava.surface_y = game.player.position.y + 1.0
	await _ticks(2)
	_check(game.state == Game.State.DEAD, "no second revive in one run")
	game.start_run()
	game.state = Game.State.PLAYING
	game.lava.surface_y = game.player.position.y + 1.0
	await _ticks(2)
	_check(game.state == Game.State.OFFER, "a new run offers it again")


func _test_upgrades_apply() -> void:
	for entry: Dictionary in Catalog.UPGRADES:
		game.save.levels[entry["id"]] = (entry["costs"] as Array).size()
		_check(game.save.upgrade_cost(entry["id"]) == -1, "%s maxes out" % entry["id"])
	game.apply_loadout()
	game.start_run()
	_check(game.player.shells == 4 and is_equal_approx(game.player.recoil_speed, 17.9), "ammo 4, recoil 17.9")
	_check(is_equal_approx(game.time_fx.budget, 4.6), "slow-mo 4.6 s")
	_isolate(ChunkLibrary.Kind.CRATE, Vector3(0.0, 900.0, 0.0))
	_drop_player(Vector3(0.0, 100.0, 0.0))
	game.coins.spawn(Vector3(4.4, 99.0, 0.0))
	await _ticks(25)
	_check(game.run_coins == 1, "magnet reaches 4.5 m")


func _test_maps_differ() -> void:
	var speeds: Array[float] = []
	for entry: MapDef in Catalog.MAPS:
		speeds.append(entry.speed_at(50.0))
		game.save.owned[Catalog.KIND_MAP].append(entry.id)
		game.save.equip(Catalog.KIND_MAP, entry.id)
		game.apply_loadout()
		game.start_run()
		await _ticks(5)
		_check(game.lava.PALETTE.get_shader_parameter("lava_color") == entry.hazard_glow, "%s glow applied" % entry.id)
	for i: int in speeds.size() - 1:
		_check(speeds[i] < speeds[i + 1] and Catalog.MAPS[i].coin_multiplier < Catalog.MAPS[i + 1].coin_multiplier, "map %d is harder and pays more: %s" % [i + 1, speeds])


func _select_map(id: StringName) -> void:
	game.save.owned[Catalog.KIND_MAP].append(id)
	game.save.equip(Catalog.KIND_MAP, id)
	game.apply_loadout()
	game.wind.rng.seed = 7
	game.start_run()


## Buys, equips and reloads every cosmetic through the shop screen.
func _test_shop_catalog() -> void:
	game.open_shop()
	_check(game.shop._tabs.size() == 4, "shop has four tabs")
	_check(Catalog.SKINS.size() == 9 and Catalog.BLASTS.size() == 8 and Catalog.TRAILS.size() == 6, "catalog is complete")
	for kind: StringName in [Catalog.KIND_SKIN, Catalog.KIND_BLAST, Catalog.KIND_TRAIL]:
		game.shop.select_tab(kind)
		var items: Array[Resource] = Catalog.items(kind)
		_check(game.shop._list.get_child_count() == items.size(), "%s tab lists everything" % kind)
		for item: Resource in items:
			var id: StringName = item.get("id")
			var cost: int = item.get("cost")
			if cost > 0:
				game.save.coins = cost - 1
				game.shop.buy_or_equip(kind, id)
				_check(not game.save.owns(kind, id) and game.save.coins == cost - 1, "%s needs its full price" % id)
				game.save.coins = cost
			game.shop.buy_or_equip(kind, id)
			_check(game.save.equipped[kind] == id and (cost == 0 or game.save.coins == 0), "%s bought and equipped" % id)
			var loaded: SaveData = SaveData.new(save_path)
			_check(loaded.owns(kind, id) and loaded.equipped[kind] == id, "%s survives a restart" % id)
	_check(game.trail.style.id == game.save.equipped[Catalog.KIND_TRAIL], "trail is live")
	var cloud: Array[String] = [""]
	game.save.saved.connect(func(text: String) -> void: cloud[0] = text)
	game.save.add_coins(1)
	var device: SaveData = SaveData.new(save_path + ".other")
	_check(device.merge_cloud(cloud[0]) and device.equipped[Catalog.KIND_TRAIL] == &"rainbow", "trails travel through the cloud save")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path + ".other"))


func _test_map_pages() -> void:
	game.open_maps()
	_check(game.map_select.page_count() == 2 and game.map_select._cards.get_child_count() == 3, "first page shows three maps")
	game.map_select.turn_page(1)
	_check(game.map_select._cards.get_child_count() == 2 and game.map_select._next.disabled, "second page shows the rest")
	game.map_select.turn_page(1)
	_check(game.map_select.page == 1, "paging stops at the end")
	game.map_select.choose(&"skyway")
	_check(game.map.id == &"foundry", "skyway starts locked")
	game.save.commit_run(&"foundry", 220, 0)
	game.map_select.choose(&"skyway")
	_check(game.map.id == &"skyway" and not game.save.owns(Catalog.KIND_MAP, &"abyss"), "220 m opens skyway, not abyss")
	game.save.coins = 900
	game.map_select.choose(&"abyss")
	_check(game.map.id == &"abyss" and game.save.coins == 0, "900 coins open abyss")
	game.open_maps()
	_check(game.map_select.page == 1, "opens on the page of the selected map")


func _test_trails() -> void:
	_isolate(ChunkLibrary.Kind.CRATE, Vector3(0.0, 900.0, 0.0))
	for style: TrailDef in Catalog.TRAILS:
		game.trail.equip(style)
		_drop_player(Vector3(0.0, 200.0, 0.0), Vector3(9.0, 14.0, 0.0))
		game.state = Game.State.PLAYING
		var most: int = 0
		for i: int in 24:
			await get_tree().process_frame
			most = maxi(most, game.trail.live_count())
		_check(most >= 3 and most < FlightTrail.CAPACITY, "%s follows the flight: %d pieces" % [style.id, most])
	_drop_player(Vector3(0.0, 300.0, 0.0))
	await get_tree().process_frame
	await get_tree().process_frame
	var far: int = 0
	for i: int in FlightTrail.CAPACITY:
		if game.trail._age[i] < game.trail.style.lifetime and game.trail._pos[i].y > 230.0 and game.trail._pos[i].y < 295.0:
			far += 1
	_check(far == 0, "teleports leave no trail behind")
	game.start_run()
	await get_tree().process_frame
	_check(game.trail.live_count() == 0, "a new run starts clean")


func _test_skyway_wind() -> void:
	_check(is_zero_approx(game.wind.strength), "foundry has no wind")
	_select_map(&"skyway")
	_isolate(ChunkLibrary.Kind.CRATE, Vector3(0.0, 900.0, 0.0))
	game.state = Game.State.PLAYING
	var warned: Array[int] = [0]
	game.wind.warned.connect(func() -> void: warned[0] += 1)
	for i: int in 60 * 6:
		game.wind.step(1.0 / 60.0)
		if warned[0] > 0:
			break
	_check(warned[0] == 1 and is_zero_approx(game.wind.push()), "streaks warn before the push")
	_check(not is_zero_approx(game.wind.push(Wind.WARNING_TIME + 0.1)), "the coming push is predictable")
	while game.wind.phase == Wind.Phase.WARNING:
		game.wind.step(1.0 / 60.0)
	_drop_player(Vector3(0.0, 200.0, 0.0))
	await _ticks(30)
	var drift: float = game.player.linear_velocity.x
	_check(signf(drift) == game.wind.side and absf(drift) > 1.0 and absf(drift) < 3.0, "gust pushes gently: %f" % drift)
	_check(game.walls._scaffolds.visible and not game.walls._sides.visible and game.backdrop._sky.visible, "open air: scaffolding, no walls")


func _test_abyss_water() -> void:
	var speeds: Array[float] = []
	for id: StringName in [&"foundry", &"abyss"]:
		_select_map(id)
		_isolate(ChunkLibrary.Kind.CRATE, Vector3(0.0, 900.0, 0.0))
		_drop_player(Vector3(0.0, 200.0, 0.0))
		await _ticks(40)
		speeds.append(-game.player.linear_velocity.y)
	_check(speeds[1] < speeds[0] * 0.75 and speeds[1] > 4.0, "sinking is slower than falling: %s" % [speeds])
	var from: Vector3 = Vector3(0.0, 200.0, 0.0)
	_drop_player(from, Vector3(6.0, 12.0, 0.0))
	await _ticks(45)
	var predicted: Vector3 = from + Player.flight_offset(Vector3(6.0, 12.0, 0.0), game.map.gravity, game.map.drag, 0.75)
	_check(game.player.position.distance_to(predicted) < 0.6, "aim dots match the water: %s vs %s" % [game.player.position, predicted])
	_check(game.sfx.world_pitch < 0.9 and game.sfx.world_layer == &"bubbles", "sound is muffled")
	var bumper: Bumper = _isolate(ChunkLibrary.Kind.BUMPER, Vector3(0.0, 500.0, 0.0)) as Bumper
	var plain: Mesh = bumper._pad.mesh
	bumper.set_glowing(true)
	_check(bumper._pad.mesh != plain, "bumpers glow")
	_select_map(&"foundry")
	_check(is_zero_approx(game.player.linear_damp) and game.sfx.world_pitch == 1.0, "leaving the water restores everything")


func _test_start_grace() -> void:
	await _ticks(200)
	_check(is_equal_approx(game.lava.surface_y, Lava.START_Y), "slag sleeps until the first shot")
	game.fire(Vector3.DOWN)
	_drop_player(Vector3(0.0, 5.0, 0.0))
	game.player.freeze = true
	await _ticks(170)
	_check(is_equal_approx(game.lava.surface_y, Lava.START_Y), "and for 3 s after it")
	await _ticks(30)
	_check(game.lava.surface_y > Lava.START_Y, "then it rises")
	var foundry: MapDef = Catalog.MAPS[0]
	_check(is_equal_approx(foundry.speed_at(0.0), 1.3 * 0.6), "foundry starts gently: %f" % foundry.speed_at(0.0))
	_check(foundry.speed_at(29.9) < foundry.speed_at(30.0) and foundry.speed_at(10.0) < foundry.speed_at(20.0), "and eases up smoothly")
	_check(is_equal_approx(foundry.speed_at(30.0), 1.3 + 30.0 * 0.011), "full speed from 30 m")
	_check(is_equal_approx(Catalog.MAPS[1].speed_at(0.0), 1.65) and is_equal_approx(Catalog.MAPS[2].speed_at(0.0), 1.95), "later maps keep their speed")


func _test_tutorial_flow() -> void:
	var prompt: TutorialPrompt = game.hud._prompt
	_check(game.tutorial.step == Tutorial.Step.AIM and prompt.visible, "a new player gets the first prompt")
	_check(prompt._text == "HOLD & AIM TO SLOW TIME" and game.indicator.coaching, "it teaches aiming")
	_check(prompt.size.y > 40.0 and prompt.size.y < 160.0, "the very first prompt is a compact banner: %s" % prompt.size)
	_check(not (game.hud.get_node("Run/Hint") as Label).visible, "the static hint stays out of the way")
	await _ticks(20)
	game.aim.holding = true
	for i: int in 200:
		await get_tree().process_frame
	_check(prompt._text == "RELEASE TO BLAST OPPOSITE" and not game.indicator.coaching, "aiming advances it")
	_check(is_equal_approx(game.lava.surface_y, Lava.START_Y), "slag is paused while learning to aim")
	game.aim.holding = false
	await _ticks(2)
	_check(game.tutorial.step == Tutorial.Step.AIM, "a cancelled touch goes back a step")
	game.aim.holding = true
	for i: int in 30:
		await get_tree().process_frame
	_check(is_equal_approx(Engine.time_scale, 0.25), "the first aim really slows time")
	_isolate(ChunkLibrary.Kind.CRATE, Vector3(0.0, 900.0, 0.0))
	_drop_player(Vector3(0.0, 100.0, 0.0))
	game.aim._release()
	_check(game.state == Game.State.PLAYING and prompt._text == "LAND OR BREAK CRATES TO RELOAD", "the shot advances it")
	_check(is_equal_approx(game.time_fx.budget, 2.6), "practice did not use up slow-mo")
	_check(not game.save.tutorial_completed, "not complete yet")
	game.player.refill()
	for i: int in 60:
		await get_tree().process_frame
	_check(game.tutorial.step == Tutorial.Step.RELOAD, "an instant reload still leaves time to read")
	for i: int in 30:
		await get_tree().process_frame
	_check(not game.tutorial.is_active() and game.save.tutorial_completed, "reloading completes it")
	_check(prompt.visible and prompt.modulate.a < 1.0, "the prompt fades")
	for i: int in 40:
		await get_tree().process_frame
	_check(not prompt.visible, "and is gone")


func _test_tutorial_saving() -> void:
	game.open_menu()
	_check(not game.tutorial.is_active() and not game.save.tutorial_completed, "leaving before a shot does not complete it")
	game.start_run()
	_isolate(ChunkLibrary.Kind.CRATE, Vector3(0.0, 900.0, 0.0))
	_drop_player(Vector3(0.0, 100.0, 0.0))
	game.fire(Vector3.DOWN)
	for i: int in 200:
		await get_tree().process_frame
	_check(game.tutorial.is_active(), "without a reload the prompt is still up after 3.3 s")
	for i: int in 20:
		await get_tree().process_frame
	_check(game.save.tutorial_completed and SaveData.new(save_path).tutorial_completed, "3.5 s completes and persists it")
	game.start_run()
	await _ticks(2)
	_check(not game.tutorial.is_active() and not game.hud._prompt.visible, "repeat runs are not interrupted")
	_check((game.hud.get_node("Run/Hint") as Label).visible, "repeat runs keep the short hint")
	game.save.tutorial_completed = false
	game.start_run()
	game.fire(Vector3.DOWN)
	game.lava.surface_y = game.player.position.y + 1.0
	await _ticks(2)
	_check(game.save.tutorial_completed and not game.hud._prompt.visible, "dying after the first shot completes it")

	var veteran: SaveData = SaveData.new(save_path + ".veteran")
	_check(not veteran.tutorial_completed, "a fresh save has not seen it")
	_check(veteran.merge_cloud('{"revision":9,"bests":{"foundry":40}}') and veteran.tutorial_completed, "saves older than the tutorial skip it")
	_check(veteran.merge_cloud('{"revision":10,"tutorial_completed":false}') and veteran.tutorial_completed, "a cloud copy never brings it back")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path + ".veteran"))


func _test_tutorial_layout() -> void:
	var run: Control = game.hud.get_node("Run") as Control
	run.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for area: Vector2 in [Vector2(1280, 720), Vector2(1560, 720), Vector2(720, 1280), Vector2(720, 1560)]:
		run.size = area
		for step: Tutorial.Step in Tutorial.PROMPTS:
			game.hud.show_prompt(Tutorial.PROMPTS[step])
			await get_tree().process_frame
			await get_tree().process_frame
			var box: Rect2 = Rect2(game.hud._prompt.position, game.hud._prompt.size)
			_check(box.position.x >= 20.0 and box.end.x <= area.x - 20.0, "fits %s: %s" % [area, box])
			_check(absf(box.get_center().x - area.x * 0.5) < 1.0, "centred in %s: %s" % [area, box])
			_check(box.position.y >= 138.0 and box.end.y < area.y * 0.4, "below the score, above the action in %s: %s" % [area, box])


func _test_shop_focus_labels() -> void:
	game.open_shop()
	game.save.add_coins(5000)
	for text: String in ["2.6 s slow-mo  >  3.1 s slow-mo", "3.1 s slow-mo  >  3.6 s slow-mo",
			"3.6 s slow-mo  >  4.1 s slow-mo", "4.1 s slow-mo  >  4.6 s slow-mo", "4.6 s slow-mo"]:
		game.shop.refresh()
		var shown: Array[String] = []
		for label: Node in game.shop._list.find_children("*", "Label", true, false):
			shown.append((label as Label).text)
		_check(text in shown, "shop shows '%s'" % text)
		game.shop.buy_upgrade(Catalog.FOCUS)
	_check(is_equal_approx(game.time_fx.max_budget, 4.6), "the last level applies")


## Registers a hand-placed obstacle with the spawner, in a chunk that never scrolls away.
func _adopt(node: Obstacle, kind: int) -> void:
	var chunk: ChunkSpawner.Chunk = game.spawner.chunks[0]
	chunk.top = 1.0e6
	chunk.nodes.append(node)
	chunk.kinds.append(kind)


## Breaks a powered crate that is certain to hold `kind`.
func _take_powerup(kind: Powerups.Kind, at: Vector3) -> void:
	var crate: Crate = _isolate(ChunkLibrary.Kind.CRATE, at) as Crate
	crate.set_powered(true)
	_drop_player(at + Vector3.DOWN * 3.0, Vector3(0.0, 14.0, 0.0))
	game.state = Game.State.PLAYING
	game.lava.surface_y = at.y - 30.0
	game._safe = 0.0
	game.powerups.reset()
	game.powerups._bag.assign([kind])
	for i: int in 40:
		await _ticks(1)
		if not crate.active:
			break
	await _ticks(2)


func _test_powerups() -> void:
	var rows: Dictionary[Powerups.Kind, PanelContainer] = game.hud.power._rows
	await _take_powerup(Powerups.Kind.ROCKET, Vector3(0.0, 200.0, 0.0))
	_check(game.state == Game.State.THRUST and game.hud.power._banner.text == "ROCKET BOOST!", "rocket takes off and is announced")
	var from: float = game.player.position.y
	var extras: Array[Obstacle] = []
	for kind: int in [ChunkLibrary.Kind.CRATE, ChunkLibrary.Kind.FAN]:
		var node: Obstacle = ChunkSpawner.SCENES[kind].instantiate() as Obstacle
		game.spawner.add_child(node)
		node.activate(Vector3(0.0, from + 9.0 + extras.size() * 5.0, 0.0))
		_adopt(node, kind)
		extras.append(node)
	await _ticks(75)
	_check(game.state == Game.State.PLAYING, "control returns after the flight")
	_check(game.player.position.y > from + 23.0, "rocket climbs 25 m: %f" % (game.player.position.y - from))
	_check(not extras[0].active, "rocket smashes crates on the way")
	_check(game.player.shells == game.player.max_shells and absf(game.player.position.z) < 0.01, "lands loaded, back on the play plane")

	await _take_powerup(Powerups.Kind.SHIELD, Vector3(0.0, 300.0, 0.0))
	await get_tree().process_frame
	_check(game.powerups.shielded and game.power_fx._shield.visible and rows[Powerups.Kind.SHIELD].visible, "shield is up and shown")
	_isolate(ChunkLibrary.Kind.FAN, Vector3(0.0, 400.0, 0.0))
	_drop_player(Vector3(0.0, 402.0, 0.0), Vector3(0.0, -5.0, 0.0))
	var fastest: float = 0.0
	for i: int in 20:
		await _ticks(1)
		fastest = maxf(fastest, game.player.linear_velocity.y)
	_check(not game.powerups.shielded and fastest < 1.0, "shield absorbs a fan: %f" % fastest)
	await _take_powerup(Powerups.Kind.SHIELD, Vector3(0.0, 300.0, 0.0))
	_drop_player(Vector3(0.0, 250.0, 0.0), Vector3(0.0, -5.0, 0.0))
	game.lava.surface_y = 249.8
	await _ticks(2)
	_check(game.state == Game.State.THRUST and not game.powerups.shielded, "shield saves the box from the slag")
	await _ticks(45)
	_check(game.state == Game.State.PLAYING and game.player.position.y > 249.8 + 11.0, "bounced 12 m clear: %f" % (game.player.position.y - 249.8))
	game.lava.surface_y = game.player.position.y + 1.0
	await _ticks(2)
	_check(game.state == Game.State.OFFER, "one hit only")
	game.start_run()

	await _take_powerup(Powerups.Kind.FRENZY, Vector3(0.0, 300.0, 0.0))
	_isolate(ChunkLibrary.Kind.CRATE, Vector3(0.0, 9000.0, 0.0))
	for i: int in 10:
		_check(game.player.shells == game.player.max_shells, "frenzy shot %d is free" % i)
		game.fire(Vector3.DOWN)
		await _ticks(3)
	await get_tree().process_frame
	_check(rows[Powerups.Kind.FRENZY].visible and game.hud.power._bars[Powerups.Kind.FRENZY].size.x < PowerHud.BAR_WIDTH, "timer bar runs down")
	for i: int in 36:
		_drop_player(Vector3(0.0, 300.0, 0.0))
		await _ticks(10)
	_check(not game.powerups.is_on(Powerups.Kind.FRENZY), "frenzy ends after 6 s")
	game.fire(Vector3.DOWN)
	_check(game.player.shells == game.player.max_shells - 1, "shells cost again")

	var magnet: float = game.coins.magnet_radius
	await _take_powerup(Powerups.Kind.SURGE, Vector3(0.0, 300.0, 0.0))
	_isolate(ChunkLibrary.Kind.CRATE, Vector3(0.0, 9000.0, 0.0))
	_drop_player(Vector3(0.0, 300.0, 0.0))
	game.run_coins = 0
	game.coins.spawn(Vector3(magnet * 1.5, 299.0, 0.0))
	await _ticks(25)
	_check(game.run_coins == 2, "surge doubles coins and reaches further: %d" % game.run_coins)
	for i: int in 48:
		_drop_player(Vector3(0.0, 300.0, 0.0))
		await _ticks(10)
	_check(not game.powerups.is_on(Powerups.Kind.SURGE) and is_equal_approx(game.coins.magnet_radius, magnet), "surge ends after 8 s")
	game.powerups.reset()
	var seen: Dictionary[Powerups.Kind, bool] = {}
	for i: int in 4:
		seen[game.powerups.draw(false)] = true
	_check(seen.size() == 4, "four crates in a row give all four powerups")
	game.powerups.grant(Powerups.Kind.FRENZY)
	game.start_run()
	_check(not game.powerups.is_on(Powerups.Kind.FRENZY) and not game.player.free_shells, "a new run starts without powerups")


## Streams `metres` of shaft without playing it and returns every chunk as [id, bottom, setpiece].
func _stream(metres: float, inspect: Callable = Callable()) -> Array[Array]:
	var log: Array[Array] = []
	var last: float = -1.0
	var y: float = 0.0
	while y < metres:
		game.spawner.update(y, y - 25.0)
		game.coins.clear()
		for chunk: ChunkSpawner.Chunk in game.spawner.chunks:
			if chunk.bottom > last:
				last = chunk.bottom
				log.append([chunk.id, chunk.bottom, chunk.setpiece])
				if inspect.is_valid():
					inspect.call(chunk)
		y += 4.0
	return log


func _test_powered_share() -> void:
	var counts: Array[int] = [0, 0]
	game.spawner.rng.seed = 5
	_stream(4000.0, func(chunk: ChunkSpawner.Chunk) -> void:
		for node: Obstacle in chunk.nodes:
			if node is Crate:
				counts[0] += 1
				counts[1] += int((node as Crate).powered)
		if chunk.id == &"crate_vault":
			_check(chunk.nodes.any(func(n: Obstacle) -> bool: return n is Crate and (n as Crate).powered), "every vault holds a powerup crate"))
	var share: float = float(counts[1]) / counts[0]
	_check(share > 0.2 and share < 0.34, "about one crate in four is powered: %.2f of %d" % [share, counts[0]])


func _test_chunk_pacing() -> void:
	for map: MapDef in Catalog.MAPS:
		_select_map(map.id)
		var pooled: int = game.spawner.nodes_created()
		var used: Dictionary[StringName, bool] = {}
		for run: int in 3:
			game.start_run()
			game.spawner.clear()
			game.spawner.rng.seed = 40 + run
			var log: Array[Array] = _stream(1600.0)
			var last_setpiece: float = 0.0
			var widest: float = 0.0
			var repeats: int = 0
			for i: int in log.size():
				used[log[i][0]] = true
				for back: int in range(1, ChunkSpawner.MEMORY + 1):
					if i >= back and log[i][0] == log[i - back][0]:
						repeats += 1
				if log[i][2]:
					widest = maxf(widest, log[i][1] - last_setpiece)
					last_setpiece = log[i][1]
			_check(repeats == 0, "%s: no layout returns within %d chunks" % [map.id, ChunkSpawner.MEMORY])
			_check(widest <= 100.0 and widest > 0.0, "%s: a setpiece at least every 100 m: %.0f" % [map.id, widest])
		var missing: Array[StringName] = []
		for layout: Dictionary in ChunkLibrary.CHUNKS:
			if ChunkLibrary.can_use(layout, map) and not used.has(layout["id"]):
				missing.append(layout["id"])
		_check(missing.is_empty(), "%s uses all its layouts, missing %s" % [map.id, missing])
		_check(game.spawner.nodes_created() == pooled, "%s: pools never grow" % map.id)


## Walls must be continuous and never flatter than 45 degrees, on every map.
func _test_shaft_shapes() -> void:
	var path: ShaftPath = game.spawner.path
	for map: MapDef in Catalog.MAPS:
		_select_map(map.id)
		for layout: Dictionary in ChunkLibrary.CHUNKS:
			if not ChunkLibrary.can_use(layout, map):
				continue
			for mirrored: bool in [false, true]:
				game.spawner.clear()
				game.spawner._next_y = 12.0
				game.spawner._spawn(layout, mirrored)
				var steepest: float = 0.0
				var narrow: float = 99.0
				for i: int in range(1, path.ys.size()):
					var rise: float = path.ys[i] - path.ys[i - 1]
					steepest = maxf(steepest, maxf(absf(path.lefts[i] - path.lefts[i - 1]), absf(path.rights[i] - path.rights[i - 1])) / rise)
					narrow = minf(narrow, path.rights[i] - path.lefts[i])
				_check(steepest <= 1.001, "%s %s has no flat ceilings: %f" % [map.id, layout["id"], steepest])
				_check(narrow >= 7.5, "%s %s stays wide enough: %f" % [map.id, layout["id"], narrow])
				var chunk: ChunkSpawner.Chunk = game.spawner.chunks[-1]
				_check(path.span(chunk.bottom).is_equal_approx(Vector2(-6.0, 6.0)) and path.span(chunk.top).is_equal_approx(Vector2(-6.0, 6.0)), "%s joins any neighbour" % layout["id"])
				for node: Obstacle in chunk.nodes:
					var span: Vector2 = path.span(node.position.y)
					var reach: float = 0.5 if node is Crate or node is IcePane else 1.0
					_check(node.position.x > span.x + reach and node.position.x < span.y - reach, "%s %s keeps its obstacles inside" % [map.id, layout["id"]])
	var narrow_share: float = float(ChunkLibrary.NARROW[0][2]) / ShaftPath.HALF
	var wide_share: float = float(ChunkLibrary.WIDE[0][2]) / ShaftPath.HALF
	_check(narrow_share > 0.64 and narrow_share < 0.71 and is_equal_approx(wide_share, 1.4), "chokepoint and chamber widths: %.2f, %.2f" % [narrow_share, wide_share])


## Rubs the box along every shaped wall, upwards and downwards: it may slow down but never stick.
func _test_wall_slides() -> void:
	for layout: Dictionary in ChunkLibrary.CHUNKS:
		if not layout.has("shape"):
			continue
		game.start_run()
		game.spawner.clear()
		game.spawner._next_y = 12.0
		game.spawner._spawn(layout, false)
		var chunk: ChunkSpawner.Chunk = game.spawner.chunks[-1]
		for node: Obstacle in chunk.nodes:
			node.deactivate()
		game.spawner._next_y = 1.0e6
		game.walls.sync_colliders()
		game.state = Game.State.PLAYING
		for side: float in [-1.0, 1.0]:
			_drop_player(Vector3(side * 5.0, 9.0, 0.0), Vector3(side * 3.0, 20.0, 0.0))
			var best: float = 9.0
			var stuck: int = 0
			var outside: float = -INF
			for i: int in 160:
				# A steady upward drive, like a rider who keeps blasting.
				if i < 90:
					game.player.linear_velocity.y = maxf(game.player.linear_velocity.y, 10.0)
					game.player.linear_velocity.x += side * 0.3
				var before: Vector3 = game.player.position
				await _ticks(1)
				var at: Vector3 = game.player.position
				best = maxf(best, at.y)
				stuck = stuck + 1 if at.distance_to(before) < 0.01 and at.y > 10.0 else 0
				var span: Vector2 = game.spawner.path.span(at.y)
				outside = maxf(outside, maxf(span.x - at.x, at.x - span.y))
			_check(best > 9.0 + 11.0, "%s side %d lets the box slide up: %f" % [layout["id"], side, best])
			_check(stuck < 12, "%s side %d never holds the box" % [layout["id"], side])
			_check(outside < -0.3, "%s side %d keeps the box inside: %f" % [layout["id"], side, outside])


func _test_cryo_mechanics() -> void:
	_select_map(&"cryo")
	_check(game.map.theme == MapDef.Setting.CRYO and game.backdrop._motes.visible, "cryo has its own look")
	var ramp: Obstacle = _isolate(ChunkLibrary.Kind.RAMP, Vector3(0.0, 300.0, 0.0), deg_to_rad(40.0))
	_drop_player(Vector3(0.0, 303.0, 0.0))
	game.player.shells = 0
	await _ticks(70)
	_check(game.player.position.x < -1.2 and game.player.position.y < 299.0, "ramp slides the box off its low side: %s" % game.player.position)
	_check(game.player.shells == 0, "ice gives no shells")
	ramp.deactivate()

	var pane: IcePane = _isolate(ChunkLibrary.Kind.PANE, Vector3(0.0, 300.0, 0.0)) as IcePane
	pane.set_length(4.0)
	_adopt(pane, ChunkLibrary.Kind.PANE)
	_drop_player(Vector3(0.0, 301.0, 0.0))
	await _ticks(60)
	_check(pane.active and game.player.position.y > 300.0, "a pane carries a slow box")
	_drop_player(Vector3(0.0, 304.0, 0.0), Vector3(0.0, -12.0, 0.0))
	await _ticks(25)
	_check(not pane.active and game.player.position.y < 299.0, "a fast hit shatters it")
	pane.activate(Vector3(0.0, 300.0, 0.0))
	_drop_player(Vector3(1.2, 301.6, 0.0))
	game.state = Game.State.PLAYING
	game.fire(Vector3.DOWN)
	_check(not pane.active, "a blast shatters it")

	var vent: Vent = _isolate(ChunkLibrary.Kind.VENT, Vector3(0.0, 300.0, 0.0)) as Vent
	_adopt(vent, ChunkLibrary.Kind.VENT)
	vent.set_column(9.0, 0.0)
	game.state = Game.State.PLAYING
	_drop_player(Vector3(0.4, 305.0, 0.0))
	game.lava.surface_y = 200.0
	await _ticks(20)
	_check(game.player.linear_velocity.y < -5.0, "a calm vent does nothing")
	vent.set_column(9.0, Vent.CALM_TIME + 0.4)
	for i: int in 12:
		await get_tree().process_frame
	_check(vent._shown > 0.2 and not vent.is_blowing(), "streaks warn first")
	vent.set_column(9.0, Vent.PERIOD - Vent.BLOW_TIME)
	_drop_player(Vector3(0.4, 303.0, 0.0), Vector3(0.0, -4.0, 0.0))
	var jolt: float = 0.0
	var speed: float = -4.0
	for i: int in 50:
		await _ticks(1)
		jolt = maxf(jolt, absf(game.player.linear_velocity.y - speed))
		speed = game.player.linear_velocity.y
	_check(game.player.position.y > 306.0 and jolt < 1.5, "the updraft lifts smoothly: %f m, %f" % [game.player.position.y - 303.0, jolt])


func _test_shifting_bumper() -> void:
	var bumper: Bumper = _isolate(ChunkLibrary.Kind.BUMPER, Vector3(0.0, 300.0, 0.0)) as Bumper
	bumper.set_travel(2.6)
	var predicted: float = bumper.x_at(0.5)
	await _ticks(30)
	_check(absf(bumper.position.x - predicted) < 0.15 and absf(predicted) > 1.0, "shifts where it is predicted to: %f vs %f" % [bumper.position.x, predicted])
	_drop_player(Vector3(bumper.x_at(0.4), 302.2, 0.0))
	game.player.shells = 0
	var fastest: float = 0.0
	for i: int in 40:
		await _ticks(1)
		fastest = maxf(fastest, game.player.linear_velocity.y)
	_check(fastest > 14.0 and game.player.shells > 0, "still launches and refills: %f" % fastest)
	bumper.activate(Vector3(1.0, 300.0, 0.0))
	bumper.set_travel(0.0)
	await _ticks(10)
	_check(is_equal_approx(bumper.position.x, 1.0) and not bumper._rail.visible, "back to a fixed bumper after reuse")


## Stacks each layout (both mirrors) on itself. One success in five seeded tries proves the
## geometry is beatable; the autopilot is not a perfect player.
func _test_all_layouts_climbable() -> void:
	var usable: Array[Dictionary] = []
	for layout: Dictionary in ChunkLibrary.CHUNKS:
		if ChunkLibrary.can_use(layout, Catalog.find(Catalog.KIND_MAP, map_id) as MapDef):
			usable.append(layout)
	for index: int in range(part, usable.size(), parts):
		var layout: Dictionary = usable[index]
		for mirrored: bool in [false, true]:
			var results: Array[int] = []
			for attempt: int in 5:
				results.append(await _climb_layout(layout, mirrored, attempt))
				if results[-1] > 42:
					break
			_check(results[-1] > 42, "%s %s mirrored=%s climbable, got %s m" % [map_id, layout["id"], mirrored, results])
			print("  %s %s mirrored=%s: %s" % [map_id, layout["id"], mirrored, results])


func _climb_layout(layout: Dictionary, mirrored: bool, attempt: int) -> int:
	if game.map.id != map_id:
		_select_map(map_id)
	game.wind.rng.seed = 500 + attempt
	game.start_run()
	while game.spawner.chunks.size() > 1:
		game.spawner.drop_newest()
	game.spawner.rng.seed = 500 + attempt
	for i: int in 4:
		game.spawner._spawn(layout, mirrored)
	# Powerups would prove nothing about the layout itself.
	for chunk: ChunkSpawner.Chunk in game.spawner.chunks:
		for node: Obstacle in chunk.nodes:
			if node is Crate:
				(node as Crate).set_powered(false)
	var pilot: Autopilot = Autopilot.new()
	pilot.bias = attempt * 1.3
	for i: int in 60 * 40:
		await _ticks(1)
		pilot.tick(game, 1.0 / 60.0)
		if not game.is_running() or game.height > 42:
			break
	return game.height


func _test_climb() -> void:
	game.save.owned[Catalog.KIND_MAP].append(map_id)
	game.save.equip(Catalog.KIND_MAP, map_id)
	if maxed:
		for entry: Dictionary in Catalog.UPGRADES:
			game.save.levels[entry["id"]] = (entry["costs"] as Array).size()
	game.apply_loadout()
	var pooled: int = game.spawner.nodes_created()
	var heights: Array[int] = []
	var most_coins: int = 0
	for run: int in seeds:
		game.spawner.rng.seed = run
		game.wind.rng.seed = run
		game.powerups.rng.seed = run
		game.start_run()
		var pilot: Autopilot = Autopilot.new()
		for i: int in 60 * 90:
			await _ticks(1)
			pilot.tick(game, 1.0 / 60.0)
			most_coins = maxi(most_coins, game.coins.count)
			if not game.is_running():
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
