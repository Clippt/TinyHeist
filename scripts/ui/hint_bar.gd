class_name HintBar
extends Control
## The dark bar at the bottom that says what each button does.

const FONT_SIZE := 40
const RADIUS := 30.0
const GAP := 56.0

## Pairs of a button and what it does, such as ["A", "Join"].
var hints: Array = []:
	set(value):
		hints = value
		queue_redraw()


func _draw() -> void:
	var width := -GAP
	for hint: Array in hints:
		width += _width_of(hint) + GAP
	var left := (size.x - width) / 2
	Paint.pill(self, Rect2(left - 44, 0, width + 88, size.y), Color(Palette.INK, 0.9))
	for hint: Array in hints:
		var button_width := Paint.button_width(hint[0], RADIUS)
		Paint.button(self, Vector2(left, size.y / 2), hint[0], RADIUS)
		Paint.text(self, Rect2(left + button_width + 16, 0, 900, size.y), hint[1], FONT_SIZE, Palette.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
		left += _width_of(hint) + GAP


func _width_of(hint: Array) -> float:
	return Paint.button_width(hint[0], RADIUS) + 16 + Paint.text_width(hint[1], FONT_SIZE)
