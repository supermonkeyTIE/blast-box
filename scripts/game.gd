class_name Game
extends Node3D
## Top-level state machine. Wires the modules together; each module knows nothing of the others.

## MENU: live showcase. READY: on the start ledge. OFFER: revive prompt.
## THRUST: scripted flight of a revive, rocket boost or shield bounce.
enum State { MENU, READY, PLAYING, OFFER, THRUST, DEAD }

const START: Vector3 = Vector3(0.0, 0.72, 0.0)
const BLAST_REACH: float = 2.4
const SHOWCASE_AT: Vector3 = Vector3(0.0, 6.0, 0.0)
const REVIVE_HEIGHT: float = 15.0
const THRUST_TIME: float = 0.75
const REVIVE_GRACE: float = 1.5
const ROCKET_HEIGHT: float = 25.0
const ROCKET_TIME: float = 1.1
const SHIELD_HEIGHT: float = 12.0
const SHIELD_TIME: float = 0.6
## Seconds without fan hits after a flight or a spent shield.
const SAFE_TIME: float = 0.8
const FLIGHT_REACH: float = 1.7
## How far flights swing towards the camera, so they pass in front of ledges.
const FLIGHT_SWING: float = 2.0
const SURGE_VALUE: int = 2
const SURGE_MAGNET: float = 1.9
## The hazard sleeps until the first shot, then waits this long before it starts to rise.
const START_GRACE: float = 3.0

var state: State = State.MENU
var height: int = 0
var run_coins: int = 0
var save: SaveData
var map: MapDef

var _transitioning: bool = false
var _revived: bool = false
var _thrust: float = 0.0
var _thrust_time: float = THRUST_TIME
var _thrust_exit: float = 6.0
var _safe: float = 0.0
var _thrust_from: Vector3 = Vector3.ZERO
var _thrust_to: Vector3 = Vector3.ZERO
var _puff: float = 0.0

@onready var player: Player = $Player
@onready var visual: PlayerVisual = $PlayerVisual
@onready var aim: AimInput = $AimInput
@onready var indicator: AimIndicator = $AimIndicator
@onready var time_fx: TimeFx = $TimeFx
@onready var tutorial: Tutorial = $Tutorial
@onready var camera: CameraRig = $CameraRig
@onready var spawner: ChunkSpawner = $ChunkSpawner
@onready var coins: CoinField = $CoinField
@onready var lava: Lava = $Lava
@onready var walls: ShaftWalls = $ShaftWalls
@onready var markers: HeightMarkers = $HeightMarkers
@onready var backdrop: Backdrop = $Backdrop
@onready var wind: Wind = $Wind
@onready var trail: FlightTrail = $FlightTrail
@onready var blasts: BlastPool = $BlastPool
@onready var debris: DebrisField = $DebrisField
@onready var ice_shards: DebrisField = $IceShards
@onready var powerups: Powerups = $Powerups
@onready var power_fx: PowerFx = $PowerFx
@onready var warmup: ShaderWarmup = $CameraRig/ShaderWarmup
@onready var hud: Hud = $Hud
@onready var sdk: SdkGuard = $SdkGuard
@onready var sfx: Sfx = $Sfx
@onready var menu: MainMenu = $Screens/MainMenu
@onready var shop: ShopScreen = $Screens/Shop
@onready var map_select: MapScreen = $Screens/MapSelect
@onready var revive: ReviveScreen = $Screens/Revive
@onready var game_over: GameOverScreen = $Screens/GameOver
@onready var _sun: DirectionalLight3D = $Sun
@onready var _environment: Environment = ($Environment as WorldEnvironment).environment


func _ready() -> void:
	if save == null:
		save = SaveData.new()
	walls.path = spawner.path
	indicator.path = spawner.path
	markers.path = spawner.path
	_connect_run()
	_connect_screens()
	sdk.ready_for_data.connect(_on_sdk_ready)
	sdk.ad_playing.connect(func(active: bool) -> void: sfx.set_mute(&"ad", active))
	save.saved.connect(sdk.cloud_save)
	sfx.set_mute(&"player", save.muted)
	apply_loadout()
	open_menu()
	markers.warm_up(warmup)
	power_fx.warm_up(warmup)
	var behind_wall: Vector3 = Vector3(0.0, SHOWCASE_AT.y, ShaftWalls.BACK_Z - 3.0)
	debris.burst(behind_wall, Vector3.ZERO, 1)
	ice_shards.burst(behind_wall, Vector3.ZERO, 1)


