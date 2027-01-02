extends SceneTree
## Checks the map screen, the difficulty of each room, its goals and the saved stars.
## Run: godot --headless --path . -s tests/test_maps.gd

const TEST_PROGRESS := "user://progress_maps_test.cfg"
const STEP := 1.0 / 60.0

var _failures := 0
var _checks := 0
var _players: Node
var _screen: Control
var _heist: Node
var _seen: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_players = root.get_node("Players")
	_forget_stars()
	_test_rooms()
	await _test_choosing()
	await _test_leaving()
	await _test_difficulty_counts()
	await _test_every_goal()
	await _test_careful_goals()
	await _test_saved_stars()
	_forget_stars()
	print("%d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _test_rooms() -> void:
	var all := HeistMap.all()
	_check(HeistFloor.map == all[0], "the first choice is the easiest room")
	var ids := {}
	for i in all.size():
		var map := all[i]
		ids[map.id] = true
		_check(map.difficulty.level == i + 1, "%s has its own difficulty" % map.title)
		_check(map.goals.size() == 3 and map.goals[0].kind == HeistGoal.Kind.SCORE, "%s has three goals, loot first" % map.title)
		# What one player alone finds, which is the least.
		var most := 2 * 200 + 500 + 150 + 10 * (HeistRules.COINS + HeistRules.COINS_EACH + map.table_coins.size())
		_check(map.goals[0].amount <= most, "%s holds enough loot, even for one player" % map.title)
		for goal in map.goals:
			_check(goal.kind != HeistGoal.Kind.STEAL or goal.loot in map.kinds(), "\"%s\" can be done there" % goal.words)
		if i > 0:
			var before := all[i - 1]
			var hard := map.difficulty
			var easier := before.difficulty
			_check(hard.noise > easier.noise and hard.speed > easier.speed and hard.round_time <= easier.round_time
					and hard.cage_time < easier.cage_time and hard.hunt_time > easier.hunt_time and map.goals[0].amount > before.goals[0].amount,
					"%s is harder than %s" % [map.title, before.title])
		_check(HeistRules.HUNT_SPEED * map.difficulty.speed < HeistRules.COIN_RUN_SPEED, "the giant in %s can be outrun" % map.title)
	_check(ids.size() == all.size(), "every room saves its own stars")


func _test_choosing() -> void:
	_players.clear()
	_players.join(0)
	_players.join(1)
	await _open_maps()
	_check(_screen._cards.size() == 5, "all five rooms are there")
	_check(_chosen() == "garden", "the first one is chosen")
	await _pad(1, JOY_BUTTON_DPAD_RIGHT)
	_check(_chosen() == "living_room" and HeistFloor.map.id == "living_room", "any player can go to the next one")
	_check(_screen.get_node("%Goals").map.id == "living_room", "with its goals")
	await _pad(0, JOY_BUTTON_DPAD_LEFT)
	await _pad(0, JOY_BUTTON_DPAD_LEFT)
	_check(_chosen() == "kitchen", "left of the first is the last")
	for amount: float in [0.7, 0.9, 1.0, 0.0]:
		await _stick(0, amount)
	_check(_chosen() == "garden", "one push of the stick moves one room")
	await _key(KEY_D)
	await _key(KEY_RIGHT)
	await _key(KEY_A)
	_check(_chosen() == "living_room", "the keyboard works too")
	var card: Control = _screen._cards[3]
	await _click(card.global_position + card.size / 2)
	_check(_chosen() == "bathroom" and _seen.is_empty(), "a click chooses a room")
	await _click(card.global_position + card.size / 2)
	_check(_seen == ["heist"], "and another click starts there")
	_seen.clear()
	await _pad(1, JOY_BUTTON_A)
	_check(_seen == ["heist"], "A starts the heist")
	await _key(KEY_SPACE)
	_check(_seen.size() == 2, "so does Space")


func _test_leaving() -> void:
	_seen.clear()
	await _pad(0, JOY_BUTTON_B)
	_check(_seen == ["lobby"] and _players.count() == 2, "B goes back to the lobby, and everyone still plays")
	_seen.clear()
	_players.leave(0)
	_check(_seen.is_empty(), "one player less is fine")
	_players.leave(1)
	_check(_seen == ["lobby"], "without players it goes back to the lobby")


func _test_difficulty_counts() -> void:
	var loud := {}
	var walked := {}
	for id: String in ["garden", "living_room", "kitchen"]:
		await _start(id)
		_check(_heist.time_left == _heist.map.difficulty.round_time, "the clock in %s starts at %s" % [id, HeistDifficulty.clock(_heist.time_left)])
		_heist.make_noise(0.1, Vector2.ZERO)
		loud[id] = _heist.noise
		var giant = _heist.giant
		giant._start_search()
		giant.at = _heist.map.chair_front
		var before: Vector2 = giant.at
		giant.stops.assign([_heist.map.stops[0]])
		for i in 60:
			_heist.tick(STEP)
			walked[id] = walked.get(id, 0.0) + giant.at.distance_to(before)
			before = giant.at
		_heist.cage.put_in(_heist.thieves[0])
		_check(_heist.thieves[0].cage_left == _heist.map.difficulty.cage_time, "and the cage there has its own time")
	_check(loud.garden < loud.living_room and loud.living_room < loud.kitchen, "the same noise is louder in a harder room")
	_check(walked.garden < walked.living_room and walked.living_room < walked.kitchen, "and the giant walks faster")


func _test_every_goal() -> void:
	for map in HeistMap.all():
		await _start(map.id)
		_check(_heist.goals_done().is_empty(), "%s starts without stars" % map.title)
		for thing in _heist.loot:
			if not _heist.over:
				_heist._steal(thing)
		_check(_heist.over and _heist.goals_done() == [0, 1, 2], "a perfect heist in %s gives all three" % map.title)
		_check(HeistProgress.stars(map) == 3 and HeistProgress.best(map) == _heist.score, "and they are saved")


func _test_careful_goals() -> void:
	# Doing nothing is not being careful.
	for id: String in ["living_room", "bedroom", "bathroom", "kitchen"]:
		await _start(id)
		_heist.finish(1)
		_check(_heist.goals_done().is_empty(), "leaving %s at once gives no stars" % id)
	await _start("living_room")
	_heist.break_vase()
	_check(_state(2) == HeistGoal.State.LOST and _state(0) == HeistGoal.State.OPEN, "a broken vase can't be undone")
	await _start("bedroom")
	_heist.make_noise(9.0, Vector2.ZERO)
	_check(_state(2) == HeistGoal.State.LOST, "neither can waking the giant")
	await _start("bathroom")
	_players.join(5)
	_heist._catch(_heist.thieves[0])
	_check(_state(2) == HeistGoal.State.LOST, "or getting caught")
	await _start("kitchen")
	_heist.score = 1000
	_heist.time_left = 20.5
	_check(_state(2) == HeistGoal.State.OPEN, "there is still time")
	_heist.time_left = 19.5
	_check(_state(2) == HeistGoal.State.LOST, "and then there isn't")
	await _start("garden")
	_steal("berry", 5)
	_check(_state(1) == HeistGoal.State.OPEN and _heist.map.goals[1].progress(_heist) == "5/6", "five strawberries are not six")
	_steal("berry", 1)
	_check(_state(1) == HeistGoal.State.DONE, "six are")


func _test_saved_stars() -> void:
	_forget_stars()
	var map := HeistMap.named("garden")
	_check(HeistProgress.stars(map) == 0 and HeistProgress.best(map) == 0, "without a file there are no stars")
	HeistProgress.add(map, [1] as Array[int], 300)
	HeistProgress.add(map, [0] as Array[int], 200)
	HeistProgress.read_again()
	_check(HeistProgress.has_star(map, 0) and HeistProgress.has_star(map, 1) and not HeistProgress.has_star(map, 2), "stars from different heists add up")
	_check(HeistProgress.best(map) == 300, "and the best score stays")
	_check(HeistProgress.stars(HeistMap.named("kitchen")) == 0, "each room has its own")
	var file := FileAccess.open(TEST_PROGRESS, FileAccess.WRITE)
	file.store_string("[garden]\nstars=\"oops\"\n")
	file.close()
	HeistProgress.read_again()
	_check(HeistProgress.stars(map) == 0, "a damaged file does no harm")


# --- Helpers

func _forget_stars() -> void:
	HeistProgress.path = TEST_PROGRESS
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROGRESS))
	HeistProgress.read_again()


