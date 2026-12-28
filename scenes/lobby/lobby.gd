extends Control
## The lobby: every player joins with their own controller, gets ready, and the heist starts.

## Emitted when the countdown ends. Players then holds who plays with what.
signal heist_started
signal left_for_home

const TITLE := "Who's in?"
const COUNTDOWN := 3

## Seconds between the numbers of the countdown.
@export var count_time := 0.9

var counting := false

var _count := 0
var _wait := 0.0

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
	Players.clear()


func _process(delta: float) -> void:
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
	elif event is InputEventKey:
		match event.keycode:
			KEY_SPACE:
				_press(Players.KEYBOARD_SPACE)
			KEY_ENTER, KEY_KP_ENTER:
				_press(Players.KEYBOARD_ENTER)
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
		_show_count()
		_refresh()
	elif Players.count() < Players.FEWEST_TO_START:
		_notice.say("A heist needs at least 2 thieves")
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
	if counting and not Players.can_start():
		_stop_countdown()
	for card: PlayerCard in _cards:
		card.refresh()
	var pad := InputDevice.shows_controller()
	var select := "A" if pad else "Space"
	var back := "B" if pad else "Esc"
	if counting:
		_hints.hints = [[back, "Wait, not yet!"]]
	elif Players.can_start():
		_hints.hints = [["Menu" if pad else select, "Start the heist"], [back, "Not ready"]]
	elif pad:
		_hints.hints = [["A", "Join / ready"], ["B", "Leave"], ["Menu", "Start with 2 or more"]]
	else:
		_hints.hints = [["Space", "Player 1"], ["Enter", "Player 2"], ["Esc", "Leave"]]


func _last_keyboard_player() -> int:
	for device: int in [Players.KEYBOARD_ENTER, Players.KEYBOARD_SPACE]:
		if Players.place_of(device) != -1:
			return device
	return Players.NOBODY


## Until the first room exists, say so and let everyone get ready again.
func _on_heist_started() -> void:
	_notice.say("The first heist comes next!")
	Players.clear_ready()