func is_running() -> bool:
	return state == State.READY or state == State.PLAYING or state == State.THRUST


## Pushes the save's upgrades, cosmetics and map into the world.
func apply_loadout() -> void:
	player.max_shells = roundi(save.upgrade_value(Catalog.AMMO))
	player.recoil_speed = save.upgrade_value(Catalog.POWER)
	time_fx.max_budget = save.upgrade_value(Catalog.FOCUS)
	_set_magnet(1.0)
	indicator.layout_pips()
	_show_cosmetics(save.equipped[Catalog.KIND_SKIN], save.equipped[Catalog.KIND_BLAST], save.equipped[Catalog.KIND_TRAIL])
	_set_map(Catalog.find(Catalog.KIND_MAP, save.equipped[Catalog.KIND_MAP]) as MapDef)
	# Also after a cloud save swaps the loadout, not only at boot.
	blasts.warm_up(warmup)
	trail.warm_up(warmup)


func open_menu() -> void:
	_enter_showcase()
	menu.open()


func open_shop() -> void:
	_enter_showcase()
	shop.open()


func open_maps() -> void:
	_enter_showcase()
	map_select.open()


## Starts a run in place: no scene reload, so a retry is a single frame.
func start_run() -> void:
	tutorial.stop()
	_close_screens()
	height = 0
	run_coins = 0
	_revived = false
	time_fx.reset()
	_safe = 0.0
	powerups.reset()
	power_fx.clear()
	coins.clear()
	debris.clear()
	ice_shards.clear()
	lava.reset()
	wind.reset()
	trail.clear()
	visual.showcase = false
	player.respawn(START)
	visual.reset()
	aim.cancel()
	aim.enabled = true
	camera.snap_to(START.y)
	spawner.reset()
	spawner.update(camera.view_y, lava.surface_y)
	walls.sync_colliders()
	hud.show_run(save.best_for(map.id))
	state = State.READY
	if not save.tutorial_completed:
		tutorial.begin()


func retry() -> void:
	if state != State.DEAD or _transitioning:
		return
	_transitioning = true
	await sdk.maybe_midgame_ad()
	_transitioning = false
	start_run()


func fire(direction: Vector3) -> void:
	if state != State.READY and state != State.PLAYING:
		return
	if player.fire(direction) and state == State.READY:
		state = State.PLAYING
		lava.rising = true
		lava.hold = START_GRACE
		time_fx.refill()
		tutorial.on_fired()
		hud.hide_hint()
		sdk.gameplay_start()


## Rewarded revive: thruster flight to a clear spot above the hazard.
func accept_revive() -> void:
	if state != State.OFFER:
		return
	if not await sdk.rewarded_ad():
		_finish_run()
		return
	revive.close()
	_revived = true
	player.visible = true
	visual.reset()
	hud.show_run(save.best_for(map.id))
	hud.hide_hint()
	hud.set_coins(run_coins)
	sfx.play(&"thruster")
	sdk.gameplay_start()
	_fly(Vector3(player.global_position.x, lava.surface_y, 0.0), lava.surface_y + REVIVE_HEIGHT, THRUST_TIME, 6.0)
	lava.hold = REVIVE_GRACE


## Starts a scripted flight that ignores hazards and breaks whatever is in the way.
func _fly(from: Vector3, to_y: float, seconds: float, exit_speed: float) -> void:
	spawner.update(to_y, lava.surface_y)
	_thrust_from = from
	_thrust_to = Vector3(spawner.clear_x(from.x, to_y), to_y, 0.0)
	_thrust = 0.0
	_thrust_time = seconds
	_thrust_exit = exit_speed
	_puff = 0.0
	aim.cancel()
	aim.enabled = false
	player.hover()
	state = State.THRUST


func double_coins() -> void:
	if state != State.DEAD or game_over.busy:
		return
	game_over.set_busy(true)
	var rewarded: bool = await sdk.rewarded_ad()
	if rewarded:
		save.add_coins(_earned())
		sfx.play(&"purchase")
	game_over.mark_doubled(rewarded)


