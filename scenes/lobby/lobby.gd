extends Control
## The lobby: every player joins with their own controller, picks a thief and gets ready.

## Everyone is ready. Players then holds who plays with what.
signal everyone_ready
signal left_for_home

## How far a stick must go to change the thief, and come back before it can again.
const STICK_PUSHED := 0.6
const STICK_RELEASED := 0.3

## Controllers whose stick is still pushed sideways.
var _pushed := {}
## Until when a second press really leaves the online room.
var _sure_until := 0

@onready var _hints: HintBar = %Hints
@onready var _notice: Notice = %Notice
@onready var _cards: Array[Node] = %Cards.get_children()


func _ready() -> void:
	left_for_home.connect(SceneChanger.go_to.bind("res://scenes/home/home.tscn"))
	everyone_ready.connect(SceneChanger.go_to.bind("res://scenes/maps/map_screen.tscn"))
	%Back.pressed.connect(_go_home)
	Players.changed.connect(_refresh)
	InputDevice.changed.connect(_refresh)
	for card: PlayerCard in _cards:
		card.arrow_clicked.connect(_change_thief_at.bind(card.place))
	# Whoever comes back from a heist or the map screen still plays.
	Players.clear_ready()
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	# Nobody joins or leaves while the screen changes.
	if SceneChanger.busy:
		return
	if event is InputEventJoypadMotion:
		_on_stick_moved(event)
		return
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventJoypadButton:
		match event.button_index:
			JOY_BUTTON_A:
				_press(event.device)
			JOY_BUTTON_B:
				_back(event.device)
			JOY_BUTTON_START:
				_press_start(event.device)
			JOY_BUTTON_DPAD_LEFT:
				_change_thief(event.device, -1)
			JOY_BUTTON_DPAD_RIGHT:
				_change_thief(event.device, 1)
	elif event is InputEventKey:
		match event.keycode:
			KEY_SPACE:
				_press(Players.KEYBOARD_SPACE)
			KEY_ENTER, KEY_KP_ENTER:
				_press(Players.KEYBOARD_ENTER)
			KEY_A:
				_change_thief(Players.KEYBOARD_SPACE, -1)
			KEY_D:
				_change_thief(Players.KEYBOARD_SPACE, 1)
			KEY_LEFT:
				_change_thief(_arrow_keys_player(), -1)
			KEY_RIGHT:
				_change_thief(_arrow_keys_player(), 1)
			KEY_C:
				%Badge.copy_link()
			KEY_ESCAPE:
				_back(_last_keyboard_player())


## A: join, then get ready, then start once everybody is ready.
func _press(device: int) -> void:
	var place := Players.place_of(device)
	if place == -1:
		if Players.join(device) == -1:
			_notice.say("All four places are taken")
		else:
			%JoinSound.play()
	elif not Players.is_ready_at(place):
		Players.set_ready(place, true)
		%ReadySound.play()
	else:
		_press_start(device)


func _on_stick_moved(event: InputEventJoypadMotion) -> void:
	if event.axis != JOY_AXIS_LEFT_X:
		return
	if absf(event.axis_value) < STICK_RELEASED:
		_pushed.erase(event.device)
	elif absf(event.axis_value) > STICK_PUSHED and not _pushed.has(event.device):
		_pushed[event.device] = true
		_change_thief(event.device, int(signf(event.axis_value)))


func _change_thief(device: int, step: int) -> void:
	var place := Players.place_of(device)
	if place != -1:
		_change_thief_at(step, place)


func _change_thief_at(step: int, place: int) -> void:
	# Ready means the choice is made. B undoes it.
	if Players.is_ready_at(place):
		return
	Players.change_thief(place, step)
	%MoveSound.play()


## Left and right belong to the Enter player, or to the Space player when alone on the keyboard.
func _arrow_keys_player() -> int:
	if Players.place_of(Players.KEYBOARD_ENTER) != -1:
		return Players.KEYBOARD_ENTER
	return Players.KEYBOARD_SPACE


## B: undo one step. Ready, then joined, then back to the home screen.
func _back(device: int) -> void:
	var place := Players.place_of(device)
	if place == -1:
		_go_home()
		return
	elif Players.is_ready_at(place):
		Players.set_ready(place, false)
	else:
		Players.leave(place)
	%BackSound.play()


func _press_start(device: int) -> void:
	if Players.place_of(device) == -1:
		return
	if Players.can_start():
		%GoSound.play()
		everyone_ready.emit()
	elif Players.count() == 1:
		_notice.say("Get ready first")
	else:
		_notice.say("Not everyone is ready yet")


func _go_home() -> void:
	# Leaving by accident would be a pity, above all for the friends in the room.
	if (Online.is_host() and Online.friends() > 0 or Online.is_guest()) and Time.get_ticks_msec() > _sure_until:
		_sure_until = Time.get_ticks_msec() + 4000
		_notice.say("Again to close the room for everyone" if Online.is_host() else "Again to leave the room", 3.5)
		return
	left_for_home.emit()


func _refresh() -> void:
	for card: PlayerCard in _cards:
		card.refresh()
	%Back.visible = not InputDevice.has_controller()
	var pad := InputDevice.shows_controller()
	var select := InputDevice.button_name("A") if pad else "Space"
	var back := InputDevice.button_name("B") if pad else "Esc"
	if Players.can_start():
		_hints.hints = [["Menu" if pad else select, "Choose a map"], [back, "Not ready"]]
	elif pad:
		_hints.hints = [[select, "Join / ready"], ["Arrows", "Change thief"], [back, "Leave"], ["Menu", "Go on when ready"]]
	elif Online.is_on():
		_hints.hints = [["Space", "Join / ready"], ["Arrows", "Change thief"], ["Esc", "Leave"]]
	else:
		_hints.hints = [["Space", "Player 1"], ["Enter", "Player 2"], ["Arrows", "Change thief"], ["Esc", "Leave"]]


func _last_keyboard_player() -> int:
	for device: int in [Players.KEYBOARD_ENTER, Players.KEYBOARD_SPACE]:
		if Players.place_of(device) != -1:
			return device
	return Players.NOBODY
