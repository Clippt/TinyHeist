extends Control
## Shows what each button does, on an Xbox or a PlayStation controller.
## Buttons light up when pressed, so players can test their controller.

signal closed

const LINE_COLOR := Color("fff6e0", 0.75)
const TITLE_SIZE := 42
const TEXT_SIZE := 30
## The drawing is made around (0, 0) and enlarged.
const DRAWING_SCALE := 1.3

## Where everything sits. PlayStation controllers have both sticks at the bottom.
const XBOX := {
	stick = Vector2(-165, -45), d_pad = Vector2(-85, 52), right_stick = Vector2(85, 52),
	face = Vector2(168, -45), menu = Vector2(46, -50), view = Vector2(-46, -50),
	faces = {JOY_BUTTON_Y: "Y", JOY_BUTTON_X: "X", JOY_BUTTON_B: "B", JOY_BUTTON_A: "A"},
}
const PLAYSTATION := {
	stick = Vector2(-88, 44), d_pad = Vector2(-190, -45), right_stick = Vector2(88, 44),
	face = Vector2(190, -45), menu = Vector2(112, -92), view = Vector2(-112, -92),
	faces = {JOY_BUTTON_Y: "Triangle", JOY_BUTTON_X: "Square", JOY_BUTTON_B: "Circle", JOY_BUTTON_A: "Cross"},
}
const FACE_OFFSETS := {
	JOY_BUTTON_Y: Vector2(0, -42), JOY_BUTTON_X: Vector2(-42, 0),
	JOY_BUTTON_B: Vector2(42, 0), JOY_BUTTON_A: Vector2(0, 42),
}
const XBOX_TIP := "Bluetooth: turn the controller on and hold its pair button until the Xbox light blinks fast.\n" \
		+ "Then on your PC, open Settings, Bluetooth & devices, Add device."
const PLAYSTATION_TIP := "Bluetooth: hold Create and the PS button (PS5), or Share and PS (PS4), until the light flashes.\n" \
		+ "Then on your PC, open Settings, Bluetooth & devices, Add device."
## Right half of the outline, from top to bottom. The left half mirrors it.
const OUTLINE: Array[Vector2] = [
	Vector2(0, -122), Vector2(110, -128), Vector2(205, -136), Vector2(268, -95), Vector2(305, 20),
	Vector2(328, 130), Vector2(300, 200), Vector2(240, 190), Vector2(170, 112), Vector2(90, 100), Vector2(0, 100),
]

var _pressed := {}
var _stick := Vector2.ZERO
var _body := PackedVector2Array()
var _playstation := false
## True once someone picks a picture. Until then it follows the controller in use.
var _picked := false
var _layout := XBOX

@onready var _hints: HintBar = %GuideHints


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	_body = _make_body()
	%GuideBack.pressed.connect(close)
	%XboxTab.pressed.connect(_pick.bind(false))
	%PlayStationTab.pressed.connect(_pick.bind(true))
	InputDevice.changed.connect(_follow_controller)
	_follow_controller()


func open() -> void:
	_pressed.clear()
	_stick = Vector2.ZERO
	_picked = false
	_follow_controller()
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
		if event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			_pick(event.button_index == JOY_BUTTON_RIGHT_SHOULDER)
		queue_redraw()
	elif event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_LEFT_X:
			_stick.x = event.axis_value
		elif event.axis == JOY_AXIS_LEFT_Y:
			_stick.y = event.axis_value
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventKey and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
		_pick(event.is_action("ui_right"))
	# Keep every button here for testing, except the one that goes back.
	if not event is InputEventMouse and not event.is_action("ui_cancel"):
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _pick(playstation: bool) -> void:
	_picked = true
	_show_layout(playstation)


func _follow_controller() -> void:
	_show_layout(_playstation if _picked else InputDevice.is_playstation())


func _show_layout(playstation: bool) -> void:
	_playstation = playstation
	_layout = PLAYSTATION if playstation else XBOX
	%Tip.text = PLAYSTATION_TIP if playstation else XBOX_TIP
	%GuideBack.visible = not InputDevice.has_controller()
	%XboxTab.button_pressed = not playstation
	%PlayStationTab.button_pressed = playstation
	if InputDevice.shows_controller():
		var shoulders := "L1  R1" if playstation else "LB  RB"
		_hints.hints = [[InputDevice.button_name("B"), "Back"], [shoulders, "Xbox or PlayStation"]]
	else:
		_hints.hints = [["Esc", "Back"], ["Arrows", "Xbox or PlayStation"]]
	queue_redraw()


