class_name GoalList
extends Control
## The goals of a room, each with its star. During and after a heist it shows how they stand,
## and otherwise which ones were ever reached.

const ROW := 1.72

@export var font_size := 38

var map: HeistMap:
	set(value):
		map = value
		queue_redraw()
## Leave empty to show the saved stars.
var heist: Heist:
	set(value):
		heist = value
		map = value.map


func _draw() -> void:
	if map:
		paint(self, map, states_of(heist) if heist else saved_states(map), progress_of(heist) if heist else [], size.x, font_size)


static func states_of(heist_now: Heist) -> Array:
	return heist_now.map.goals.map(func(goal: HeistGoal) -> HeistGoal.State: return goal.state(heist_now))


static func progress_of(heist_now: Heist) -> Array:
	return heist_now.map.goals.map(func(goal: HeistGoal) -> String: return goal.progress(heist_now))


static func saved_states(room: HeistMap) -> Array:
	return range(room.goals.size()).map(func(i: int) -> HeistGoal.State: return HeistGoal.State.DONE if HeistProgress.has_star(room, i) else HeistGoal.State.OPEN)


## How much room the longest line takes, with its star and its numbers.
static func width_of(room: HeistMap, letters: int) -> float:
	var longest := 0.0
	for goal in room.goals:
		var numbers := Paint.text_width("8/8", letters) + letters * 0.6 if goal.kind == HeistGoal.Kind.STEAL and goal.amount > 1 else 0.0
		longest = maxf(longest, Paint.text_width(goal.words, letters) + numbers)
	return longest + letters * 1.6


static func paint(canvas: CanvasItem, room: HeistMap, states: Array, progress: Array, width: float, letters: int) -> void:
	var row := letters * ROW
	var shapes := Shapes.new()
	for i in room.goals.size():
		star(shapes, Vector2(letters * 0.7, row * (i + 0.5)), letters * 0.66, states[i] == HeistGoal.State.DONE)
	shapes.draw(canvas)
	for i in room.goals.size():
		var lost: bool = states[i] == HeistGoal.State.LOST
		var color := Color("8087b8") if lost else Palette.GOLD if states[i] == HeistGoal.State.DONE else Palette.CREAM
		var line := Rect2(letters * 1.6, row * i, width - letters * 1.6, row)
		Paint.text(canvas, line, room.goals[i].words, letters, color, HORIZONTAL_ALIGNMENT_LEFT)
		if lost:
			var middle := line.get_center().y + letters * 0.06
			# Not draw_line: thin lines need their own shader, and preparing that stops the game for a moment.
			Paint.pill(canvas, Rect2(line.position.x, middle - 1.5, Paint.text_width(room.goals[i].words, letters), 3), color, 1)
		if i < progress.size() and progress[i]:
			Paint.text(canvas, line, progress[i], letters, Color("aab2f0"), HORIZONTAL_ALIGNMENT_RIGHT)


static func star(shapes: Shapes, center: Vector2, radius: float, reached: bool) -> void:
	shapes.star(center, radius, Color("a8650e") if reached else Color("7780c4"))
	shapes.star(center + Vector2(0, radius * 0.02), radius * 0.78, Palette.GOLD if reached else Color("232857"))
