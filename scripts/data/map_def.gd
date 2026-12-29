class_name MapDef
extends Resource
## One selectable shaft: palette, hazard look, tuning and unlock rules.

enum Setting { SHAFT, SKY, TRENCH, CRYO }

@export var id: StringName = &"foundry"
@export var display_name: String = ""
@export var tagline: String = ""
@export var hazard_name: String = "SLAG"
@export_range(1, 5) var difficulty: int = 1
@export var defeat_text: String = "MELTED!"

@export_group("Unlock and payout")
## Either pay the coins or reach the height on any map. Zero means free.
@export var unlock_coins: int = 0
@export var unlock_height: int = 0
@export var coin_multiplier: float = 1.0

@export_group("Hazard tuning")
@export var hazard_speed: float = 1.3
@export var hazard_per_metre: float = 0.011
@export var hazard_max_speed: float = 4.6
@export var hazard_max_lag: float = 20.0
## Speed multiplier at the bottom, easing to full speed at `hazard_ease_height` metres.
@export_range(0.1, 1.0) var hazard_ease_scale: float = 1.0
@export var hazard_ease_height: float = 0.0

@export_group("Shaft tuning")
@export var gap_scale: float = 1.0
@export var ledge_width_scale: float = 1.0
@export var ledge_friction: float = 1.0
@export var bumper_launch: float = 17.5
@export var fan_speed_scale: float = 1.0
@export var fan_size: float = 1.0
@export var coins_per_crate: int = 3
## Above 1, harder layouts appear at proportionally lower heights.
@export var intensity: float = 1.0
## Off for maps whose own architecture replaces the plain straight layouts.
@export var plain_layouts: bool = true

@export_group("Physics twist")
@export var gravity: float = 22.0
## Water drag, used as the player's linear damping.
@export var drag: float = 0.0
## Sideways acceleration of the periodic gusts; zero means no wind.
@export var wind: float = 0.0

@export_group("Sound")
@export var pitch: float = 1.0
## Looping background clip; empty means silence.
@export var ambience: StringName = &""
## Extra clip layered under blasts, bounces and landings.
@export var layer: StringName = &""
@export var defeat_sound: StringName = &"sizzle"

@export_group("Look")
@export var theme: Setting = Setting.SHAFT
## Multiplies the slate wall palette; channels above 1 are fine.
@export var wall_tint: Color = Color.WHITE
@export var accent: Color = Color("ff8a2a")
@export var sun_color: Color = Color(1.0, 0.95, 0.86)
@export var ambient_color: Color = Color(0.62, 0.72, 0.95)
@export var background: Color = Color(0.035, 0.05, 0.09)
@export var marker_color: Color = Color(0.55, 0.68, 0.92, 0.42)
@export var hazard_deep: Color = Color(0.72, 0.13, 0.02)
@export var hazard_mid: Color = Color(1.0, 0.36, 0.03)
@export var hazard_hot: Color = Color(1.0, 0.76, 0.18)
@export var hazard_glow: Color = Color(1.0, 0.42, 0.08)
@export var hazard_flow: float = 1.0
@export_range(0.0, 1.0) var hazard_veins: float = 0.0


## "1x", "1.5x"
func multiplier_text() -> String:
	return "%sx" % String.num(coin_multiplier).trim_suffix(".0")


func speed_at(height: float) -> float:
	var speed: float = minf(hazard_speed + maxf(height, 0.0) * hazard_per_metre, hazard_max_speed)
	if height < hazard_ease_height:
		speed *= lerpf(hazard_ease_scale, 1.0, maxf(height, 0.0) / hazard_ease_height)
	return speed
