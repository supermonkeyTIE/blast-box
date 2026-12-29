class_name ChunkLibrary
extends RefCounted
## Authored layouts, 12 m tall unless they set "height". The spawner mirrors and jitters them.
## Item: [kind, x, y, value, length]. x counts from the middle of the shaft at that height.
##   value: ledge width, bumper or ramp tilt in degrees, fan spin, 1 for a certain powerup crate,
##   vent column height, pane angle in degrees, or how far a shifting bumper travels.
##   length: ice panes only.
## Coin path: [from_x, from_y, to_x, to_y, arc_height, amount].
## "shape": wall outline as [y, centre, half width]. Every layout starts and ends at the standard
##   width, so any two of them stack. Slopes stay at 45 degrees or steeper: nothing to snag on.
## "map" limits a layout to one map; "plain" ones are left out of maps with their own architecture.
## "setpiece" marks the milestones that the spawner guarantees at regular heights.

enum Kind { LEDGE, BUMPER, FAN, CRATE, RAMP, VENT, PANE, MOVER }

const HEIGHT: float = 12.0

const NARROW: Array = [[2.2, 0.0, 4.0], [9.8, 0.0, 4.0]]
const WIDE: Array = [[2.6, 0.0, 8.4], [9.4, 0.0, 8.4]]

const INTRO: Dictionary = {
	"id": &"intro",
	"min": 0,
	"items": [
		[Kind.LEDGE, 0.0, 0.0, 4.0],
		[Kind.LEDGE, -3.6, 4.4, 3.4],
		[Kind.CRATE, 2.6, 6.2, 0.0],
		[Kind.LEDGE, 3.4, 9.0, 3.4],
	],
	"coins": [[-0.7, 3.4, -3.0, 6.0, 0.6, 4]],
}

