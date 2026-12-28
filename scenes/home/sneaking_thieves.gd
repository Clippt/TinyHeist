extends Node2D
## The four thieves tiptoe past the giant, and freeze whenever it stirs.

const WALK_FRAMES := 16
const FROZEN_FRAME := 16
## Pixels walked in one full cycle of the walk, so the feet don't slide.
const CYCLE_LENGTH := 85.0
const LEFT_EDGE := -160.0
const RIGHT_EDGE := 2080.0

## Pixels per second.
@export var speed := 62.0

var frozen := false

var _walked := 0.0


func _process(delta: float) -> void:
	if frozen:
		return
	var step := speed * delta
	_walked += step
	for i in get_child_count():
		var thief := get_child(i) as Sprite2D
		thief.position.x += step
		if thief.position.x > RIGHT_EDGE:
			thief.position.x -= RIGHT_EDGE - LEFT_EDGE
		thief.frame = _walk_frame(i)


func freeze() -> void:
	frozen = true
	for thief: Sprite2D in get_children():
		thief.frame = FROZEN_FRAME


func carry_on() -> void:
	frozen = false


func _walk_frame(index: int) -> int:
	# Each thief starts at a different point of the walk, so they are not in step.
	var cycle := _walked / CYCLE_LENGTH + index * 0.27
	return int(fposmod(cycle, 1.0) * WALK_FRAMES)