func _connect_run() -> void:
	aim.fired.connect(fire)
	player.blasted.connect(_on_blasted)
	player.dry_fired.connect(func() -> void: sfx.play(&"dry"))
	player.landed.connect(_on_landed)
	player.bumped.connect(_on_bumped)
	player.refilled.connect(_on_refilled)
	spawner.crate_smashed.connect(_on_crate_smashed)
	spawner.fan_hit.connect(_on_fan_hit)
	spawner.pane_shattered.connect(_on_pane_shattered)
	spawner.vent_blew.connect(_on_vent_blew)
	powerups.granted.connect(_on_powerup_granted)
	powerups.expired.connect(_on_powerup_expired)
	coins.collected.connect(_on_coin_collected)
	wind.warned.connect(func() -> void: sfx.play(&"gust", 1.0, -5.0))
	lava.thunder.connect(func() -> void: sfx.play(&"thunder", 1.0, -10.0 if is_running() else -18.0))
	player.refilled.connect(tutorial.on_reloaded)
	tutorial.step_changed.connect(_on_tutorial_step)
	tutorial.completed.connect(save.complete_tutorial)
	time_fx.slow_changed.connect(func(active: bool) -> void: sfx.play(&"slow_in" if active else &"slow_out", 1.0, -4.0))


func _connect_screens() -> void:
	for screen: Screen in [menu, shop, map_select, revive, game_over]:
		screen.save = save
		screen.clicked.connect(func() -> void: sfx.play(&"click"))
	menu.play_pressed.connect(start_run)
	menu.shop_pressed.connect(open_shop)
	menu.maps_pressed.connect(open_maps)
	menu.mute_toggled.connect(_on_mute_toggled)
	shop.closed.connect(func() -> void:
		apply_loadout()  # drops any preview that was not bought
		open_menu())
	shop.previewed.connect(_on_previewed)
	shop.changed.connect(apply_loadout)
	map_select.closed.connect(open_menu)
	map_select.changed.connect(apply_loadout)
	for store: Screen in [shop, map_select]:
		store.connect(&"purchased", func() -> void: sfx.play(&"purchase", 1.0, 0.0, 0.0))
		store.connect(&"denied", func() -> void: sfx.play(&"denied"))
	revive.accepted.connect(accept_revive)
	revive.declined.connect(_finish_run)
	game_over.retry_pressed.connect(retry)
	game_over.double_pressed.connect(double_coins)
	game_over.shop_pressed.connect(open_shop)
	game_over.menu_pressed.connect(open_menu)
	get_viewport().size_changed.connect(_frame_showcase, CONNECT_DEFERRED)


func _close_screens() -> void:
	for screen: Screen in [menu, shop, map_select, revive, game_over]:
		screen.close()


func _enter_showcase() -> void:
	state = State.MENU
	tutorial.stop()
	_close_screens()
	hud.hide_run()
	aim.enabled = false
	aim.cancel()
	time_fx.reset()
	powerups.reset()
	power_fx.clear()
	spawner.clear()
	coins.clear()
	debris.clear()
	ice_shards.clear()
	player.die()
	lava.reset()
	lava.surface_y = SHOWCASE_AT.y - 3.2
	wind.reset()
	trail.clear()
	visual.showcase_at = SHOWCASE_AT
	visual.showcase = true
	visual.reset()
	_puff = 0.6
	_frame_showcase.call_deferred()


## Places the box where the open screen leaves room for it.
func _frame_showcase() -> void:
	if state != State.MENU:
		return
	var portrait: bool = menu.is_portrait()
	var focus: Vector2 = Vector2(0.0, 0.16)
	if shop.visible:
		focus = Vector2(0.0, 0.62) if portrait else Vector2(-0.57, 0.0)
	elif map_select.visible:
		focus = Vector2(0.0, 0.66) if portrait else Vector2(0.0, 0.4)
	camera.showcase(SHOWCASE_AT.y, focus)


