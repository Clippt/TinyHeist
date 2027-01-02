extends Control
## Play online: make a room, or type the code of a friend's room.

signal closed
signal chosen

var _joining := false

@onready var _start: Control = %OnlineStart
@onready var _join: Control = %OnlineJoin
@onready var _code: CodeBox = %Code
@onready var _status: Label = %Status


func _ready() -> void:
	%MakeRoom.pressed.connect(_on_make_room)
	%JoinRoom.pressed.connect(_show_join)
	%OnlineBack.pressed.connect(close)
	%JoinNow.pressed.connect(_on_join)
	%JoinBack.pressed.connect(_back)
	_code.filled_in.connect(_on_join)
	_code.edited.connect(_refresh)
	Online.changed.connect(_on_online_changed)
	Online.ended.connect(_on_ended)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()


func open() -> void:
	show()
	_show_start()


## Straight into a friend's room, from a link.
func join(letters: String) -> void:
	show()
	_show_join()
	letters = RoomCode.clean(letters)
	for i in letters.length():
		_code.letters[i] = letters[i]
	_on_join()


func close() -> void:
	_stop()
	hide()
	closed.emit()


func _back() -> void:
	if _joining:
		_stop()
		_refresh()
		_code.grab_focus()
	elif _join.visible:
		_show_start()
	else:
		close()


func _stop() -> void:
	if _joining:
		_joining = false
		Online.close()


func _show_start() -> void:
	_join.hide()
	_start.show()
	%MakeRoom.grab_focus()


func _show_join() -> void:
	_start.hide()
	_join.show()
	_code.clear()
	_status.text = "Type the five letters your friend sees"
	_refresh()
	_code.grab_focus()


func _on_make_room() -> void:
	chosen.emit()
	Online.open_room()
	SceneChanger.open(Online.SCREENS[Online.LOBBY])


func _on_join() -> void:
	if _joining:
		return
	if not _code.is_full():
		_status.text = "A room code has five letters"
		return
	_joining = true
	chosen.emit()
	Online.join_room(_code.word())
	_refresh()
	%JoinBack.grab_focus()


func _process(_delta: float) -> void:
	if not _joining or Online.is_on():
		return
	match Online.step:
		Online.Step.CALLING:
			_status.text = "Calling…"
		Online.Step.LOOKING:
			_status.text = "Looking for the room…" if Online.waited() < 10.0 else "No answer yet. Is the room open on your friend's screen?"
		Online.Step.CONNECTING:
			_status.text = "Found it! Connecting…"


func _on_online_changed() -> void:
	# The host's screen opens by itself.
	if _joining and Online.is_on():
		_status.text = "You're in!"


func _on_ended(words: String) -> void:
	if not _joining:
		return
	_joining = false
	_status.text = words
	_refresh()
	_code.grab_focus()


func _refresh() -> void:
	%JoinNow.disabled = _joining or not _code.is_full()
	%JoinNow.focus_mode = Control.FOCUS_NONE if %JoinNow.disabled else Control.FOCUS_ALL
	%JoinBack.text = "Stop" if _joining else "Back"