const CHUNKS: Array[Dictionary] = [
	{
		"id": &"zigzag",
		"plain": true,
		"min": 0,
		"items": [
			[Kind.LEDGE, -3.2, 1.2, 3.4], [Kind.LEDGE, 3.2, 5.2, 3.2], [Kind.LEDGE, -3.0, 9.4, 3.2],
			[Kind.CRATE, 0.2, 7.6, 0.0],
		],
		"coins": [[-2.0, 2.6, 2.4, 6.4, 1.6, 6]],
	},
	{
		"id": &"kicker",
		"plain": true,
		"min": 0,
		"items": [
			[Kind.BUMPER, -4.5, 1.6, -28.0], [Kind.LEDGE, 3.6, 6.0, 3.0], [Kind.CRATE, -1.2, 8.4, 0.0],
			[Kind.LEDGE, 0.0, 3.0, 2.6],
		],
		"coins": [],
	},
	{
		"id": &"double_kicker",
		"plain": true,
		"min": 12,
		"items": [
			[Kind.BUMPER, -4.5, 1.0, -26.0], [Kind.BUMPER, 4.5, 5.2, 26.0], [Kind.LEDGE, -3.4, 9.4, 3.2],
			[Kind.CRATE, 0.6, 2.6, 0.0],
		],
		"coins": [],
	},
	{
		"id": &"crate_ladder",
		"plain": true,
		"min": 12,
		"items": [
			[Kind.LEDGE, 3.8, 1.0, 3.0], [Kind.CRATE, 0.6, 3.6, 0.0], [Kind.CRATE, -0.8, 5.8, 0.0],
			[Kind.CRATE, 0.6, 8.0, 0.0], [Kind.LEDGE, -3.8, 9.6, 3.0],
		],
		"coins": [[2.8, 2.2, 3.4, 8.6, 0.0, 5]],
	},
	{
		"id": &"fan_gate",
		"plain": true,
		"min": 24,
		"items": [
			[Kind.LEDGE, 0.0, 1.0, 3.2], [Kind.FAN, 0.0, 5.6, 5.0], [Kind.CRATE, -4.0, 5.2, 0.0],
			[Kind.CRATE, 4.0, 5.2, 0.0], [Kind.LEDGE, -3.6, 9.4, 3.0],
		],
		"coins": [[2.6, 2.4, 1.6, 9.4, 0.0, 5]],
	},
	{
		"id": &"fan_weave",
		"plain": true,
		"min": 36,
		"items": [
			[Kind.LEDGE, -3.8, 1.0, 2.8], [Kind.FAN, 2.4, 3.8, -6.0], [Kind.BUMPER, -4.5, 5.8, -24.0],
			[Kind.FAN, -1.4, 10.0, 6.0], [Kind.LEDGE, 4.0, 9.0, 2.8],
		],
		"coins": [],
	},
	{
		"id": &"fan_corridor",
		"plain": true,
		"min": 60,
		"items": [
			[Kind.BUMPER, 0.0, 1.0, 0.0], [Kind.FAN, -3.6, 4.6, 7.0], [Kind.FAN, 3.6, 6.4, -7.0],
			[Kind.CRATE, 0.0, 7.4, 0.0], [Kind.LEDGE, -3.8, 9.8, 2.6],
		],
		"coins": [],
	},
	{
		"id": &"cryo_pinball",
		"min": 0,
		"map": &"cryo",
		"shape": [[2.4, 0.0, 4.6], [9.0, 0.0, 4.6]],
		"items": [
			[Kind.LEDGE, 2.8, 0.6, 3.0], [Kind.BUMPER, -3.3, 3.2, -28.0], [Kind.BUMPER, 3.3, 6.2, 28.0],
			[Kind.CRATE, -2.0, 8.4, 0.0], [Kind.LEDGE, 1.8, 10.6, 3.0],
		],
		"coins": [],
	},
	{
		"id": &"crate_steps",
		"min": 0,
		"map": &"scrapyard",
		"items": [
			[Kind.LEDGE, 3.6, 1.0, 3.2], [Kind.CRATE, -4.0, 2.2, 0.0], [Kind.CRATE, -1.6, 4.2, 0.0],
			[Kind.CRATE, 0.6, 6.2, 0.0], [Kind.CRATE, 2.8, 8.2, 0.0], [Kind.FAN, -3.4, 8.6, 5.0],
		],
		"coins": [],
	},
	{
		"id": &"crate_grid",
		"min": 24,
		"map": &"scrapyard",
		"items": [
			[Kind.LEDGE, 0.0, 1.0, 3.2], [Kind.CRATE, -4.0, 3.8, 0.0], [Kind.CRATE, 4.0, 3.8, 0.0],
			[Kind.FAN, 0.0, 5.6, 5.0], [Kind.CRATE, -4.0, 7.4, 0.0], [Kind.CRATE, 4.0, 7.4, 0.0],
			[Kind.CRATE, 0.0, 9.8, 0.0],
		],
		"coins": [],
	},
	{
		"id": &"sky_hop",
		"min": 0,
		"map": &"skyway",
		"items": [
			[Kind.LEDGE, -3.8, 1.2, 3.0], [Kind.BUMPER, 4.5, 4.0, 27.0], [Kind.CRATE, -2.0, 6.6, 0.0],
			[Kind.LEDGE, 1.6, 9.6, 3.0],
		],
		"coins": [[-3.0, 3.0, -4.6, 9.0, 0.0, 6]],
	},
	{
		"id": &"sky_spring",
		"min": 24,
		"map": &"skyway",
		"items": [
			[Kind.BUMPER, 0.0, 0.8, 0.0], [Kind.CRATE, -4.2, 4.8, 0.0], [Kind.CRATE, 4.2, 4.8, 0.0],
			[Kind.LEDGE, 0.0, 8.8, 3.4],
		],
		"coins": [[-3.4, 6.2, 3.4, 6.2, 0.9, 7]],
	},
	{
		"id": &"reef_bounce",
		"min": 0,
		"map": &"abyss",
		"items": [
			[Kind.BUMPER, -4.4, 1.2, -24.0], [Kind.CRATE, 2.2, 4.4, 0.0], [Kind.BUMPER, 4.4, 6.8, 24.0],
			[Kind.LEDGE, -2.4, 10.0, 3.2],
		],
		"coins": [[-1.4, 5.6, 1.6, 9.4, 1.0, 6]],
	},
	{
		"id": &"reef_fan",
		"min": 24,
		"map": &"abyss",
		"items": [
			[Kind.LEDGE, 3.6, 0.8, 3.0], [Kind.FAN, 0.2, 4.8, 4.0], [Kind.CRATE, -4.2, 4.6, 0.0],
			[Kind.BUMPER, -4.4, 8.4, -22.0], [Kind.CRATE, 3.6, 9.2, 0.0],
		],
		"coins": [[3.6, 3.2, 4.2, 7.6, 0.0, 5]],
	},
	{
		"id": &"squeeze",
		"min": 0,
		"shape": NARROW,
		"items": [
			[Kind.LEDGE, -2.4, 3.0, 2.4], [Kind.CRATE, 1.8, 5.2, 0.0], [Kind.LEDGE, 2.4, 7.4, 2.4],
			[Kind.CRATE, -1.6, 9.6, 0.0],
		],
		"coins": [[-1.6, 4.4, 1.6, 9.0, 0.0, 5]],
	},
	{
		"id": &"coin_slalom",
		"min": 0,
		"items": [
			[Kind.LEDGE, -3.8, 1.0, 3.0], [Kind.BUMPER, 4.5, 4.0, 27.0], [Kind.LEDGE, -3.4, 8.2, 3.0],
			[Kind.CRATE, 1.4, 10.6, 0.0],
		],
		"coins": [[-2.4, 2.4, 3.8, 5.6, 0.5, 8], [3.2, 6.2, -2.6, 9.6, 0.5, 8]],
	},
	{
		"id": &"pinball_gauntlet",
		"min": 12,
		"shape": NARROW,
		"items": [
			[Kind.LEDGE, 0.0, 0.6, 3.0], [Kind.BUMPER, -2.8, 3.2, -30.0], [Kind.BUMPER, 2.8, 5.8, 30.0],
			[Kind.BUMPER, -2.8, 8.4, -30.0], [Kind.CRATE, 1.4, 10.6, 0.0],
		],
		"coins": [],
	},
	{
		"id": &"shifting_bumper",
		"min": 12,
		"items": [
			[Kind.LEDGE, -3.8, 1.0, 3.0], [Kind.MOVER, 0.0, 3.8, 2.6], [Kind.CRATE, -3.4, 6.8, 0.0],
			[Kind.CRATE, 3.4, 6.8, 0.0], [Kind.MOVER, 0.0, 8.8, -2.6], [Kind.LEDGE, 3.8, 11.0, 2.8],
		],
		"coins": [[-1.8, 6.4, 1.8, 6.4, 0.4, 5]],
	},
	{
		"id": &"islands",
		"min": 12,
		"setpiece": true,
		"shape": WIDE,
		"items": [
			[Kind.LEDGE, -3.4, 1.0, 3.0], [Kind.LEDGE, 0.0, 4.2, 3.2], [Kind.BUMPER, -6.9, 4.2, -26.0],
			[Kind.BUMPER, 6.9, 4.2, 26.0], [Kind.CRATE, -3.6, 6.8, 0.0], [Kind.CRATE, 3.6, 6.8, 0.0],
			[Kind.LEDGE, 0.0, 8.8, 3.2],
		],
		"coins": [[-1.4, 5.6, 1.4, 5.6, 0.5, 5]],
	},
	{
		"id": &"crate_vault",
		"min": 24,
		"setpiece": true,
		"shape": WIDE,
		"items": [
			[Kind.LEDGE, 0.0, 1.0, 3.4], [Kind.CRATE, -2.6, 4.0, 0.0], [Kind.CRATE, 0.6, 5.4, 0.0],
			[Kind.LEDGE, 4.8, 3.8, 2.4], [Kind.CRATE, 7.2, 6.4, 1.0], [Kind.CRATE, -1.6, 7.4, 0.0],
			[Kind.LEDGE, -4.6, 9.0, 3.0],
		],
		"coins": [[4.4, 5.0, 6.4, 7.6, 0.3, 5]],
	},
	{
		"id": &"dogleg",
		"min": 24,
		"height": 18.0,
		"setpiece": true,
		"shape": [[4.8, 3.2, 5.0], [12.6, 3.2, 5.0]],
		"items": [
			[Kind.LEDGE, -2.8, 0.8, 3.2], [Kind.LEDGE, 2.6, 5.0, 3.0], [Kind.CRATE, -1.4, 7.4, 0.0],
			[Kind.BUMPER, -3.6, 9.2, -26.0], [Kind.CRATE, 1.6, 11.6, 0.0], [Kind.LEDGE, 1.6, 13.8, 2.8],
			[Kind.CRATE, -2.2, 16.2, 0.0],
		],
		"coins": [[-1.6, 2.4, 1.4, 6.4, 0.6, 6], [1.0, 14.8, -2.6, 17.4, 0.4, 5]],
	},
	{
		"id": &"s_bend",
		"min": 48,
		"height": 20.0,
		"setpiece": true,
		"shape": [[4.4, 3.0, 5.0], [7.2, 3.0, 5.0], [13.6, -3.0, 5.0], [15.8, -3.0, 5.0]],
		"items": [
			[Kind.LEDGE, -2.6, 1.0, 3.0], [Kind.LEDGE, 2.6, 5.0, 3.0], [Kind.CRATE, -1.4, 7.6, 0.0],
			[Kind.LEDGE, 2.6, 10.2, 2.8], [Kind.CRATE, -1.6, 12.0, 0.0], [Kind.LEDGE, -2.8, 14.4, 2.8],
			[Kind.CRATE, 1.4, 16.8, 0.0],
		],
		"coins": [[1.6, 6.2, -1.2, 11.0, 0.0, 6], [-1.6, 15.6, 1.8, 18.6, 0.3, 5]],
	},
	{
		"id": &"cryo_funnel",
		"min": 0,
		"map": &"cryo",
		"shape": [[1.4, 0.0, 6.0], [4.4, 0.0, 3.8], [7.2, 0.0, 3.8], [10.4, 0.0, 6.6]],
		"items": [
			[Kind.LEDGE, 0.0, 0.8, 3.4], [Kind.CRATE, -1.6, 4.4, 0.0], [Kind.BUMPER, 2.5, 6.2, 28.0],
			[Kind.LEDGE, -3.4, 9.6, 3.0],
		],
		"coins": [],
	},
	{
		"id": &"ice_slide",
		"min": 0,
		"map": &"cryo",
		"shape": [[3.0, 0.0, 7.2], [9.0, 0.0, 7.2]],
		"items": [
			[Kind.LEDGE, -3.8, 1.0, 3.2], [Kind.RAMP, 5.9, 4.0, 40.0], [Kind.CRATE, 0.4, 5.0, 0.0],
			[Kind.RAMP, -5.9, 7.2, -40.0], [Kind.CRATE, -1.4, 8.6, 0.0], [Kind.LEDGE, 2.8, 9.8, 3.0],
		],
		"coins": [[4.2, 4.6, 0.4, 7.4, 0.8, 6]],
	},
	{
		"id": &"updraft_shaft",
		"min": 0,
		"map": &"cryo",
		"shape": [[2.4, 0.0, 4.6], [9.4, 0.0, 4.6]],
		"items": [
			[Kind.VENT, 0.0, 1.0, 8.5], [Kind.LEDGE, -3.3, 2.6, 2.4], [Kind.LEDGE, 3.3, 6.6, 2.4],
			[Kind.CRATE, 0.0, 10.4, 0.0],
		],
		"coins": [[0.0, 3.0, 0.0, 9.0, 0.0, 6]],
	},
	{
		"id": &"ice_pocket",
		"min": 12,
		"map": &"cryo",
		"shape": [[2.0, 0.0, 6.0], [4.6, 1.3, 7.3], [7.0, 1.3, 7.3], [9.6, 0.0, 6.0]],
		"items": [
			[Kind.LEDGE, -3.0, 1.0, 3.2], [Kind.PANE, 4.7, 5.8, 90.0, 7.0], [Kind.CRATE, 5.9, 5.8, 0.0],
			[Kind.LEDGE, -4.6, 5.2, 2.8], [Kind.CRATE, 0.6, 7.4, 0.0], [Kind.LEDGE, 2.4, 10.6, 3.0],
		],
		"coins": [[5.5, 3.6, 5.5, 8.0, 0.0, 5], [6.6, 4.4, 6.6, 7.2, 0.0, 4]],
	},
	{
		"id": &"crystal_chamber",
		"min": 12,
		"map": &"cryo",
		"setpiece": true,
		"shape": [[4.0, 0.0, 8.4], [8.0, 0.0, 8.4]],
		"items": [
			[Kind.LEDGE, 0.0, 0.8, 3.2], [Kind.RAMP, -1.25, 5.4, 42.0], [Kind.RAMP, 1.25, 5.4, -42.0],
			[Kind.LEDGE, -6.2, 5.0, 2.8], [Kind.CRATE, 5.6, 4.6, 0.0], [Kind.CRATE, -3.8, 7.6, 0.0],
			[Kind.LEDGE, 1.0, 9.4, 3.4],
		],
		"coins": [[-4.4, 3.4, -4.4, 6.6, 0.0, 4], [4.4, 6.2, 2.0, 8.4, 0.0, 4]],
	},
	{
		"id": &"ice_shortcut",
		"min": 24,
		"map": &"cryo",
		"shape": [[2.6, 0.0, 4.4], [8.8, 0.0, 4.4]],
		"items": [
			[Kind.LEDGE, 1.4, 1.0, 3.0], [Kind.LEDGE, -3.2, 4.4, 2.2], [Kind.PANE, 2.2, 5.4, 0.0, 4.2],
			[Kind.CRATE, 1.4, 7.4, 1.0], [Kind.LEDGE, -2.4, 10.0, 3.0],
		],
		"coins": [[3.2, 6.6, 3.2, 8.6, 0.0, 3]],
	},
	{
		"id": &"twin_updraft",
		"min": 36,
		"map": &"cryo",
		"shape": [[3.0, 0.0, 7.6], [9.0, 0.0, 7.6]],
		"items": [
			[Kind.LEDGE, 0.0, 0.8, 3.0], [Kind.VENT, -4.6, 1.2, 8.0], [Kind.VENT, 4.6, 2.6, 8.0],
			[Kind.FAN, 0.0, 5.6, 4.0], [Kind.CRATE, -2.6, 8.6, 0.0], [Kind.LEDGE, 2.2, 10.8, 3.0],
		],
		"coins": [[-4.6, 3.0, -4.6, 8.0, 0.0, 5], [4.6, 4.0, 4.6, 9.0, 0.0, 5]],
	},
]


static func can_use(layout: Dictionary, map: MapDef) -> bool:
	return layout.get("map", map.id) == map.id and (map.plain_layouts or not layout.get("plain", false))


static func height_of(layout: Dictionary) -> float:
	return layout.get("height", HEIGHT)


static func is_setpiece(layout: Dictionary) -> bool:
	return layout.get("setpiece", false)
