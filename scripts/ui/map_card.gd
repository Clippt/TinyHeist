class_name MapCard
extends Control
## One room on the map screen: its picture, how hard it is and the stars it gave.

signal clicked

const GROW := Vector2(1.06, 1.06)

var map: HeistMap
var chosen := false:
	set(value):
		if value == chosen:
			return
		chosen = value
		z_index = int(value)
		queue_redraw()
		if _tween:
			_tween.kill()
		_tween = create_tween()
		_tween.tween_property(self, "scale", GROW if value else Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

var _photo: Texture2D
var _tween: Tween


func _ready() -> void:
	pivot_offset = size / 2
	_photo = load(map.small_picture)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	if chosen:
		Paint.pill(self, box.grow(7), Palette.GOLD, 37)
	Paint.pill(self, box, Color("38407f") if chosen else Palette.INK, 30)
	var photo := Rect2(14, 14, size.x - 28, (size.x - 28) * 9.0 / 16.0)
	draw_texture_rect(_photo, photo, false, Color.WHITE if chosen else Color(0.78, 0.78, 0.84))
	draw_rect(photo, Color.WHITE if chosen else Color("8087b8"), false, 4)
	Paint.text(self, Rect2(0, photo.end.y + 6, size.x, 58), map.title, 42, Palette.CREAM)
	var shapes := Shapes.new()
	for i in map.goals.size():
		GoalList.star(shapes, Vector2(size.x - 86 + i * 32, photo.end.y + 90), 16, HeistProgress.has_star(map, i))
	shapes.draw(self)
	difficulty(self, Vector2(18, photo.end.y + 90), map.difficulty, 30)


## The word for how hard it is on its colour, starting at [param left] and centred on that height.
## Returns how wide it is.
static func difficulty(canvas: CanvasItem, left: Vector2, hard: HeistDifficulty, letters: int) -> float:
	var width := Paint.text_width(hard.title, letters) + letters * 1.2
	var box := Rect2(left.x, left.y - letters * 0.75, width, letters * 1.5)
	Paint.pill(canvas, box, hard.color)
	Paint.text(canvas, box, hard.title, letters, Palette.INK)
	return width