func _set_map(value: MapDef) -> void:
	if value.theme == MapDef.Setting.CRYO and value != map:
		spawner.warm_up(warmup)
	if value.theme == MapDef.Setting.SKY and value != map:
		wind.warm_up(warmup)
		lava.warm_up(warmup)
	map = value
	spawner.map = map
	walls.set_map(map)
	markers.set_map(map)
	backdrop.set_map(map)
	sfx.set_map(map)
	wind.strength = map.wind
	player.gravity_scale = map.gravity / float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	player.linear_damp = map.drag
	debris.gravity = map.gravity
	ice_shards.gravity = map.gravity
	lava.set_map(map)
	revive.hazard_name = map.hazard_name
	Ledge.SURFACE.set_friction(map.ledge_friction)
	_sun.light_color = map.sun_color
	_environment.ambient_light_color = map.ambient_color
	_environment.background_color = map.background


func _show_cosmetics(skin: StringName, blast: StringName, flight: StringName) -> void:
	trail.equip(Catalog.find(Catalog.KIND_TRAIL, flight) as TrailDef)
	visual.set_skin(Catalog.find(Catalog.KIND_SKIN, skin) as SkinDef)
	blasts.equip(Catalog.find(Catalog.KIND_BLAST, blast) as BlastStyle)


func _physics_process(delta: float) -> void:
	match state:
		State.READY, State.PLAYING:
			_step_run(delta)
		State.THRUST:
			_step_thrust(delta)


func _step_run(delta: float) -> void:
	var at: Vector3 = player.global_position
	lava.advance(delta, at.y)
	powerups.step(delta)
	_safe = maxf(_safe - delta, 0.0)
	if state == State.PLAYING:
		wind.step(delta)
		if not player.grounded:
			var lift: float = spawner.lift(at, player.linear_velocity.y)
			player.apply_central_force(Vector3(wind.push(), lift, 0.0) * player.mass)
	_step_world(delta, at)
	if at.y - Player.HALF_SIZE < lava.surface_y:
		if powerups.use_shield():
			_pop_shield()
			_fly(Vector3(at.x, lava.surface_y, 0.0), lava.surface_y + SHIELD_HEIGHT, SHIELD_TIME, 5.0)
		else:
			_melt()


func _step_world(delta: float, at: Vector3) -> void:
	coins.step(delta, at, lava.surface_y)
	spawner.update(camera.view_y, lava.surface_y)
	walls.sync_colliders()
	height = maxi(height, floori(at.y - START.y))


func _step_thrust(delta: float) -> void:
	_thrust = minf(_thrust + delta / _thrust_time, 1.0)
	var at: Vector3 = _thrust_from.lerp(_thrust_to, ease(_thrust, 0.55))
	var span: Vector2 = spawner.path.span(at.y)
	at.x = clampf(at.x, span.x + 0.8, span.y - 0.8)  # round the bends, not through them
	player.global_position = at + Vector3.BACK * sin(_thrust * PI) * FLIGHT_SWING
	_step_world(delta, at)
	spawner.smash_near(at, FLIGHT_REACH)
	power_fx.exhaust(player.global_position)
	_puff -= delta
	if _puff <= 0.0:
		_puff = 0.09
		blasts.play(at + Vector3.DOWN * 0.85, Vector3.DOWN)
		visual.pulse(Vector3.UP, 0.4)
		visual.kick_nozzle()
		camera.shake(0.3)
	if _thrust >= 1.0:
		player.respawn(_thrust_to)
		player.grounded = false
		player.linear_velocity = Vector3(0.0, _thrust_exit, 0.0)
		_safe = SAFE_TIME
		aim.enabled = true
		state = State.PLAYING


func _process(delta: float) -> void:
	visual.aim = Vector3.DOWN if state == State.THRUST else aim.direction
	if state == State.READY:
		tutorial.set_holding(aim.holding)
	# The first-ever aim slows time on the ledge too, so the prompt shows what it promises.
	var practising: bool = state == State.READY and tutorial.is_aiming_lesson()
	if practising:
		time_fx.refill()  # practice is free and never runs out mid-lesson
	time_fx.slowmo_requested = aim.holding and player.shells > 0 \
			and (practising or (state == State.PLAYING and not player.grounded))
	hud.set_slow(1.0 - Engine.time_scale if time_fx.is_slow() else 0.0)
	if is_running():
		hud.set_height(maxi(floori(player.global_position.y - START.y), 0))
		camera.follow(visual.global_position.y, player.linear_velocity.y, delta)
		camera.pan(visual.global_position.x, spawner.path.span(visual.global_position.y + 1.5), delta)
		hud.power.refresh(powerups)
	elif state == State.MENU:
		_demo_blast(delta)
	visual.showcase_loop = shop.visible and shop.tab == Catalog.KIND_TRAIL
	trail.follow(visual.global_position, _is_flying() or visual.showcase_loop, delta)
	power_fx.follow(visual.global_position, delta)
	wind.follow(camera.view_y, delta)
	backdrop.follow(camera.view_y, lava.flash, delta)
	walls.follow(camera.view_y)
	markers.follow(camera.view_y)


