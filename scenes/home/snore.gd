extends Node2D
## Letters that float up from the giant while it breathes out.

const LETTERS := 3
const RISE := Vector2(96, -150)

@export var giant: Node

var _age: Array[float] = []
var _was_out := false


func _process(delta: float) -> void:
	var out: bool = giant.breathing_out() > 0.0
	if out and not _was_out:
		for i in LETTERS:
			_age.append(-0.45 * i)
	_was_out = out
	if giant.stirring:
		_age.clear()
	for i in _age.size():
		_age[i] += delta / 2.4
	_age = _age.filter(func(age: float) -> bool: return age < 1.0)
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.get_project_theme().default_font
	for age in _age:
		if age <= 0.0:
			continue
		var at := RISE * age + Vector2(sin(age * 7.0) * 12.0, 0)
		var letter_size := int(lerpf(30, 74, age))
		var alpha := smoothstep(0.0, 0.15, age) * (1.0 - smoothstep(0.65, 1.0, age))
		draw_string_outline(font, at, "z", HORIZONTAL_ALIGNMENT_LEFT, -1, letter_size, 14, Color(Palette.INK, alpha))
		draw_string(font, at, "z", HORIZONTAL_ALIGNMENT_LEFT, -1, letter_size, Color(Palette.CREAM, alpha))
