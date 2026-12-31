extends SceneTree
## Checks the lobby with four pretend controllers and the keyboard.
## Run: godot --headless --path . -s tests/test_lobby.gd

var _failures := 0
var _checks := 0
var _lobby: Control
var _players: Node
var _seen: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_players = root.get_node("Players")
	await _test_play_opens_lobby()
	for connection in _lobby.left_for_home.get_connections():
		_lobby.left_for_home.disconnect(connection.callable)
	_lobby.left_for_home.connect(func() -> void: _seen.append("home"))
	for connection in _lobby.heist_started.get_connections():
		_lobby.heist_started.disconnect(connection.callable)
	_lobby.heist_started.connect(func() -> void:
		_seen.append("heist")
		_players.clear_ready())
	_lobby.count_time = 0.1

	await _test_joining()
	await _test_ready_and_start()
	await _test_cancel_countdown()
	await _test_leaving_keeps_places()
	await _test_unplugged_controller()
	await _test_four_players_and_a_fifth()
	await _test_changing_thief()
	await _test_changing_room()
	await _test_keyboard_players()
	await _test_back_goes_home()

	print("%d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _test_play_opens_lobby() -> void:
	change_scene_to_file("res://scenes/home/home.tscn")
	await create_timer(0.3).timeout
	await _pad(0, JOY_BUTTON_A)
	# Pressing again during the fade must not join by accident.
	await _pad(0, JOY_BUTTON_A)
	await create_timer(1.0).timeout
	_check(current_scene and current_scene.name == "Lobby", "Play opens the lobby")
	_lobby = current_scene
	_check(_players.count() == 0, "the lobby starts empty")


func _test_joining() -> void:
	await _pad(2, JOY_BUTTON_A)
	_check(_players.device_at(0) == 2, "the first to press A gets the first place")
	_check(not _lobby.get_node("%Back").visible, "Back hides with a controller")
	await _pad(0, JOY_BUTTON_A)
	_check(_players.device_at(1) == 0, "the second gets the second place")
	await _pad(3, JOY_BUTTON_START)
	_check(_players.count() == 2 and not _lobby.counting, "Menu from someone outside does nothing")


func _test_ready_and_start() -> void:
	await _pad(2, JOY_BUTTON_A)
	_check(_players.is_ready_at(0), "A again means ready")
	await _pad(2, JOY_BUTTON_START)
	_check(not _lobby.counting, "no start until everyone is ready")
	await _pad(0, JOY_BUTTON_A)
	await _pad(0, JOY_BUTTON_START)
	_check(_lobby.counting, "Menu starts the countdown")
	await create_timer(0.6).timeout
	_check(_seen == ["heist"], "the heist starts once after the countdown")
	_check(_players.count() == 2 and not _players.is_ready_at(0), "players stay joined afterwards")


func _test_cancel_countdown() -> void:
	_seen.clear()
	_lobby.count_time = 0.5
	await _pad(2, JOY_BUTTON_A)
	await _pad(0, JOY_BUTTON_A)
	await _pad(0, JOY_BUTTON_A)
	_check(_lobby.counting, "A starts too when everyone is ready")
	await _pad(3, JOY_BUTTON_B)
	_check(_lobby.counting, "someone outside can't stop the countdown")
	await _pad(2, JOY_BUTTON_B)
	_check(not _lobby.counting and not _players.is_ready_at(0), "B stops the countdown")
	await create_timer(1.7).timeout
	_check(_seen.is_empty(), "a stopped countdown starts nothing")
	_lobby.count_time = 0.1


func _test_leaving_keeps_places() -> void:
	await _pad(2, JOY_BUTTON_B)
	_check(not _players.has_joined(0) and _players.device_at(1) == 0, "others keep their place when someone leaves")
	await _pad(1, JOY_BUTTON_A)
	_check(_players.device_at(0) == 1, "a new player takes the free place")
	await _pad(1, JOY_BUTTON_A)
	await _pad(0, JOY_BUTTON_B)
	await _pad(0, JOY_BUTTON_B)
	_seen.clear()
	await _pad(1, JOY_BUTTON_START)
	_check(_lobby.counting, "one player alone can start")
	await create_timer(0.6).timeout
	_check(_seen == ["heist"], "the heist starts for one player")
	await _pad(1, JOY_BUTTON_START)
	_check(not _lobby.counting, "one player alone has to be ready first")
	await _pad(1, JOY_BUTTON_A)


func _test_unplugged_controller() -> void:
	await _pad(0, JOY_BUTTON_A)
	await _pad(0, JOY_BUTTON_A)
	_lobby.count_time = 0.5
	await _pad(1, JOY_BUTTON_START)
	_check(_lobby.counting, "countdown runs before unplugging")
	Input.joy_connection_changed.emit(1, false)
	await _frames(2)
	_check(not _players.has_joined(0), "an unplugged controller leaves")
	_check(not _lobby.counting, "unplugging stops the countdown, even if the others could go on")
	_lobby.count_time = 0.1


func _test_four_players_and_a_fifth() -> void:
	_players.clear()
	for device in 5:
		await _pad(device, JOY_BUTTON_A)
	_check(_players.count() == 4 and _players.place_of(4) == -1, "four can join, a fifth can't")
	for device in 4:
		await _pad(device, JOY_BUTTON_A)
	_check(_players.can_start(), "four ready players can start")


func _test_changing_thief() -> void:
	_players.clear()
	await _pad(0, JOY_BUTTON_A)
	await _pad(0, JOY_BUTTON_DPAD_RIGHT)
	_check(_players.thief_at(0) == 1, "right picks the next thief")
	await _pad(1, JOY_BUTTON_A)
	_check(_players.thief_at(1) == 2, "a new player starts with a thief nobody has")
	await _pad(1, JOY_BUTTON_DPAD_LEFT)
	_check(_players.thief_at(1) == 1 and _players.thief_at(0) == 1, "two players can pick the same thief")
	var first: Sprite2D = _lobby.get_node("%Cards/Place1/Portrait")
	var second: Sprite2D = _lobby.get_node("%Cards/Place2/Portrait")
	_check(first.get_instance_shader_parameter("recolor") != second.get_instance_shader_parameter("recolor"), "the same thief gets another colour")
	_check(first.visible and not _lobby.get_node("%Cards/Place3/Portrait").visible, "an empty place shows no thief")
	for amount: float in [0.7, 0.9, 1.0, 0.0]:
		await _stick(0, amount)
	_check(_players.thief_at(0) == 2, "one push of the stick moves one thief")
	await _pad(0, JOY_BUTTON_A)
	await _pad(0, JOY_BUTTON_DPAD_RIGHT)
	_check(_players.thief_at(0) == 2, "a ready player can't change by accident")
	await _pad(1, JOY_BUTTON_B)
	_check(not second.visible, "the thief goes away when a player leaves")

	_players.clear()
	await _key(KEY_SPACE)
	await _key(KEY_RIGHT)
	_check(_players.thief_at(0) == 1, "arrow keys work for a player alone on the keyboard")
	await _key(KEY_ENTER)
	await _key(KEY_RIGHT)
	_check(_players.thief_at(0) == 1 and _players.thief_at(1) == 3, "then they belong to the Enter player")
	await _key(KEY_D)
	_check(_players.thief_at(0) == 2, "A and D change the Space player")
	var card: Control = _lobby.get_node("%Cards").get_child(1)
	await _click(card.global_position + card._arrow_center(-1))
	_check(_players.thief_at(1) == 2, "clicking an arrow works too")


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


func _test_changing_room() -> void:
	var first: String = HeistFloor.map.title
	await _pad(0, JOY_BUTTON_Y)
	_check(first == "Living room" and HeistFloor.map.title == "Kitchen", "Y changes the room")
	var titles := {first: true}
	for i in HeistMap.all().size() - 1:
		titles[HeistFloor.map.title] = true
		await _pad(0, JOY_BUTTON_Y)
	_check(titles.size() == 5 and HeistFloor.map.title == first, "through all five rooms and back again")


func _test_keyboard_players() -> void:
	_seen.clear()
	_players.clear()
	await _key(KEY_SPACE)
	await _key(KEY_ENTER)
	_check(_players.count() == 2, "Space and Enter are two players")
	_check(_lobby.get_node("%Back").visible, "Back shows without a controller")
	await _key(KEY_ESCAPE)
	_check(_players.count() == 1 and _players.has_joined(0), "Esc removes the last keyboard player")
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	await _key(KEY_SPACE)
	await _key(KEY_SPACE)
	await create_timer(0.6).timeout
	_check(_seen == ["heist"], "two keyboard players can start")


func _test_back_goes_home() -> void:
	_seen.clear()
	_players.clear()
	await _pad(0, JOY_BUTTON_B)
	_check(_seen == ["home"], "B without joining goes back to the home screen")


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