func _is_flying() -> bool:
	return state == State.THRUST or (state == State.PLAYING and not player.grounded)


## The Blast FX tab keeps firing the previewed style.
func _demo_blast(delta: float) -> void:
	if not shop.visible or shop.tab != Catalog.KIND_BLAST:
		return
	_puff -= delta
	if _puff <= 0.0:
		_puff = 1.25
		blasts.play(visual.global_position + Vector3.DOWN * 0.85, Vector3.DOWN)
		visual.pulse(Vector3.UP, 0.4)
		visual.kick_nozzle()
		sfx.play(blasts.style.sound, 1.0, -4.0)


func _earned() -> int:
	return roundi(run_coins * map.coin_multiplier)


## The box touched the hazard: offer the one revive, otherwise go to the results.
func _melt() -> void:
	tutorial.stop()
	powerups.stop_all()
	power_fx.clear()
	aim.enabled = false
	aim.cancel()
	player.die()
	time_fx.reset()
	camera.shake(0.9)
	blasts.play(player.global_position, Vector3.UP)
	sfx.play(map.defeat_sound)
	sdk.gameplay_stop()
	hud.hide_run()
	if not _revived and sdk.can_reward():
		state = State.OFFER
		revive.open()
	else:
		_finish_run()


func _finish_run() -> void:
	revive.close()
	state = State.DEAD
	var locked: Array[MapDef] = []
	for entry: MapDef in Catalog.MAPS:
		if not save.owns(Catalog.KIND_MAP, entry.id):
			locked.append(entry)
	var is_best: bool = save.commit_run(map.id, height, _earned())
	var news: String = ""
	for entry: MapDef in locked:
		if save.owns(Catalog.KIND_MAP, entry.id):
			news = "%s UNLOCKED!" % entry.display_name
	if is_best:
		sdk.happy_time()
		sfx.play(&"record", 1.0, 0.0, 0.0)
	game_over.show_results(height, save.best_for(map.id), is_best, run_coins, map, news, sdk.can_reward())


func _on_sdk_ready() -> void:
	sfx.set_mute(&"portal", sdk.platform_muted())
	# Only swap progress outside a run; a run in flight will be saved over the older copy.
	if state == State.MENU and save.merge_cloud(sdk.cloud_load()):
		sfx.set_mute(&"player", save.muted)
		apply_loadout()
		for screen: Screen in [menu, shop, map_select]:
			if screen.visible:
				screen.refresh()


func _on_mute_toggled(muted: bool) -> void:
	save.set_muted(muted)
	sfx.set_mute(&"player", muted)
	menu.refresh()


func _on_previewed(kind: StringName, id: StringName) -> void:
	_show_cosmetics(
			id if kind == Catalog.KIND_SKIN else save.equipped[Catalog.KIND_SKIN],
			id if kind == Catalog.KIND_BLAST else save.equipped[Catalog.KIND_BLAST],
			id if kind == Catalog.KIND_TRAIL else save.equipped[Catalog.KIND_TRAIL])
	visual.pulse(Vector3.UP, 0.25)
	visual.kick_nozzle()
	_puff = 0.1


func _on_blasted(origin: Vector3, direction: Vector3) -> void:
	blasts.play(origin, direction)
	sfx.play_impact(blasts.style.sound)
	visual.pulse(direction, 0.42)
	visual.kick_nozzle()
	camera.shake(blasts.style.shake)
	spawner.smash_in_cone(player.global_position, direction, BLAST_REACH, 0.75)


