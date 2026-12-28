extends Control
## Shows what each button does. Buttons light up when pressed, so players can test their controller.

signal closed

const LINE_COLOR := Color("fff6e0", 0.75)
const TITLE_SIZE := 42
const TEXT_SIZE := 30
## The drawing is made around (0, 0) and enlarged.
const DRAWING_SCALE := 1.3

const STICK := Vector2(-165, -45)
const D_PAD := Vector2(-85, 52)
const RIGHT_STICK := Vector2(85, 52)
const FACE := Vector2(168, -45)
const MENU := Vector2(46, -50)
const VIEW := Vector2(-46, -50)
## Right half of the outline, from top to bottom. The left half mirrors it.
const OUTLINE: Array[Vector2] = [
	Vector2(0, -122), Vector2(110, -128), Vector2(205, -136), Vector2(268, -95), Vector2(305, 20),
	Vector2(328, 130), Vector2(300, 200), Vector2(240, 190), Vector2(170, 112), Vector2(90, 100), Vector2(0, 100),
]

var _pressed := {}
var _stick := Vector2.ZERO
var _body := PackedVector2Array()

@onready var _hints: HintBar = %GuideHints


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	_body = _make_body()
	%GuideBack.pressed.connect(close)
	InputDevice.changed.connect(_refresh_hints)
	_refresh_hints()


func open() -> void:
	_pressed.clear()
	_stick = Vector2.ZERO
	show()
	grab_focus()


func close() -> void:
	hide()
	closed.emit()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventJoypadButton:
		_pressed[event.button_index] = event.pressed
		queue_redraw()
	elif event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_LEFT_X:
			_stick.x = event.axis_value
		elif event.axis == JOY_AXIS_LEFT_Y:
			_stick.y = event.axis_value
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	# Keep every button here for testing, except the one that goes back.
	if not event is InputEventMouse and not event.is_action("ui_cancel"):
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _refresh_hints() -> void:
	_hints.hints = [["B" if InputDevice.shows_controller() else "Esc", "Back"]]


func _draw() -> void:
	var center := Vector2(size.x / 2, 485)
	draw_set_transform(center, 0, Vector2.ONE * DRAWING_SCALE)
	_draw_controller()
	draw_set_transform(Vector2.ZERO)

	_draw_label(center, STICK - Vector2(52, 0), [Vector2(-370, -45)], "Left stick",
			["Move your thief.", "Push gently to tiptoe,", "all the way to run."], _stick.length() > 0.3)
	_draw_label(center, D_PAD + Vector2(0, 46), [Vector2(-85, 175), Vector2(-370, 175)], "D-pad",
			["Move in the menus.", "The left stick works too."], _any_d_pad())
	_draw_label(center, MENU - Vector2(0, 20), [Vector2(46, -190), Vector2(370, -190)], "Menu",
			["Start the heist or pause."], _is_pressed(JOY_BUTTON_START))
	_draw_label(center, FACE + Vector2(68, 0), [Vector2(370, -45)], "B",
			["Go back or leave."], _is_pressed(JOY_BUTTON_B))
	_draw_label(center, FACE + Vector2(0, 68), [Vector2(168, 145), Vector2(370, 145)], "A",
			["Select, join and get ready.", "In the heist, hold it to", "grab and carry loot."], _is_pressed(JOY_BUTTON_A))


## Draws a line from a button through [param corners] and writes beside its end.
func _draw_label(center: Vector2, from: Vector2, corners: Array[Vector2], title: String, lines: Array[String], lit: bool) -> void:
	var color := Palette.GOLD if lit else LINE_COLOR
	var points := PackedVector2Array([center + from * DRAWING_SCALE])
	for corner in corners:
		points.append(center + corner * DRAWING_SCALE)
	draw_polyline(points, color, 4, true)
	draw_circle(points[0], 6, color, true, -1, true)

	var end := points[-1]
	var on_left := end.x < center.x
	var width := 420.0
	var left := end.x - 18 - width if on_left else end.x + 18
	var alignment := HORIZONTAL_ALIGNMENT_RIGHT if on_left else HORIZONTAL_ALIGNMENT_LEFT
	var top := end.y - 28
	Paint.text(self, Rect2(left, top, width, 52), title, TITLE_SIZE, Palette.GOLD, alignment)
	for i in lines.size():
		Paint.text(self, Rect2(left, top + 54 + i * 38, width, 38), lines[i], TEXT_SIZE, Palette.CREAM, alignment)


