extends SceneTree
## Checks the home screen with pretend controller, keyboard and mouse input.
## Run: godot --headless --path . -s tests/test_home.gd

const TEST_SETTINGS := "user://settings_test.cfg"

var _failures := 0
var _checks := 0
var _home: Control
var _settings: Node
var _input_device: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_settings = root.get_node("Settings")
	_input_device = root.get_node("InputDevice")
	# Never touch the player's real settings.
	_settings.path = TEST_SETTINGS
	_settings.volume = 8
	_settings.fullscreen = false
	_home = load("res://scenes/home/home.tscn").instantiate()
	root.add_child(_home)
	# The real button would close the test, so only listen for it.
	_home.quit_requested.disconnect(quit)
	for connection in _home.play_requested.get_connections():
		_home.play_requested.disconnect(connection.callable)
	await _frames(2)

	await _test_controller_moves_through_menu()
	await _test_play_and_quit()
	await _test_settings_with_controller()
	_test_playstation()
	await _test_settings_are_saved()
	await _test_keyboard()
	await _test_mouse()
	await _test_second_controller()
	await _test_thieves_freeze_when_giant_stirs()

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	print("%d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _test_controller_moves_through_menu() -> void:
	_check(_focused() == "Play", "Play is selected first")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(_focused() == "Online", "D-pad down selects Play online")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(_focused() == "Settings", "and then Settings")
	_check(_input_device.kind == _input_device.Kind.CONTROLLER, "controller use is noticed")
	await _stick(1.0)
	_check(_focused() == "Quit", "left stick down selects Quit")
	await _stick(-1.0)
	await _pad(JOY_BUTTON_DPAD_UP)
	await _pad(JOY_BUTTON_DPAD_UP)
	_check(_focused() == "Play", "moving up returns to Play")


func _test_play_and_quit() -> void:
	var seen := []
	_home.play_requested.connect(func() -> void: seen.append("play"))
	_home.quit_requested.connect(func() -> void: seen.append("quit"))
	await _pad(JOY_BUTTON_A)
	_check(seen == ["play"], "A on Play asks to play")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	_check(seen == ["play", "quit"], "A on Quit asks to quit")
	await _pad(JOY_BUTTON_DPAD_UP)


func _test_settings_with_controller() -> void:
	var panel: Control = _home.get_node("%SettingsPanel")
	await _pad(JOY_BUTTON_A)
	_check(panel.visible, "A on Settings opens the panel")
	_check(not _home.get_node("%Menu").visible, "the menu hides behind it")
	_check(_focused() == "Volume", "Volume is selected first")
	await _pad(JOY_BUTTON_DPAD_LEFT)
	_check(_settings.volume == 7, "left lowers the volume")
	for i in 12:
		await _pad(JOY_BUTTON_DPAD_LEFT)
	_check(_settings.volume == 0, "volume stops at zero")
	_check(AudioServer.is_bus_mute(0), "zero volume is silent")
	for i in 12:
		await _pad(JOY_BUTTON_DPAD_RIGHT)
	_check(_settings.volume == 10, "volume stops at ten")
	_check(not AudioServer.is_bus_mute(0), "sound comes back")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(_focused() == "Fullscreen", "down selects Full screen")
	await _pad(JOY_BUTTON_A)
	_check(_settings.fullscreen, "A turns full screen on")
	await _pad(JOY_BUTTON_A)
	_check(not _settings.fullscreen, "A turns full screen off")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(_focused() == "GuideButton", "down selects Controller guide")
	await _test_guide(panel)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(_focused() == "Back", "down selects Back")
	await _pad(JOY_BUTTON_A)
	_check(not panel.visible and _focused() == "Settings", "Back returns to the menu")
	await _pad(JOY_BUTTON_A)
	await _pad(JOY_BUTTON_B)
	_check(not panel.visible and _focused() == "Settings", "B also goes back")


func _test_guide(panel: Control) -> void:
	var guide: Control = _home.get_node("%ControllerGuide")
	await _pad(JOY_BUTTON_A)
	_check(guide.visible, "A opens the controller guide")
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_START, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_X]:
		await _pad(button)
	_check(guide.visible and guide._pressed.has(JOY_BUTTON_X), "buttons can be tested without leaving")
	_check(not guide._playstation, "the guide starts with the controller in use")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	_check(guide._playstation and _home.get_node("%PlayStationTab").button_pressed, "R1 shows PlayStation")
	await _pad(JOY_BUTTON_X)
	_check(guide._playstation, "a picked picture stays")
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	_check(not guide._playstation, "L1 shows Xbox")
	await _key(KEY_RIGHT)
	_check(guide._playstation, "arrow keys switch too")
	_check(_home.get_node("%GuideBack").visible, "Back shows without a controller")
	await _pad(JOY_BUTTON_X)
	_check(not _home.get_node("%GuideBack").visible, "Back hides with a controller")
	await _pad(JOY_BUTTON_B)
	_check(not guide.visible and panel.visible, "B goes back to Settings, not further")
	_check(_focused() == "GuideButton", "the guide button is selected again")