func _on_tutorial_step(step: Tutorial.Step) -> void:
	indicator.coaching = step == Tutorial.Step.AIM
	if step == Tutorial.Step.OFF:
		hud.fade_prompt()
	else:
		hud.show_prompt(Tutorial.PROMPTS[step])


func _on_refilled() -> void:
	if player.shells < player.max_shells:
		sfx.play(&"reload", 1.0, -6.0)
	time_fx.refill()


func _on_landed(speed: float) -> void:
	visual.pulse(Vector3.UP, -clampf(speed * 0.028, 0.15, 0.45))
	camera.shake(clampf(speed * 0.012, 0.0, 0.25))
	sfx.play_impact(&"land", -3.0)


func _on_bumped(bumper: Bumper) -> void:
	bumper.punch()
	visual.pulse(bumper.launch_direction(), 0.5)
	camera.shake(0.3)
	sfx.play_impact(&"bumper")


func _on_crate_smashed(crate: Crate) -> void:
	if state == State.THRUST:
		camera.shake(0.2)
	else:
		player.refill()
		player.crate_pop()
		time_fx.hitstop(0.07)
		camera.shake(0.45)
	debris.burst(crate.global_position, player.linear_velocity)
	coins.burst(crate.global_position, map.coins_per_crate)
	sfx.play(&"crate")
	if crate.powered:
		power_fx.burst(crate.global_position, Powerups.COLORS[Powerups.Kind.SURGE])
		# Crates break inside a physics callback, where the body must not be frozen or moved.
		_open_powerup.call_deferred()


func _open_powerup() -> void:
	if state == State.PLAYING or state == State.THRUST:
		powerups.grant(powerups.draw(state == State.THRUST))


func _on_powerup_granted(kind: Powerups.Kind) -> void:
	hud.power.announce(kind)
	sfx.play(Powerups.SOUNDS[kind], 1.0, 0.0, 0.0)
	power_fx.burst(visual.global_position, Powerups.COLORS[kind])
	match kind:
		Powerups.Kind.ROCKET:
			var from: Vector3 = Vector3(player.global_position.x, player.global_position.y, 0.0)
			_fly(from, from.y + ROCKET_HEIGHT, ROCKET_TIME, 9.0)
		Powerups.Kind.SHIELD:
			power_fx.show_shield()
		Powerups.Kind.FRENZY:
			player.refill()
			player.free_shells = true
		Powerups.Kind.SURGE:
			_set_magnet(SURGE_MAGNET)


func _on_powerup_expired(kind: Powerups.Kind) -> void:
	match kind:
		Powerups.Kind.FRENZY:
			player.free_shells = false
		Powerups.Kind.SURGE:
			_set_magnet(1.0)
	if is_running():
		sfx.play(&"pw_end", 1.0, -6.0, 0.0)


func _set_magnet(factor: float) -> void:
	coins.magnet_radius = save.upgrade_value(Catalog.MAGNET) * factor


func _pop_shield() -> void:
	power_fx.pop_shield()
	sfx.play(&"shield_pop")
	camera.shake(0.6)
	_safe = SAFE_TIME


func _on_pane_shattered(pane: IcePane) -> void:
	for i: int in 3:
		var along: Vector3 = Vector3(cos(pane.rotation.z), sin(pane.rotation.z), 0.0)
		ice_shards.burst(pane.global_position + along * pane.length * 0.3 * (i - 1), player.linear_velocity, 8)
	camera.shake(0.35)
	sfx.play(&"ice_smash")


func _on_vent_blew(vent: Vent) -> void:
	if is_running() and absf(vent.position.y - player.global_position.y) < 13.0:
		sfx.play(&"updraft", 1.0, -8.0)


func _on_fan_hit(fan: HazardFan) -> void:
	if state != State.READY and state != State.PLAYING:
		return
	if _safe > 0.0:
		return
	if powerups.use_shield():
		_pop_shield()
		return
	var push: Vector3 = fan.knockback_for(player.global_position)
	player.knock(push)
	visual.pulse(push.normalized(), -0.4)
	time_fx.hitstop(0.05)
	camera.shake(0.6)
	sfx.play(&"fan")


func _on_coin_collected(_at: Vector3) -> void:
	run_coins += SURGE_VALUE if powerups.is_on(Powerups.Kind.SURGE) else 1
	hud.set_coins(run_coins)
	sfx.play_coin()
