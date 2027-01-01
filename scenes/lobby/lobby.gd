extends Control
## The lobby: every player joins with their own controller, picks a thief and gets ready.

## Emitted when the countdown ends. Players then holds who plays with what.
signal heist_started
signal left_for_home

const TITLE := "Who's in?"
const COUNTDOWN := 3
## Loading the heist waits this long after a choice, and rests this long between two things.
const PREPARE_WAIT := 1.2
const PREPARE_GAP := 0.08

## How far a stick must go to change the thief, and come back before it can again.
const STICK_PUSHED := 0.6
const STICK_RELEASED := 0.3

## Seconds between the numbers of the countdown.
@export var count_time := 0.9

var counting := false

var _count := 0
var _wait := 0.0
var _prepare_wait := PREPARE_WAIT
## How many players the countdown started with.
var _counted_players := 0
## Controllers whose stick is still pushed sideways.
var _pushed := {}

@onready var _title: Label = %Title
@onready var _hints: HintBar = %Hints
@onready var _notice: Notice = %Notice
@onready var _cards: Array[Node] = %Cards.get_children()


func _ready() -> void:
	left_for_home.connect(SceneChanger.go_to.bind("res://scenes/home/home.tscn"))
	heist_started.connect(_on_heist_started)
	%Back.pressed.connect(_go_home)
	Players.changed.connect(_refresh)
	InputDevice.changed.connect(_refresh)
	for card: PlayerCard in _cards:
		card.arrow_clicked.connect(_change_thief_at.bind(card.place))
	%RoomChoice.clicked.connect(_change_room)
	Players.clear()


func _process(delta: float) -> void:
	_prepare_heist(delta)
	if not counting:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_count -= 1
	if _count > 0:
		_show_count()
	else:
		_stop_countdown()
		%GoSound.play()
		heist_started.emit()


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
			JOY_BUTTON_Y:
				_change_room()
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
			KEY_TAB:
				_change_room()
			KEY_ESCAPE:
				_back(_last_keyboard_player())


## A: join, then get ready, then start once everybody is ready.
func _press(device: int) -> void:
	if counting:
		return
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
	if counting or Players.is_ready_at(place):
		return
	Players.change_thief(place, step)
	_prepare_wait = PREPARE_WAIT
	%MoveSound.play()


## Once the players have chosen for a moment, the heist is loaded bit by bit.
func _prepare_heist(delta: float) -> void:
	_prepare_wait -= delta
	if _prepare_wait > 0.0 or Players.count() == 0 or SceneChanger.busy or not Extras.here or DisplayServer.get_name() == "headless":
		return
	var thieves: Array[int] = []
	for place in Players.PLACES:
		if Players.has_joined(place):
			thieves.append(Players.thief_at(place))
	_prepare_wait = PREPARE_GAP if WarmUp.prepare_one(HeistFloor.map, thieves) else PREPARE_WAIT


## The room belongs to everyone, so anyone can change it.
func _change_room() -> void:
	if counting or SceneChanger.busy:
		return
	HeistFloor.map = HeistFloor.map.next()
	_prepare_wait = PREPARE_WAIT
	%RoomChoice.queue_redraw()
	%MoveSound.play()


## Left and right belong to the Enter player, or to the Space player when alone on the keyboard.
func _arrow_keys_player() -> int:
	if Players.place_of(Players.KEYBOARD_ENTER) != -1:
		return Players.KEYBOARD_ENTER
	return Players.KEYBOARD_SPACE


## B: undo one step. Countdown, then ready, then joined, then back to the home screen.
func _back(device: int) -> void:
	var place := Players.place_of(device)
	if counting:
		# Someone who isn't playing shouldn't stop the others.
		if place != -1:
			Players.set_ready(place, false)
	elif place == -1:
		_go_home()
		return
	elif Players.is_ready_at(place):
		Players.set_ready(place, false)
	else:
		Players.leave(place)
	%BackSound.play()


func _press_start(device: int) -> void:
	if counting or Players.place_of(device) == -1:
		return
	if Players.can_start():
		counting = true
		_count = COUNTDOWN
		_counted_players = Players.count()
		_show_count()
		_refresh()
	elif Players.count() == 1:
		_notice.say("Get ready first")
	else:
		_notice.say("Not everyone is ready yet")


func _go_home() -> void:
	left_for_home.emit()


func _show_count() -> void:
	_wait = count_time
	_title.text = "Starting in %d" % _count
	%CountSound.play()
	_title.pivot_offset = _title.size / 2
	_title.scale = Vector2(1.15, 1.15)
	create_tween().tween_property(_title, "scale", Vector2.ONE, 0.3).set_ease(Tween.EASE_OUT)


func _stop_countdown() -> void:
	counting = false
	_title.text = TITLE


func _refresh() -> void:
	# Someone left or lost their controller during the countdown.
	if counting and (not Players.can_start() or Players.count() < _counted_players):
		_stop_countdown()
	for card: PlayerCard in _cards:
		card.refresh()
	%Back.visible = not InputDevice.has_controller()
	var pad := InputDevice.shows_controller()
	var select := InputDevice.button_name("A") if pad else "Space"
	var back := InputDevice.button_name("B") if pad else "Esc"
	%RoomChoice.button = InputDevice.button_name("Y") if pad else "Tab"
	%RoomChoice.can_change = not counting
	if counting:
		_hints.hints = [[back, "Wait, not yet!"]]
	elif Players.can_start():
		_hints.hints = [["Menu" if pad else select, "Start the heist"], [back, "Not ready"]]
	elif pad:
		_hints.hints = [[select, "Join / ready"], ["Arrows", "Change thief"], [back, "Leave"], ["Menu", "Start when ready"]]
	else:
		_hints.hints = [["Space", "Player 1"], ["Enter", "Player 2"], ["Arrows", "Change thief"], ["Esc", "Leave"]]


func _last_keyboard_player() -> int:
	for device: int in [Players.KEYBOARD_ENTER, Players.KEYBOARD_SPACE]:
		if Players.place_of(device) != -1:
			return device
	return Players.NOBODY


func _on_heist_started() -> void:
	Players.clear_ready()
	SceneChanger.go_to("res://scenes/heist/heist.tscn")
