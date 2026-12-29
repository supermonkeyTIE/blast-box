class_name Catalog
extends RefCounted
## Everything that can be bought or selected.

const KIND_SKIN: StringName = &"skin"
const KIND_BLAST: StringName = &"blast"
const KIND_TRAIL: StringName = &"trail"
const KIND_MAP: StringName = &"map"
const KINDS: Array[StringName] = [KIND_SKIN, KIND_BLAST, KIND_TRAIL, KIND_MAP]

const AMMO: StringName = &"ammo"
const POWER: StringName = &"power"
const FOCUS: StringName = &"focus"
const MAGNET: StringName = &"magnet"

const MAPS: Array[MapDef] = [
	preload("res://assets/maps/foundry.tres"),
	preload("res://assets/maps/cryo.tres"),
	preload("res://assets/maps/scrapyard.tres"),
	preload("res://assets/maps/skyway.tres"),
	preload("res://assets/maps/abyss.tres"),
]
const SKINS: Array[SkinDef] = [
	preload("res://assets/skins/foundry_bot.tres"),
	preload("res://assets/skins/chrome_toaster.tres"),
	preload("res://assets/skins/retro_crt.tres"),
	preload("res://assets/skins/lucky_die.tres"),
	preload("res://assets/skins/boombox.tres"),
	preload("res://assets/skins/treasure_chest.tres"),
	preload("res://assets/skins/deep_diver.tres"),
	preload("res://assets/skins/toy_rocket.tres"),
	preload("res://assets/skins/gold_bullion.tres"),
]
const BLASTS: Array[BlastStyle] = [
	preload("res://assets/blasts/foundry.tres"),
	preload("res://assets/blasts/confetti.tres"),
	preload("res://assets/blasts/popcorn.tres"),
	preload("res://assets/blasts/plasma.tres"),
	preload("res://assets/blasts/bubble.tres"),
	preload("res://assets/blasts/slime.tres"),
	preload("res://assets/blasts/lightning.tres"),
	preload("res://assets/blasts/starburst.tres"),
]
const TRAILS: Array[TrailDef] = [
	preload("res://assets/trails/none.tres"),
	preload("res://assets/trails/smoke.tres"),
	preload("res://assets/trails/bubbles.tres"),
	preload("res://assets/trails/ember.tres"),
	preload("res://assets/trails/neon.tres"),
	preload("res://assets/trails/rainbow.tres"),
]
## `values` has one entry per level including level 0; `costs` one per purchase.
const UPGRADES: Array[Dictionary] = [
	{"id": AMMO, "name": "AMMO CAPACITY", "unit": "%d shells", "values": [2, 3, 4], "costs": [150, 450]},
	{"id": POWER, "name": "BLAST POWER", "unit": "%.1f m/s recoil", "values": [15.5, 16.3, 17.1, 17.9], "costs": [80, 200, 420]},
	{"id": FOCUS, "name": "SLOW-MO FOCUS", "unit": "%.1f s slow-mo", "values": [2.6, 3.1, 3.6, 4.1, 4.6], "costs": [60, 150, 320, 600]},
	{"id": MAGNET, "name": "COIN MAGNET", "unit": "%.1f m reach", "values": [2.4, 3.2, 4.0, 5.0], "costs": [50, 120, 260]},
]


static func upgrade(id: StringName) -> Dictionary:
	for entry: Dictionary in UPGRADES:
		if entry["id"] == id:
			return entry
	return {}


static func items(kind: StringName) -> Array[Resource]:
	var list: Array[Resource] = []
	match kind:
		KIND_SKIN: list.assign(SKINS)
		KIND_BLAST: list.assign(BLASTS)
		KIND_TRAIL: list.assign(TRAILS)
		KIND_MAP: list.assign(MAPS)
	return list


## Unknown ids (old or edited saves) fall back to the free default.
static func find(kind: StringName, id: StringName) -> Resource:
	var list: Array[Resource] = items(kind)
	for item: Resource in list:
		if item.get("id") == id:
			return item
	return list[0]


static func cost_of(kind: StringName, id: StringName) -> int:
	var item: Resource = find(kind, id)
	return (item as MapDef).unlock_coins if item is MapDef else int(item.get("cost"))
