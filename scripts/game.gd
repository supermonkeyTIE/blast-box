class_name Game
extends Node3D
## Run state machine. Wires the modules together; each module knows nothing of the others.

enum State { READY, PLAYING, DEAD }

const GRAVITY: float = 22.0
const START: Vector3 = Vector3(0.0, 0.72, 0.0)
const COINS_PER_CRATE: int = 3
const BLAST_REACH: float = 2.4

var state: State = State.READY
var height: int = 0
var run_coins: int = 0
var save: SaveData
var retrying: bool = false

@onready var player: Player = $Player
@onready var visual: PlayerVisual = $PlayerVisual
@onready var aim: AimInput = $AimInput
@onready var time_fx: TimeFx = $TimeFx
@onready var camera: CameraRig = $CameraRig
@onready var spawner: ChunkSpawner = $ChunkSpawner
@onready var coins: CoinField = $CoinField
@onready var lava: Lava = $Lava
@onready var walls: ShaftWalls = $ShaftWalls
@onready var markers: HeightMarkers = $HeightMarkers
@onready var blasts: BlastPool = $BlastPool
@onready var debris: DebrisField = $DebrisField
@onready var hud: Hud = $Hud
@onready var sdk: SdkGuard = $SdkGuard


func _ready() -> void:
	if save == null:
		save = SaveData.new()
	player.gravity_scale = GRAVITY / float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	aim.fired.connect(fire)
	player.blasted.connect(_on_blasted)
	player.landed.connect(_on_landed)
	player.bumped.connect(_on_bumped)
	player.refilled.connect(time_fx.refill)
	spawner.crate_smashed.connect(_on_crate_smashed)
	spawner.fan_hit.connect(_on_fan_hit)
	coins.collected.connect(_on_coin_collected)
	hud.retry_requested.connect(retry)
	start_run()
	var behind_wall: Vector3 = Vector3(0.0, 2.0, ShaftWalls.BACK_Z - 3.0)
	blasts.prewarm(behind_wall)
	debris.burst(behind_wall, Vector3.ZERO, 1)


## Resets everything in place: no scene reload, so a retry is a single frame.
func start_run() -> void:
	height = 0
	run_coins = 0
	time_fx.reset()
	coins.clear()
	debris.clear()
	lava.reset()
	player.respawn(START)
	visual.reset()
	aim.cancel()
	aim.enabled = true
	camera.snap_to(START.y)
	spawner.reset()
	spawner.update(camera.view_y, lava.surface_y)
	hud.show_run(save.best_height)
	state = State.READY


func retry() -> void:
	if state != State.DEAD or retrying:
		return
	retrying = true
	await sdk.maybe_midgame_ad()
	retrying = false
	start_run()


func fire(direction: Vector3) -> void:
	if state == State.DEAD:
		return
	if player.fire(direction) and state == State.READY:
		state = State.PLAYING
		lava.rising = true
		hud.hide_hint()
		sdk.gameplay_start()


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	var at: Vector3 = player.global_position
	lava.advance(delta, at.y)
	coins.step(delta, at, lava.surface_y)
	walls.follow_colliders(at.y)
	spawner.update(camera.view_y, lava.surface_y)
	height = maxi(height, floori(at.y - START.y))
	if at.y - Player.HALF_SIZE < lava.surface_y:
		_game_over()


func _process(delta: float) -> void:
	visual.aim = aim.direction
	time_fx.slowmo_requested = state == State.PLAYING and aim.holding \
			and not player.grounded and player.shells > 0
	hud.set_slow(1.0 - Engine.time_scale if time_fx.is_slow() else 0.0)
	if state != State.DEAD:
		hud.set_height(maxi(floori(player.global_position.y - START.y), 0))
		camera.follow(visual.global_position.y, player.linear_velocity.y, delta)
	walls.follow(camera.view_y)
	markers.follow(camera.view_y)


func _game_over() -> void:
	state = State.DEAD
	aim.enabled = false
	aim.cancel()
	player.die()
	time_fx.reset()
	camera.shake(0.9)
	blasts.play(player.global_position, Vector3.UP)
	sdk.gameplay_stop()
	var is_best: bool = save.commit_run(height, run_coins)
	if is_best:
		sdk.happy_time()
	hud.show_game_over(height, save.best_height, run_coins, save.total_coins, is_best)


func _on_blasted(origin: Vector3, direction: Vector3) -> void:
	blasts.play(origin, direction)
	visual.pulse(direction, 0.42)
	visual.kick_nozzle()
	camera.shake(blasts.style.shake)
	spawner.smash_in_cone(player.global_position, direction, BLAST_REACH, 0.75)


func _on_landed(speed: float) -> void:
	visual.pulse(Vector3.UP, -clampf(speed * 0.028, 0.15, 0.45))
	camera.shake(clampf(speed * 0.012, 0.0, 0.25))


func _on_bumped(bumper: Bumper) -> void:
	bumper.punch()
	visual.pulse(bumper.launch_direction(), 0.5)
	camera.shake(0.3)


func _on_crate_smashed(crate: Crate) -> void:
	player.refill()
	player.crate_pop()
	time_fx.hitstop(0.07)
	camera.shake(0.45)
	debris.burst(crate.global_position, player.linear_velocity)
	coins.burst(crate.global_position, COINS_PER_CRATE)


func _on_fan_hit(fan: HazardFan) -> void:
	if state == State.DEAD:
		return
	var push: Vector3 = fan.knockback_for(player.global_position)
	player.knock(push)
	visual.pulse(push.normalized(), -0.4)
	time_fx.hitstop(0.05)
	camera.shake(0.6)


func _on_coin_collected(_at: Vector3) -> void:
	run_coins += 1
	hud.set_coins(run_coins)
