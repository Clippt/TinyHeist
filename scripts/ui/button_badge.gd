class_name ButtonBadge
## Draws the button that selects: a green A for controllers, Space for the keyboard.


## Draws the badge with its right edge at [param right], centred on that height.
static func draw_select(canvas: CanvasItem, right: Vector2, font: Font) -> void:
	match InputDevice.kind:
		InputDevice.Kind.CONTROLLER:
			_draw_a(canvas, right - Vector2(28, 0), font)
		InputDevice.Kind.KEYBOARD:
			_draw_key(canvas, right, "Space", font)


static func _draw_a(canvas: CanvasItem, center: Vector2, font: Font) -> void:
	canvas.draw_circle(center, 28, Palette.GREEN, true, -1, true)
	canvas.draw_circle(center, 28, Color.WHITE, false, 4, true)
	_draw_text(canvas, Rect2(center - Vector2(28, 28), Vector2(56, 56)), "A", 34, Color.WHITE, font)


static func _draw_key(canvas: CanvasItem, right: Vector2, text: String, font: Font) -> void:
	var rect := Rect2(right.x - 104, right.y - 24, 104, 48)
	var box := StyleBoxFlat.new()
	box.bg_color = Color.WHITE
	box.set_corner_radius_all(12)
	box.border_color = Palette.INK
	box.set_border_width_all(3)
	box.border_width_bottom = 7
	canvas.draw_style_box(box, rect)
	_draw_text(canvas, rect.grow_individual(0, 0, 0, -4), text, 28, Palette.INK, font)


static func _draw_text(canvas: CanvasItem, rect: Rect2, text: String, size: int, color: Color, font: Font) -> void:
	var height := font.get_ascent(size) + font.get_descent(size)
	var baseline := rect.get_center().y - height / 2 + font.get_ascent(size)
	canvas.draw_string(font, Vector2(rect.position.x, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, size, color)