func _open_maps() -> void:
	change_scene_to_file("res://scenes/maps/map_screen.tscn")
	await scene_changed
	_screen = current_scene
	for list: Array in [[_screen.heist_started, "heist"], [_screen.left_for_lobby, "lobby"]]:
		var what: Signal = list[0]
		for connection in what.get_connections():
			what.disconnect(connection.callable)
		what.connect(func() -> void: _seen.append(list[1]))
	await _frames(2)


func _chosen() -> String:
	var cards: Array = _screen._cards.filter(func(card) -> bool: return card.chosen)
	return cards[0].map.id if cards.size() == 1 else ""


## Opens a heist for one player that only moves when the test says so.
func _start(id: String) -> void:
	HeistFloor.map = HeistMap.named(id)
	_players.playing = false
	_players.clear()
	_players.join(0)
	change_scene_to_file("res://scenes/heist/heist.tscn")
	await scene_changed
	_heist = current_scene
	_heist.set_process(false)
	await process_frame


func _state(goal: int) -> HeistGoal.State:
	return _heist.map.goals[goal].state(_heist)


func _steal(kind: String, many: int) -> void:
	for thing in _heist.loot:
		if many > 0 and thing.kind == kind and not thing.stolen:
			_heist._steal(thing)
			many -= 1


func _click(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)
		await _frames(2)


func _stick(device: int, amount: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = amount
	Input.parse_input_event(event)
	await _frames(2)


func _pad(device: int, button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = device
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(2)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAILED: ", what)
