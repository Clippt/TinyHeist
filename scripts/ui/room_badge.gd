class_name RoomBadge
extends Control
## The code of the online room, for friends to type. Clicking it copies a link that goes straight in.

const COPIED_TIME := 2.5
const SLOW := 12.0

var _copied := 0.0
var _state := []


func _ready() -> void:
	visible = Online.is_on()
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Online.changed.connect(_refresh)


func _refresh() -> void:
	visible = Online.is_on()
	queue_redraw()


func _process(delta: float) -> void:
	if _copied > 0.0:
		_copied -= delta
		if _copied <= 0.0:
			queue_redraw()
	# The meeting server comes and goes without a signal.
	var state := [Online.can_be_found(), Online.alone_for < SLOW]
	if Online.is_host() and state != _state:
		_state = state
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		copy_link()
		accept_event()


func copy_link() -> void:
	if not visible or not Online.code:
		return
	DisplayServer.clipboard_set(Online.link_to_room())
	_copied = COPIED_TIME
	queue_redraw()


func _draw() -> void:
	if not Online.code:
		return
	Paint.pill(self, Rect2(Vector2.ZERO, size), Color.WHITE, 40)
	Paint.pill(self, Rect2(Vector2(5, 5), size - Vector2(10, 10)), Palette.INK, 36)
	Paint.text(self, Rect2(28, 8, 140, 78), "Room", 30, Color("aab2f0"), HORIZONTAL_ALIGNMENT_LEFT)
	Paint.text(self, Rect2(0, 8, size.x - 28, 78), " ".join(Online.code.letters.split("")), 52, Palette.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	var words := "Link copied. Send it to a friend!" if _copied > 0.0 else "Click or press C to copy the link"
	if Online.is_host() and not Online.can_be_found():
		words = "Opening the room…" if Online.alone_for < SLOW else "Can't reach the meeting server"
	Paint.text(self, Rect2(0, 78, size.x, 40), words, 24, Palette.CREAM)
