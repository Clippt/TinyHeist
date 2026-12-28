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
	await _frames(2)

	await _test_controller_moves_through_menu()
	await _test_play_and_quit()
	await _test_settings_with_controller()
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
	_check(_focused() == "Settings", "D-pad down selects Settings")
	_check(_input_device.kind == _input_device.Kind.CONTROLLER, "controller use is noticed")
	await _stick(1.0)
	_check(_focused() == "Quit", "left stick down selects Quit")
	await _stick(-1.0)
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
	_check(_focused() == "Back", "down selects Back")
	await _pad(JOY_BUTTON_A)
	_check(not panel.visible and _focused() == "Settings", "Back returns to the menu")
	await _pad(JOY_BUTTON_A)
	await _pad(JOY_BUTTON_B)
	_check(not panel.visible and _focused() == "Settings", "B also goes back")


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
	_check(_focused() == "Play", "arrow keys move the selection")
	_check(_input_device.kind == _input_device.Kind.KEYBOARD, "keyboard use is noticed")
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
	before = pip.position.x
	await _frames(5)
	_check(pip.position.x == before and pip.frame == 16, "thieves freeze when the giant stirs")
	await giant.settled
	await _frames(5)
	_check(pip.position.x > before, "thieves walk on when it settles")
	pip.position.x = 2079.9
	await _frames(5)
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