func _draw_controller() -> void:
	for side: float in [-1.0, 1.0]:
		Paint.pill(self, Rect2(side * 185 - 62, -158, 124, 60), Palette.CREAM, 24)
	draw_colored_polygon(_body, Palette.INK_PALE)
	var outline := _body.duplicate()
	outline.append(_body[0])
	draw_polyline(outline, Color.WHITE, 6, true)

	_draw_stick(STICK, _stick.limit_length(1.0), 48, _stick.length() > 0.3)
	_draw_stick(RIGHT_STICK, Vector2.ZERO, 42, false)
	_draw_d_pad()
	for small: Array in [[VIEW, JOY_BUTTON_BACK], [MENU, JOY_BUTTON_START]]:
		draw_circle(small[0], 15, Palette.GOLD if _is_pressed(small[1]) else Palette.INK, true, -1, true)
		draw_circle(small[0], 15, Color.WHITE, false, 2.5, true)
	for i in [-1, 0, 1]:
		var y: float = MENU.y + i * 5
		draw_line(Vector2(MENU.x - 7, y), Vector2(MENU.x + 7, y), Color.WHITE, 2.4, true)

	_draw_face(Vector2(0, -42), "Y", JOY_BUTTON_Y, Palette.INK)
	_draw_face(Vector2(-42, 0), "X", JOY_BUTTON_X, Palette.INK)
	_draw_face(Vector2(42, 0), "B", JOY_BUTTON_B, Palette.RED)
	_draw_face(Vector2(0, 42), "A", JOY_BUTTON_A, Palette.GREEN)


func _draw_stick(at: Vector2, push: Vector2, radius: float, lit: bool) -> void:
	draw_circle(at, radius, Palette.INK, true, -1, true)
	var knob := at + push * radius * 0.35
	draw_circle(knob, radius * 0.68, Palette.GOLD if lit else Palette.CREAM, true, -1, true)
	draw_circle(knob, radius * 0.46, Color(Palette.INK, 0.18), true, -1, true)


func _draw_d_pad() -> void:
	Paint.pill(self, Rect2(D_PAD - Vector2(42, 15), Vector2(84, 30)), Palette.INK, 7)
	Paint.pill(self, Rect2(D_PAD - Vector2(15, 42), Vector2(30, 84)), Palette.INK, 7)
	var arms := {
		JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN,
		JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT,
	}
	for button: int in arms:
		var tip: Vector2 = D_PAD + arms[button] * 34
		var side: Vector2 = arms[button].orthogonal() * 8
		var base: Vector2 = tip - arms[button] * 11
		draw_colored_polygon([tip, base + side, base - side], Palette.GOLD if _is_pressed(button) else Palette.CREAM)


func _draw_face(offset: Vector2, letter: String, button: int, color: Color) -> void:
	var at := FACE + offset
	var lit := _is_pressed(button)
	draw_circle(at, 22, Palette.GOLD if lit else color, true, -1, true)
	draw_circle(at, 22, Color.WHITE, false, 3, true)
	Paint.text(self, Rect2(at - Vector2(22, 22), Vector2(44, 44)), letter, 26, Palette.INK if lit else Color.WHITE)


func _is_pressed(button: int) -> bool:
	return _pressed.get(button, false)


func _any_d_pad() -> bool:
	return _is_pressed(JOY_BUTTON_DPAD_UP) or _is_pressed(JOY_BUTTON_DPAD_DOWN) \
			or _is_pressed(JOY_BUTTON_DPAD_LEFT) or _is_pressed(JOY_BUTTON_DPAD_RIGHT)


## Rounds the outline into a smooth closed shape.
static func _make_body() -> PackedVector2Array:
	var corners := OUTLINE.duplicate()
	for i in range(OUTLINE.size() - 2, 0, -1):
		corners.append(OUTLINE[i] * Vector2(-1, 1))
	var shape := PackedVector2Array()
	var count := corners.size()
	for i in count:
		for step in 8:
			shape.append(corners[i].cubic_interpolate(corners[(i + 1) % count], corners[i - 1], corners[(i + 2) % count], step / 8.0))
	return shape
