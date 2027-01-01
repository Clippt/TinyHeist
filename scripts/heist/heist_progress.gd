class_name HeistProgress
## The stars and the best score of every room, remembered between games on this PC.

static var path := "user://progress.cfg"
static var _file: ConfigFile


## True when this goal was ever reached.
static func has_star(map: HeistMap, goal: int) -> bool:
	return goal in _stars(map)


static func stars(map: HeistMap) -> int:
	return _stars(map).size()


static func best(map: HeistMap) -> int:
	return int(_open().get_value(map.id, "best", 0))


## Adds what this heist reached. Stars from earlier heists stay.
static func add(map: HeistMap, goals: Array[int], score: int) -> void:
	var all := _stars(map)
	for goal in goals:
		if goal not in all:
			all.append(goal)
	_open().set_value(map.id, "stars", all)
	_open().set_value(map.id, "best", maxi(best(map), score))
	var error := _open().save(path)
	if error != OK:
		push_warning("Could not save the stars: %s" % error_string(error))


## Forgets what was read, so that [member path] can change.
static func read_again() -> void:
	_file = null


static func _stars(map: HeistMap) -> Array:
	var saved: Variant = _open().get_value(map.id, "stars", [])
	# A file someone changed by hand must not break the game.
	return saved.filter(func(goal: Variant) -> bool: return goal is int and goal >= 0 and goal < map.goals.size()) if saved is Array else []


static func _open() -> ConfigFile:
	if _file == null:
		_file = ConfigFile.new()
		_file.load(path)
	return _file
