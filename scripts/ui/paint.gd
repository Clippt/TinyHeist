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
## "A", "B", "Y", "Menu" and the PlayStation symbols are round controller buttons, "Stick" is the left stick, "Arrows" is left and right, anything else is a key.
static func button(canvas: CanvasItem, left: Vector2, what: String, radius := 28.0) -> void:
	match what:
		"A":
			_round_button(canvas, left + Vector2(radius, 0), radius, Palette.GREEN, what)
		"B":
			_round_button(canvas, left + Vector2(radius, 0), radius, Palette.RED, what)
		"Y":
			_round_button(canvas, left + Vector2(radius, 0), radius, Palette.GOLD, what)
		"Menu":
			_round_button(canvas, left + Vector2(radius, 0), radius, Palette.INK_PALE, "")
			for i in [-1, 0, 1]:
				var y: float = left.y + i * radius * 0.32
				canvas.draw_line(Vector2(left.x + radius * 0.58, y), Vector2(left.x + radius * 1.42, y), Color.WHITE, radius * 0.15, true)
		"Cross", "Circle", "Square", "Triangle":
			_round_button(canvas, left + Vector2(radius, 0), radius, Palette.INK, "")
			symbol(canvas, left + Vector2(radius, 0), radius * 0.42, what)
		"Stick":
			_round_button(canvas, left + Vector2(radius, 0), radius, Palette.INK_PALE, "")
			canvas.draw_circle(left + Vector2(radius, 0), radius * 0.52, Color.WHITE, true, -1, true)
		"Arrows":
			pill(canvas, Rect2(left.x, left.y - radius * 0.86, button_width(what, radius), radius * 1.72), Color.WHITE)
			for step: int in [-1, 1]:
				arrow(canvas, left + Vector2(button_width(what, radius) / 2 + step * radius * 0.55, 0), step, radius * 0.4, Palette.INK)
		_:
			_key(canvas, Rect2(left.x, left.y - radius * 0.86, button_width(what, radius), radius * 1.72), what)


static func button_width(what: String, radius := 28.0) -> float:
	if what in ["A", "B", "Y", "Menu", "Cross", "Circle", "Square", "Triangle", "Stick"]:
		return radius * 2
	if what == "Arrows":
		return radius * 2.6
	return text_width(what, int(radius)) + radius * 1.1


## One of the PlayStation symbols, in its own colour unless [param color] is given.
static func symbol(canvas: CanvasItem, center: Vector2, radius: float, what: String, color := Color.TRANSPARENT) -> void:
	var paint: Color = color if color.a > 0.0 else Palette.SYMBOLS[what]
	var width := radius * 0.36
	match what:
		"Cross":
			for side: float in [-1.0, 1.0]:
				var arm := Vector2(radius * 0.85, side * radius * 0.85)
				canvas.draw_line(center - arm, center + arm, paint, width, true)
		"Circle":
			canvas.draw_circle(center, radius * 0.95, paint, false, width, true)
		"Square":
			_outline(canvas, center, radius * 1.15, 4, PI / 4, paint, width)
		"Triangle":
			_outline(canvas, center + Vector2(0, radius * 0.15), radius * 1.15, 3, -PI / 2, paint, width)


static func _outline(canvas: CanvasItem, center: Vector2, radius: float, corners: int, turn: float, color: Color, width: float) -> void:
	var points := PackedVector2Array()
	# Going one step past the start closes the last corner neatly.
	for i in corners + 2:
		points.append(center + Vector2.from_angle(turn + TAU * i / corners) * radius)
	canvas.draw_polyline(points, color, width, true)


## A triangle that points left for -1 and right for 1.
static func arrow(canvas: CanvasItem, center: Vector2, step: int, radius: float, color: Color) -> void:
	var tip := center + Vector2(step * radius, 0)
	var back := center - Vector2(step * radius * 0.7, 0)
	canvas.draw_colored_polygon([tip, back + Vector2(0, radius), back - Vector2(0, radius)], color)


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
