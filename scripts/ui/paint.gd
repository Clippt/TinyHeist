class_name Paint
## Small drawing helpers shared by the menus: text and button pictures.


static func text(canvas: CanvasItem, rect: Rect2, words: String, size: int, color: Color,
		alignment := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var font := default_font()
	var height := font.get_ascent(size) + font.get_descent(size)
	var baseline := rect.get_center().y - height / 2 + font.get_ascent(size)
	canvas.draw_string(font, Vector2(rect.position.x, baseline), words, alignment, rect.size.x, size, color)


static func text_width(words: String, size: int) -> float:
	return default_font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


static func pill(canvas: CanvasItem, rect: Rect2, color: Color, radius := -1) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(int(rect.size.y / 2) if radius < 0 else radius)
	box.corner_detail = 16
	canvas.draw_style_box(box, rect)


## A picture of a button, starting at [param left] and centred on that height.
## "A", "B" and "Menu" are round controller buttons, anything else is a key.
static func button(canvas: CanvasItem, left: Vector2, what: String, radius := 28.0) -> void:
	match what:
		"A":
			_round_button(canvas, left + Vector2(radius, 0), radius, Palette.GREEN, what)
		"B":
			_round_button(canvas, left + Vector2(radius, 0), radius, Palette.RED, what)
		"Menu":
			_round_button(canvas, left + Vector2(radius, 0), radius, Palette.INK_PALE, "")
			for i in [-1, 0, 1]:
				var y: float = left.y + i * radius * 0.32
				canvas.draw_line(Vector2(left.x + radius * 0.58, y), Vector2(left.x + radius * 1.42, y), Color.WHITE, radius * 0.15, true)
		_:
			_key(canvas, Rect2(left.x, left.y - radius * 0.86, button_width(what, radius), radius * 1.72), what)


static func button_width(what: String, radius := 28.0) -> float:
	if what in ["A", "B", "Menu"]:
		return radius * 2
	return text_width(what, int(radius)) + radius * 1.1


static func default_font() -> Font:
	return ThemeDB.get_project_theme().default_font


static func _round_button(canvas: CanvasItem, center: Vector2, radius: float, color: Color, letter: String) -> void:
	canvas.draw_circle(center, radius, color, true, -1, true)
	canvas.draw_circle(center, radius, Color.WHITE, false, radius * 0.14, true)
	if letter:
		text(canvas, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2), letter, int(radius * 1.2), Color.WHITE)


static func _key(canvas: CanvasItem, rect: Rect2, letter: String) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color.WHITE
	box.set_corner_radius_all(12)
	box.border_color = Palette.INK
	box.set_border_width_all(3)
	box.border_width_bottom = 7
	canvas.draw_style_box(box, rect)
	text(canvas, rect.grow_individual(0, 0, 0, -4), letter, int(rect.size.y * 0.58), Palette.INK)
