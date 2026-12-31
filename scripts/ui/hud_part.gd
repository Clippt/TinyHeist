class_name HudPart
extends Node2D
## One piece of the display over the heist. It keeps its picture until [method show_as] gets
## a new key: moving, growing or fading it costs almost nothing, while drawing it again does.

var used := false

var _key: Variant = null
var _paint: Callable


## [param paint] draws around the origin, with this part as the canvas.
func show_as(key: Variant, at: Vector2, paint: Callable) -> void:
	used = true
	position = at
	if key != _key:
		_key = key
		_paint = paint
		queue_redraw()


func _draw() -> void:
	if _paint.is_valid():
		_paint.call(self)