func _test_playstation() -> void:
	for words: String in ["PS5 Controller", "DualSense Wireless Controller", "Wireless Controller",
			"Wireless Controller (STANDARD GAMEPAD Vendor: 054c Product: 09cc)", "Sony DualShock 4"]:
		_check(_input_device.is_playstation_name(words), words + " is PlayStation")
	for words: String in ["Xbox Wireless Controller", "Xbox Series Controller", "Nintendo Switch Pro Controller", ""]:
		_check(not _input_device.is_playstation_name(words), words + " is not PlayStation")
	_input_device._playstation[1] = true
	_check(_input_device.button_name("A", 1) == "Cross" and _input_device.button_name("A", 0) == "A", "each controller shows its own buttons")


func _test_settings_are_saved() -> void:
	_settings.volume = 3
	_settings._loading = true
	_settings.volume = 9
	_settings.load_from_disk()
	_check(_settings.volume == 3, "volume is remembered")
	var file := FileAccess.open(TEST_SETTINGS, FileAccess.WRITE)
	file.store_string("[settings]\nvolume=999\n")
	file.close()
	_settings.load_from_disk()
	_check(_settings.volume == 10, "a wrong saved volume is corrected")


func _test_keyboard() -> void:
	await _key(KEY_UP)
	await _key(KEY_UP)
	_check(_focused() == "Play", "arrow keys move the selection")
	_check(_input_device.kind == _input_device.Kind.KEYBOARD, "keyboard use is noticed")
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_SPACE)
	_check(_home.get_node("%SettingsPanel").visible, "Space selects")
	await _key(KEY_ESCAPE)
	_check(not _home.get_node("%SettingsPanel").visible, "Esc goes back")


func _test_mouse() -> void:
	var quit_button: Control = _home.get_node("%Quit")
	var motion := InputEventMouseMotion.new()
	motion.position = quit_button.get_global_rect().get_center()
	motion.global_position = motion.position
	motion.relative = Vector2(5, 5)
	root.push_input(motion, true)
	Input.parse_input_event(motion)
	await _frames(2)
	_check(_focused() == "Quit", "pointing at a button selects it")


func _test_second_controller() -> void:
	await _pad(JOY_BUTTON_DPAD_UP, 1)
	_check(_focused() == "Settings", "a second controller can use the menu too")


func _test_thieves_freeze_when_giant_stirs() -> void:
	var giant: Node = _home.get_node("%Giant")
	var thieves: Node = _home.get_node("%Thieves")
	var pip: Sprite2D = thieves.get_child(0)
	var before := pip.position.x
	await _frames(5)
	_check(pip.position.x > before, "thieves walk")
	giant.stir()
	await create_timer(thieves.freeze_time + 0.1).timeout
	before = pip.position.x
	await _frames(5)
	_check(pip.position.x == before, "thieves stand still when the giant stirs")
	_check(pip.get_instance_shader_parameter("frame_b") == 64.0, "thieves look scared")
	_check(pip.get_instance_shader_parameter("blend") == 1.0, "the scared pose is fully shown")
	await giant.settled
	await _frames(10)
	_check(pip.position.x > before, "thieves walk on when it settles")
	pip.position.x = 2079.99
	await create_timer(0.6).timeout
	_check(pip.position.x < 0, "a thief who leaves comes back on the left")


func _focused() -> String:
	var control := root.gui_get_focus_owner()
	return String(control.name) if control else ""


func _pad(button: JoyButton, device := 0) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = device
		event.button_index = button
		event.pressed = pressed
		event.pressure = 1.0 if pressed else 0.0
		Input.parse_input_event(event)
		await _frames(2)


func _stick(value: float) -> void:
	for amount: float in [value, 0.0]:
		var event := InputEventJoypadMotion.new()
		event.axis = JOY_AXIS_LEFT_Y
		event.axis_value = amount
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
