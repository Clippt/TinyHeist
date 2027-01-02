extends Control
## The map screen: the players pick the room to rob, and see how hard it is and what to do there.
## The room belongs to everyone, so every player can change it.

signal heist_started
signal left_for_lobby

const GAP := 24.0
## How far a stick must go to change the room, and come back before it can again.
const STICK_PUSHED := 0.6
const STICK_RELEASED := 0.3
## Loading the heist waits this long after a choice, and rests this long between two things.
const PREPARE_WAIT := 0.8
const PREPARE_GAP := 0.08

var _cards: Array[MapCard] = []
var _prepare_wait := PREPARE_WAIT
## Controllers whose stick is still pushed sideways.
var _pushed := {}

@onready var _hints: HintBar = %Hints
@onready var _details: Control = %Details
@onready var _goals: GoalList = %Goals
@onready var _play: Button = %Play


func _ready() -> void:
	heist_started.connect(SceneChanger.go_to.bind("res://scenes/heist/heist.tscn"))
	left_for_lobby.connect(SceneChanger.go_to.bind("res://scenes/lobby/lobby.tscn"))
	_add_cards()
	_details.draw.connect(_draw_details)
	_play.pressed.connect(_start)
	%Back.pressed.connect(_go_back)
	InputDevice.changed.connect(_refresh)
	Players.changed.connect(_on_players_changed)
	Online.changed.connect(_on_room_changed)
	_refresh()
	_show_choice()
	_play.grab_focus()


func _add_cards() -> void:
	var holder: Control = %Cards
	var all := HeistMap.all()
	var width := (holder.size.x - GAP * (all.size() - 1)) / all.size()
	for i in all.size():
		var card := MapCard.new()
		card.map = all[i]
		card.position = Vector2(i * (width + GAP), 0)
		card.size = Vector2(width, holder.size.y)
		card.clicked.connect(_on_card_clicked.bind(all[i]))
		holder.add_child(card)
		_cards.append(card)


func _process(delta: float) -> void:
	_prepare_heist(delta)


## Once the players have chosen for a moment, the heist is loaded bit by bit.
func _prepare_heist(delta: float) -> void:
	_prepare_wait -= delta
	if _prepare_wait > 0.0 or SceneChanger.busy or not Extras.here or DisplayServer.get_name() == "headless":
		return
	var thieves: Array[int] = []
	for place in Players.PLACES:
		if Players.has_joined(place):
			thieves.append(Players.thief_at(place))
	_prepare_wait = PREPARE_GAP if WarmUp.prepare_one(HeistFloor.map, thieves) else PREPARE_WAIT


func _unhandled_input(event: InputEvent) -> void:
	if SceneChanger.busy:
		return
	if event is InputEventJoypadMotion:
		_on_stick_moved(event)
		return
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventJoypadButton:
		match event.button_index:
			JOY_BUTTON_DPAD_LEFT:
				_step(-1)
			JOY_BUTTON_DPAD_RIGHT:
				_step(1)
			JOY_BUTTON_START:
				_start()
			JOY_BUTTON_B:
				_go_back()
	elif event is InputEventKey:
		match event.keycode:
			KEY_LEFT, KEY_A:
				_step(-1)
			KEY_RIGHT, KEY_D:
				_step(1)
			KEY_ESCAPE:
				_go_back()


func _on_stick_moved(event: InputEventJoypadMotion) -> void:
	if event.axis != JOY_AXIS_LEFT_X:
		return
	if absf(event.axis_value) < STICK_RELEASED:
		_pushed.erase(event.device)
	elif absf(event.axis_value) > STICK_PUSHED and not _pushed.has(event.device):
		_pushed[event.device] = true
		_step(int(signf(event.axis_value)))


func _step(step: int) -> void:
	var all := HeistMap.all()
	_choose(all[posmod(all.find(HeistFloor.map) + step, all.size())])


func _on_card_clicked(map: HeistMap) -> void:
	if SceneChanger.busy:
		return
	if map == HeistFloor.map:
		_start()
	else:
		_choose(map)


func _choose(map: HeistMap) -> void:
	Online.choose_map(map)
	_prepare_wait = PREPARE_WAIT
	%MoveSound.play()
	_show_choice()


func _show_choice() -> void:
	for card in _cards:
		card.chosen = card.map == HeistFloor.map
	_goals.map = HeistFloor.map
	_details.queue_redraw()


func _start() -> void:
	if not SceneChanger.busy:
		%GoSound.play()
		heist_started.emit()


func _go_back() -> void:
	if not SceneChanger.busy:
		left_for_lobby.emit()


## Without anyone left to play, the lobby is the place to join again.
func _on_players_changed() -> void:
	if Players.count() == 0 and not Online.is_guest():
		_go_back()


## A friend chose another map.
func _on_room_changed() -> void:
	_prepare_wait = PREPARE_WAIT
	_show_choice()


func _refresh() -> void:
	%Back.visible = not InputDevice.has_controller()
	var pad := InputDevice.shows_controller()
	_hints.hints = [["Arrows", "Choose"], [InputDevice.button_name("A") if pad else "Space", "Play"],
		[InputDevice.button_name("B") if pad else "Esc", "Back to the lobby"]]


func _draw_details() -> void:
	var map := HeistFloor.map
	var hard := map.difficulty
	Paint.pill(_details, Rect2(Vector2.ZERO, _details.size), Color(Palette.INK, 0.97), 44)
	Paint.text(_details, Rect2(44, 22, 700, 84), map.title, 68, Palette.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	var left := 44 + Paint.text_width(map.title, 68) + 28
	left += MapCard.difficulty(_details, Vector2(left, 68), hard, 38) + 26
	var dots := Shapes.new()
	for i in HeistDifficulty.LEVELS:
		dots.circle(Vector2(left + i * 30, 68), 11, hard.color if i < hard.level else Palette.INK_PALE)
	dots.draw(_details)
	Paint.text(_details, Rect2(44, 112, 780, 54), hard.words, 32, Color("c3c9f5"), HORIZONTAL_ALIGNMENT_LEFT)
	var facts := hard.facts()
	for i in facts.size():
		var box := Rect2(44 + i * 196, 190, 182, 132)
		Paint.pill(_details, box, Color("2f3670"), 24)
		Paint.text(_details, Rect2(box.position + Vector2(0, 12), Vector2(box.size.x, 42)), facts[i][0], 29, Color("aab2f0"))
		Paint.text(_details, Rect2(box.position + Vector2(0, 56), Vector2(box.size.x, 62)), facts[i][1], 43, Palette.CREAM)
	Paint.pill(_details, Rect2(860, 36, 4, _details.size.y - 72), Palette.INK_PALE, 2)
	Paint.text(_details, Rect2(902, 14, 300, 64), "Goals", 48, Palette.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	var best := HeistProgress.best(map)
	if best > 0:
		Paint.text(_details, Rect2(1112, 14, 600, 64), "Best: %d" % best, 40, Palette.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
