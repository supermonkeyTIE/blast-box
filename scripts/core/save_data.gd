class_name SaveData
extends RefCounted
## Local persistence for best height and banked coins.

var best_height: int = 0
var total_coins: int = 0
var _path: String


func _init(path: String = "user://blast_box.cfg") -> void:
	_path = path
	var config: ConfigFile = ConfigFile.new()
	if config.load(_path) == OK:
		best_height = int(config.get_value("progress", "best_height", 0))
		total_coins = int(config.get_value("progress", "total_coins", 0))


## Banks a finished run. Returns true when it set a new best.
func commit_run(height: int, coins: int) -> bool:
	var is_best: bool = height > best_height
	best_height = maxi(best_height, height)
	total_coins += coins
	var config: ConfigFile = ConfigFile.new()
	config.set_value("progress", "best_height", best_height)
	config.set_value("progress", "total_coins", total_coins)
	var error: Error = config.save(_path)
	if error != OK:
		push_warning("Could not save progress: %s" % error_string(error))
	return is_best
