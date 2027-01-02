class_name CodeBox
extends Control
## Five places for the letters of a room code. Type them, or pick them with a controller:
## up and down change a letter, left and right go to another place.

signal filled_in
signal edited

const GAP := 18.0

var letters: Array[String] = []
var _at := 0


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	clear()


func clear() -> void:
	letters.resize(RoomCode.LENGTH)
	letters.fill("")
	_at = 0
	queue_redraw()


func word() -> String:
	return "".join(letters)


func is_full() -> bool:
	return word().length() == RoomCode.LENGTH


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		grab_focus()
		_at = clampi(int(event.position.x / (size.x / RoomCode.LENGTH)), 0, RoomCode.LENGTH - 1)
		queue_redraw()
		return
	if event is InputEventKey and event.pressed and not event.ctrl_pressed:
		var letter := char(event.unicode).to_upper() if event.unicode else ""
		if letter and letter in RoomCode.LETTERS:
			letters[_at] = letter
			_move(1)
			_changed()
			return
		if event.keycode == KEY_BACKSPACE:
			if letters[_at] == "":
				_move(-1)
			letters[_at] = ""
			_changed()
			return
		if event.unicode > 32:
			# Not a letter that can be in a code.
			accept_event()
			return
	if event.is_action_pressed("ui_up", true):
		_turn(1)
	elif event.is_action_pressed("ui_down", true):
		if event is InputEventKey:
			# The buttons are below. With keys the letters are typed.
			return
		_turn(-1)
	elif event.is_action_pressed("ui_left", true):
		_move(-1)
		accept_event()
	elif event.is_action_pressed("ui_right", true):
		_move(1)
		accept_event()
	elif event.is_action_pressed("ui_accept"):
		accept_event()
		if is_full():
			filled_in.emit()
		elif letters[_at] != "":
			_move(1)


func _turn(step: int) -> void:
	var now := RoomCode.LETTERS.find(letters[_at]) if letters[_at] else (-1 if step > 0 else 0)
	letters[_at] = RoomCode.LETTERS[posmod(now + step, RoomCode.LETTERS.length())]
	_changed()


func _move(step: int) -> void:
	_at = clampi(_at + step, 0, RoomCode.LENGTH - 1)
	queue_redraw()


func _changed() -> void:
	accept_event()
	queue_redraw()
	edited.emit()


func _draw() -> void:
	var width := (size.x - GAP * (RoomCode.LENGTH - 1)) / RoomCode.LENGTH
	for i in RoomCode.LENGTH:
		var box := Rect2(i * (width + GAP), 0, width, size.y)
		var here := i == _at and has_focus()
		Paint.pill(self, box, Palette.GOLD if here else Palette.INK_PALE, 28)
		Paint.pill(self, box.grow(-6), Palette.INK, 23)
		Paint.text(self, box, letters[i] if letters[i] else "–", 92, Palette.CREAM if letters[i] else Palette.INK_PALE)