func _draw() -> void:
	var center := Vector2(size.x / 2, 485)
	draw_set_transform(center, 0, Vector2.ONE * DRAWING_SCALE)
	_draw_controller()
	draw_set_transform(Vector2.ZERO)

	var d_pad_text: Array[String] = ["Move in the menus and", "change your thief."]
	var stick_text: Array[String] = ["Move your thief.", "Push gently to tiptoe,", "all the way to run."]
	var stick_lit := _stick.length() > 0.3
	if _playstation:
		_draw_label(center, _layout.d_pad - Vector2(48, 0), [Vector2(-310, -110), Vector2(-370, -110)], "D-pad", d_pad_text, _any_d_pad())
		_draw_label(center, _layout.stick - Vector2(52, 0), [Vector2(-370, 44)], "Left stick", stick_text, stick_lit)
	else:
		_draw_label(center, _layout.stick - Vector2(52, 0), [Vector2(-370, -45)], "Left stick", stick_text, stick_lit)
		_draw_label(center, _layout.d_pad + Vector2(0, 46), [Vector2(-85, 175), Vector2(-370, 175)], "D-pad", d_pad_text, _any_d_pad())

	var menu: Vector2 = _layout.menu
	var face: Vector2 = _layout.face
	_draw_label(center, menu - Vector2(0, 20), [Vector2(menu.x, -190), Vector2(370, -190)],
			"Options" if _playstation else "Menu", ["Start the heist or pause."], _is_pressed(JOY_BUTTON_START))
	_draw_label(center, face + Vector2(68, 0), [Vector2(370, -45)], _layout.faces[JOY_BUTTON_B],
			["Go back or leave."], _is_pressed(JOY_BUTTON_B))
	_draw_label(center, face + Vector2(0, 68), [Vector2(face.x, 145), Vector2(370, 145)], _layout.faces[JOY_BUTTON_A],
			["Select, join and get ready.", "Hold: grab, drag, open the cage.", "Tap beside a friend: push."], _is_pressed(JOY_BUTTON_A))
	Paint.text(self, Rect2(center.x - 190, center.y + 160, 430, 36), "Press any button", 28, Palette.CREAM)
	Paint.text(self, Rect2(center.x - 190, center.y + 196, 430, 36), "to test yours", 28, Palette.CREAM)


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
		Paint.pill(self, Rect2(side * 185 - 62, -158, 124, 60), Palette.GOLD if _is_pressed(JOY_BUTTON_LEFT_SHOULDER if side < 0 else JOY_BUTTON_RIGHT_SHOULDER) else Palette.CREAM, 24)
	draw_colored_polygon(_body, Palette.INK_PALE)
	var outline := _body.duplicate()
	outline.append(_body[0])
	draw_polyline(outline, Color.WHITE, 6, true)

	if _playstation:
		Paint.pill(self, Rect2(-82, -112, 164, 86), Palette.INK, 14)
	_draw_stick(_layout.stick, _stick.limit_length(1.0), 46, _stick.length() > 0.3)
	_draw_stick(_layout.right_stick, Vector2.ZERO, 46 if _playstation else 42, false)
	_draw_d_pad(_layout.d_pad)
	for small: Array in [[_layout.view, JOY_BUTTON_BACK], [_layout.menu, JOY_BUTTON_START]]:
		draw_circle(small[0], 15, Palette.GOLD if _is_pressed(small[1]) else Palette.INK, true, -1, true)
		draw_circle(small[0], 15, Color.WHITE, false, 2.5, true)
	for i in [-1, 0, 1]:
		var middle: Vector2 = _layout.menu + Vector2(0, i * 5)
		draw_line(middle - Vector2(7, 0), middle + Vector2(7, 0), Color.WHITE, 2.4, true)
	for button: int in FACE_OFFSETS:
		_draw_face(_layout.face + FACE_OFFSETS[button], _layout.faces[button], button)


func _draw_stick(at: Vector2, push: Vector2, radius: float, lit: bool) -> void:
	draw_circle(at, radius, Palette.INK, true, -1, true)
	var knob := at + push * radius * 0.35
	draw_circle(knob, radius * 0.68, Palette.GOLD if lit else Palette.CREAM, true, -1, true)
	draw_circle(knob, radius * 0.46, Color(Palette.INK, 0.18), true, -1, true)


func _draw_d_pad(center: Vector2) -> void:
	Paint.pill(self, Rect2(center - Vector2(42, 15), Vector2(84, 30)), Palette.INK, 7)
	Paint.pill(self, Rect2(center - Vector2(15, 42), Vector2(30, 84)), Palette.INK, 7)
	var arms := {
		JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN,
		JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT,
	}
	for button: int in arms:
		var tip: Vector2 = center + arms[button] * 34
		var side: Vector2 = arms[button].orthogonal() * 8
		var base: Vector2 = tip - arms[button] * 11
		draw_colored_polygon([tip, base + side, base - side], Palette.GOLD if _is_pressed(button) else Palette.CREAM)


func _draw_face(at: Vector2, what: String, button: int) -> void:
	var lit := _is_pressed(button)
	var color: Color = {"A": Palette.GREEN, "B": Palette.RED}.get(what, Palette.INK)
	draw_circle(at, 22, Palette.GOLD if lit else color, true, -1, true)
	draw_circle(at, 22, Color.WHITE, false, 3, true)
	if _playstation:
		Paint.symbol(self, at, 10, what, Palette.INK if lit else Color.TRANSPARENT)
	else:
		Paint.text(self, Rect2(at - Vector2(22, 22), Vector2(44, 44)), what, 26, Palette.INK if lit else Color.WHITE)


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
