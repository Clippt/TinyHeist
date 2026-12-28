class_name OptionRow
extends Control
## One line in the settings panel. Left and right change it.
## With one step it is an on/off switch, with more steps it is a bar.

signal value_changed(value: int)

const BAR_WIDTH := 400.0
const SWITCH_WIDTH := 132.0
const EDGE := 36.0
const FONT_SIZE := 48

@export var label := ""
@export_range(1, 20) var steps := 1

var value := 0:
	set(new_value):
		value = clampi(new_value, 0, steps)
		queue_redraw()


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(grab_focus)


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left", true):
		_change_to(value - 1)
		accept_event()
	elif event.is_action_pressed("ui_right", true):
		_change_to(value + 1)
		accept_event()
	elif event.is_action_pressed("ui_accept") and steps == 1:
		_change_to(1 - value)
		accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_click(event.position.x)
		accept_event()


func _click(x: float) -> void:
	if steps == 1:
		_change_to(1 - value)
		return
	var bar_start := size.x - EDGE - BAR_WIDTH
	if x >= bar_start - EDGE:
		_change_to(ceili((x - bar_start) / BAR_WIDTH * steps))


func _change_to(new_value: int) -> void:
	var before := value
	value = new_value
	if value != before:
		value_changed.emit(value)


func _draw() -> void:
	var background := StyleBoxFlat.new()
	background.bg_color = Palette.INK_LIGHT
	background.set_corner_radius_all(int(size.y / 2))
	if has_focus():
		background.border_color = Palette.GOLD
		background.set_border_width_all(6)
	draw_style_box(background, Rect2(Vector2.ZERO, size))
	_draw_text(label, EDGE + 8, 400, HORIZONTAL_ALIGNMENT_LEFT, Palette.CREAM)
	if steps == 1:
		_draw_switch()
	else:
		_draw_bar()


func _draw_bar() -> void:
	var step := BAR_WIDTH / steps
	var start := size.x - EDGE - BAR_WIDTH
	var block := StyleBoxFlat.new()
	block.set_corner_radius_all(10)
	for i in steps:
		block.bg_color = Palette.GOLD if i < value else Palette.INK
		draw_style_box(block, Rect2(start + i * step + 3, size.y / 2 - 22, step - 6, 44))


func _draw_switch() -> void:
	var rect := Rect2(size.x - EDGE - SWITCH_WIDTH, size.y / 2 - 32, SWITCH_WIDTH, 64)
	var track := StyleBoxFlat.new()
	track.bg_color = Palette.GREEN if value == 1 else Palette.INK
	track.set_corner_radius_all(32)
	draw_style_box(track, rect)
	var knob := rect.end.x - 32 if value == 1 else rect.position.x + 32
	draw_circle(Vector2(knob, size.y / 2), 25, Color.WHITE, true, -1, true)
	var word := "On" if value == 1 else "Off"
	_draw_text(word, rect.position.x - 150, 126, HORIZONTAL_ALIGNMENT_RIGHT, Palette.CREAM)


func _draw_text(text: String, x: float, width: float, alignment: HorizontalAlignment, color: Color) -> void:
	var font := get_theme_font("font", "Label")
	var baseline := (size.y - font.get_height(FONT_SIZE)) / 2 + font.get_ascent(FONT_SIZE)
	draw_string(font, Vector2(x, baseline), text, alignment, width, FONT_SIZE, color)
