class_name Shapes
## Gathers pills, circles and stars with smooth edges and draws them all at once. The PC
## needs about as long for twenty of them as for a single one drawn by itself.

const SOFT := 0.7

var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func pill(rect: Rect2, color: Color, radius := -1.0) -> Shapes:
	var round_by := minf(rect.size.x, rect.size.y) / 2 if radius < 0.0 else radius
	var turn := clampi(int(round_by / 2.0), 3, 12)
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	for corner in 4:
		var middle: Vector2 = [rect.end - Vector2.ONE * round_by, Vector2(rect.position.x + round_by, rect.end.y - round_by),
				rect.position + Vector2.ONE * round_by, Vector2(rect.end.x - round_by, rect.position.y + round_by)][corner]
		for i in turn + 1:
			var way := Vector2.from_angle(PI / 2 * (corner + float(i) / turn))
			inner.append(middle + way * (round_by - SOFT))
			outer.append(middle + way * (round_by + SOFT))
	_fill(inner, outer, color)
	return self


func circle(center: Vector2, radius: float, color: Color) -> Shapes:
	return pill(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2), color)


## A star with five points.
func star(center: Vector2, radius: float, color: Color) -> Shapes:
	var first := _points.size()
	_points.append(center)
	_colors.append(color)
	for i in 10:
		var way := Vector2.from_angle(-PI / 2 + i * PI / 5)
		var long := radius * (1.0 if i % 2 == 0 else 0.5)
		_points.append_array([center + way * (long - SOFT), center + way * (long + SOFT)])
		_colors.append_array([color, Color(color, 0.0)])
		var here := first + 1 + i * 2
		var next := first + 1 + (i + 1) % 10 * 2
		_indices.append_array([first, here, next, here, next, here + 1, next, next + 1, here + 1])
	return self


func draw(canvas: CanvasItem) -> void:
	if _indices:
		RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), _indices, _points, _colors)


## The shape itself, and a thin edge around it that fades out.
func _fill(inner: PackedVector2Array, outer: PackedVector2Array, color: Color) -> void:
	var first := _points.size()
	var count := inner.size()
	_points.append_array(inner)
	_points.append_array(outer)
	var clear := Color(color, 0.0)
	for i in count:
		_colors.append(color)
	for i in count:
		_colors.append(clear)
		var next := (i + 1) % count
		if i > 1:
			_indices.append_array([first, first + i - 1, first + i])
		_indices.append_array([first + i, first + next, first + count + i, first + next, first + count + next, first + count + i])
