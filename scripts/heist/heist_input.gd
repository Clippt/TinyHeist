class_name HeistInput
## Reads one player's stick and grab button, from a controller or from their half of the keyboard.

## From this number on, a controller is in a friend's home. Online answers for those.
const FRIENDS := 1000

static var friend_stick: Callable
static var friend_grab: Callable
static var friend_buzz: Callable

## Which Shift keys are down. Each half of the keyboard has its own.
static var _left_shift := false
static var _right_shift := false


## The heist passes on every key, because Godot doesn't remember which Shift was pressed.
static func watch(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_SHIFT:
		if event.location != KEY_LOCATION_RIGHT:
			_left_shift = event.pressed
		if event.location != KEY_LOCATION_LEFT:
			_right_shift = event.pressed


## Where the player wants to go. Length 1 is running. y goes up the screen.
static func stick(device: int, alone_on_keyboard := false) -> Vector2:
	if device >= FRIENDS:
		return friend_stick.call(device)
	if device >= 0:
		var way := Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), -Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
		if way.length() < HeistRules.DEAD_ZONE:
			# The D-pad runs.
			way = Vector2(
				float(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_LEFT)),
				float(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_UP)) - float(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_DOWN)))
		return way.limit_length()
	var way := Vector2.ZERO
	var quiet := false
	if device == Players.KEYBOARD_SPACE or alone_on_keyboard:
		way += _keys(KEY_A, KEY_D, KEY_S, KEY_W)
		quiet = quiet or _left_shift
	if device == Players.KEYBOARD_ENTER or alone_on_keyboard:
		way += _keys(KEY_LEFT, KEY_RIGHT, KEY_DOWN, KEY_UP)
		quiet = quiet or _right_shift
	return way.limit_length() * (HeistRules.SNEAK_STICK if quiet else 1.0)


static func grab(device: int, alone_on_keyboard := false) -> bool:
	if device >= FRIENDS:
		return friend_grab.call(device)
	if device >= 0:
		return Input.is_joy_button_pressed(device, JOY_BUTTON_A)
	var space := Input.is_physical_key_pressed(KEY_SPACE)
	var enter := Input.is_physical_key_pressed(KEY_ENTER) or Input.is_physical_key_pressed(KEY_KP_ENTER)
	if alone_on_keyboard:
		return space or enter
	return space if device == Players.KEYBOARD_SPACE else enter


static func buzz(device: int, weak: float, strong: float, seconds: float) -> void:
	if device >= FRIENDS:
		friend_buzz.call(device, weak, strong, seconds)
	elif device >= 0:
		Input.start_joy_vibration(device, weak, strong, seconds)


## Letters by their place, so W, A, S and D stay together on every keyboard.
static func _keys(left: Key, right: Key, down: Key, up: Key) -> Vector2:
	return Vector2(
		float(Input.is_physical_key_pressed(right)) - float(Input.is_physical_key_pressed(left)),
		float(Input.is_physical_key_pressed(up)) - float(Input.is_physical_key_pressed(down)))
