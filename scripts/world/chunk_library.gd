class_name ChunkLibrary
extends RefCounted
## Authored 12 m layouts. The spawner mirrors and jitters them.
## Item: [kind, x, y, value] where value is ledge width, bumper tilt in degrees, or fan spin.
## Optional "map" limits a layout to one map.
## Coin path: [from_x, from_y, to_x, to_y, arc_height, amount].

enum Kind { LEDGE, BUMPER, FAN, CRATE }

const HEIGHT: float = 12.0

const INTRO: Dictionary = {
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
		"min": 0,
		"items": [
			[Kind.LEDGE, -3.2, 1.2, 3.4], [Kind.LEDGE, 3.2, 5.2, 3.2], [Kind.LEDGE, -3.0, 9.4, 3.2],
			[Kind.CRATE, 0.2, 7.6, 0.0],
		],
		"coins": [[-2.0, 2.6, 2.4, 6.4, 1.6, 6]],
	},
	{
		"min": 0,
		"items": [
			[Kind.BUMPER, -4.5, 1.6, -28.0], [Kind.LEDGE, 3.6, 6.0, 3.0], [Kind.CRATE, -1.2, 8.4, 0.0],
			[Kind.LEDGE, 0.0, 3.0, 2.6],
		],
		"coins": [],
	},
	{
		"min": 12,
		"items": [
			[Kind.BUMPER, -4.5, 1.0, -26.0], [Kind.BUMPER, 4.5, 5.2, 26.0], [Kind.LEDGE, -3.4, 9.4, 3.2],
			[Kind.CRATE, 0.6, 2.6, 0.0],
		],
		"coins": [],
	},
	{
		"min": 12,
		"items": [
			[Kind.LEDGE, 3.8, 1.0, 3.0], [Kind.CRATE, 0.6, 3.6, 0.0], [Kind.CRATE, -0.8, 5.8, 0.0],
			[Kind.CRATE, 0.6, 8.0, 0.0], [Kind.LEDGE, -3.8, 9.6, 3.0],
		],
		"coins": [[2.8, 2.2, 3.4, 8.6, 0.0, 5]],
	},
	{
		"min": 24,
		"items": [
			[Kind.LEDGE, 0.0, 1.0, 3.2], [Kind.FAN, 0.0, 5.6, 5.0], [Kind.CRATE, -4.0, 5.2, 0.0],
			[Kind.CRATE, 4.0, 5.2, 0.0], [Kind.LEDGE, -3.6, 9.4, 3.0],
		],
		"coins": [[2.6, 2.4, 1.6, 9.4, 0.0, 5]],
	},
	{
		"min": 36,
		"items": [
			[Kind.LEDGE, -3.8, 1.0, 2.8], [Kind.FAN, 2.4, 3.8, -6.0], [Kind.BUMPER, -4.5, 5.8, -24.0],
			[Kind.FAN, -1.4, 10.0, 6.0], [Kind.LEDGE, 4.0, 9.0, 2.8],
		],
		"coins": [],
	},
	{
		"min": 60,
		"items": [
			[Kind.BUMPER, 0.0, 1.0, 0.0], [Kind.FAN, -3.6, 4.6, 7.0], [Kind.FAN, 3.6, 6.4, -7.0],
			[Kind.CRATE, 0.0, 7.4, 0.0], [Kind.LEDGE, -3.8, 9.8, 2.6],
		],
		"coins": [],
	},
	{
		"min": 0,
		"map": &"cryo",
		"items": [
			[Kind.BUMPER, -4.5, 1.0, -26.0], [Kind.BUMPER, 4.5, 4.4, 26.0], [Kind.BUMPER, -4.5, 7.8, -26.0],
			[Kind.LEDGE, 1.8, 10.4, 3.0],
		],
		"coins": [],
	},
	{
		"min": 0,
		"map": &"scrapyard",
		"items": [
			[Kind.LEDGE, 3.6, 1.0, 3.2], [Kind.CRATE, -4.0, 2.2, 0.0], [Kind.CRATE, -1.6, 4.2, 0.0],
			[Kind.CRATE, 0.6, 6.2, 0.0], [Kind.CRATE, 2.8, 8.2, 0.0], [Kind.FAN, -3.4, 8.6, 5.0],
		],
		"coins": [],
	},
	{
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
		"min": 0,
		"map": &"skyway",
		"items": [
			[Kind.LEDGE, -3.8, 1.2, 3.0], [Kind.BUMPER, 4.5, 4.0, 27.0], [Kind.CRATE, -2.0, 6.6, 0.0],
			[Kind.LEDGE, 1.6, 9.6, 3.0],
		],
		"coins": [[-3.0, 3.0, -4.6, 9.0, 0.0, 6]],
	},
	{
		"min": 24,
		"map": &"skyway",
		"items": [
			[Kind.BUMPER, 0.0, 0.8, 0.0], [Kind.CRATE, -4.2, 4.8, 0.0], [Kind.CRATE, 4.2, 4.8, 0.0],
			[Kind.LEDGE, 0.0, 8.8, 3.4],
		],
		"coins": [[-3.4, 6.2, 3.4, 6.2, 0.9, 7]],
	},
	{
		"min": 0,
		"map": &"abyss",
		"items": [
			[Kind.BUMPER, -4.4, 1.2, -24.0], [Kind.CRATE, 2.2, 4.4, 0.0], [Kind.BUMPER, 4.4, 6.8, 24.0],
			[Kind.LEDGE, -2.4, 10.0, 3.2],
		],
		"coins": [[-1.4, 5.6, 1.6, 9.4, 1.0, 6]],
	},
	{
		"min": 24,
		"map": &"abyss",
		"items": [
			[Kind.LEDGE, 3.6, 0.8, 3.0], [Kind.FAN, 0.2, 4.8, 4.0], [Kind.CRATE, -4.2, 4.6, 0.0],
			[Kind.BUMPER, -4.4, 8.4, -22.0], [Kind.CRATE, 3.6, 9.2, 0.0],
		],
		"coins": [[3.6, 3.2, 4.2, 7.6, 0.0, 5]],
	},
]
