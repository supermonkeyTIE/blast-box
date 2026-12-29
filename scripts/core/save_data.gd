class_name SaveData
extends RefCounted
## Wallet, records, upgrades and unlocks. Written to a ConfigFile and mirrored as JSON to
## whoever listens to `saved` (the CrazyGames data module on the web).

signal saved(json: String)

var coins: int = 0
var bests: Dictionary[StringName, int] = {}
var levels: Dictionary[StringName, int] = {}
var owned: Dictionary[StringName, Array] = {}
var equipped: Dictionary[StringName, StringName] = {}
var muted: bool = false
var tutorial_completed: bool = false
## Counts saves; the copy that has seen more play wins when merging with the cloud.
var revision: int = 0

var _path: String


func _init(path: String = "user://blast_box.cfg") -> void:
	_path = path
	_apply({})
	var config: ConfigFile = ConfigFile.new()
	if config.load(_path) != OK:
		return
	if config.has_section_key("progress", "data"):
		_apply(config.get_value("progress", "data"))
	else:  # Pass 1 saves
		coins = int(config.get_value("progress", "total_coins", 0))
		bests[Catalog.MAPS[0].id] = int(config.get_value("progress", "best_height", 0))
		tutorial_completed = best_overall() > 0


func best_for(map_id: StringName) -> int:
	return bests.get(map_id, 0)


func best_overall() -> int:
	var best: int = 0
	for height: int in bests.values():
		best = maxi(best, height)
	return best


## Banks a finished run. Returns true when it set a new best for that map.
func commit_run(map_id: StringName, height: int, earned: int) -> bool:
	var is_best: bool = height > best_for(map_id)
	bests[map_id] = maxi(best_for(map_id), height)
	coins += earned
	save()
	return is_best


func add_coins(amount: int) -> void:
	coins += amount
	save()


func level(id: StringName) -> int:
	return levels.get(id, 0)


func upgrade_value(id: StringName) -> float:
	return float(Catalog.upgrade(id)["values"][level(id)])


## Price of the next level, or -1 when maxed.
func upgrade_cost(id: StringName) -> int:
	var costs: Array = Catalog.upgrade(id)["costs"]
	return int(costs[level(id)]) if level(id) < costs.size() else -1


func buy_upgrade(id: StringName) -> bool:
	var cost: int = upgrade_cost(id)
	if cost < 0 or coins < cost:
		return false
	coins -= cost
	levels[id] = level(id) + 1
	save()
	return true


func can_afford_upgrade() -> bool:
	for entry: Dictionary in Catalog.UPGRADES:
		var cost: int = upgrade_cost(entry["id"])
		if cost >= 0 and coins >= cost:
			return true
	return false


func owns(kind: StringName, id: StringName) -> bool:
	if Catalog.cost_of(kind, id) == 0 or id in owned[kind]:
		return true
	return kind == Catalog.KIND_MAP and best_overall() >= (Catalog.find(kind, id) as MapDef).unlock_height


func buy(kind: StringName, id: StringName) -> bool:
	var cost: int = Catalog.cost_of(kind, id)
	if owns(kind, id) or coins < cost:
		return false
	coins -= cost
	owned[kind].append(id)
	save()
	return true


func equip(kind: StringName, id: StringName) -> bool:
	if not owns(kind, id):
		return false
	equipped[kind] = id
	save()
	return true


func set_muted(value: bool) -> void:
	muted = value
	save()


func complete_tutorial() -> void:
	if not tutorial_completed:
		tutorial_completed = true
		save()


func save() -> void:
	revision += 1
	_write()
	saved.emit(JSON.stringify(_to_dict()))


## Adopts a cloud copy if it has seen more play than this device. Returns true if it did.
func merge_cloud(json: String) -> bool:
	var parser: JSON = JSON.new()  # unlike parse_string, stays quiet on bad input
	if json.is_empty() or parser.parse(json) != OK:
		return false
	var data: Variant = parser.data
	if not data is Dictionary or int((data as Dictionary).get("revision", 0)) <= revision:
		return false
	var was_taught: bool = tutorial_completed
	_apply(data)
	tutorial_completed = tutorial_completed or was_taught
	_write()
	return true


func _write() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("progress", "data", _to_dict())
	var error: Error = config.save(_path)
	if error != OK:
		push_warning("Could not save progress: %s" % error_string(error))


func _to_dict() -> Dictionary:
	return {
		"revision": revision, "coins": coins, "bests": bests, "levels": levels,
		"owned": owned, "equipped": equipped, "muted": muted,
		"tutorial_completed": tutorial_completed,
	}


## Reads untrusted data: unknown ids are dropped and levels are clamped.
func _apply(data: Dictionary) -> void:
	revision = int(data.get("revision", 0))
	coins = maxi(int(data.get("coins", 0)), 0)
	muted = bool(data.get("muted", false))
	bests.clear()
	levels.clear()
	owned.clear()
	var saved_bests: Dictionary = data.get("bests", {})
	for map: MapDef in Catalog.MAPS:
		bests[map.id] = maxi(int(saved_bests.get(String(map.id), 0)), 0)
	# Saves from before the tutorial existed belong to players who already know the game.
	tutorial_completed = bool(data.get("tutorial_completed", best_overall() > 0))
	var saved_levels: Dictionary = data.get("levels", {})
	for entry: Dictionary in Catalog.UPGRADES:
		var id: StringName = entry["id"]
		levels[id] = clampi(int(saved_levels.get(String(id), 0)), 0, (entry["costs"] as Array).size())
	var saved_owned: Dictionary = data.get("owned", {})
	var saved_equipped: Dictionary = data.get("equipped", {})
	for kind: StringName in [Catalog.KIND_SKIN, Catalog.KIND_BLAST, Catalog.KIND_MAP]:
		var list: Array[StringName] = []
		for id: Variant in saved_owned.get(String(kind), []):
			if Catalog.find(kind, StringName(str(id))).get("id") == StringName(str(id)):
				list.append(StringName(str(id)))
		owned[kind] = list
	for kind: StringName in owned:
		var wanted: StringName = Catalog.find(kind, StringName(str(saved_equipped.get(String(kind), "")))).get("id")
		equipped[kind] = wanted if owns(kind, wanted) else Catalog.items(kind)[0].get("id")
