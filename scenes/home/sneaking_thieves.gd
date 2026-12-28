extends Node2D
## The four thieves tiptoe past the giant, and freeze whenever it stirs.

const WALK_FRAMES := 64
const FROZEN_FRAME := 64
const LEFT_EDGE := -160.0
const RIGHT_EDGE := 2080.0

## Pixels per second.
@export var speed := 62.0
## Seconds to stop and strike the frozen pose. Short, because they are startled.
@export var freeze_time := 0.16
## Seconds to relax and get going again.
@export var carry_on_time := 0.5
## Pixels each thief walks in one full cycle of its pictures, in the order of the children.
## These come from the drawings: with any other number the feet slide over the floor.
@export var cycle_lengths := PackedFloat32Array()

var frozen := false

## 0 while walking, 1 while standing completely still.
var _stillness := 0.0
var _walked := 0.0


func _process(delta: float) -> void:
	var time := freeze_time if frozen else carry_on_time
	_stillness = move_toward(_stillness, 1.0 if frozen else 0.0, delta / time)
	var step := speed * delta * (1.0 - smoothstep(0.0, 1.0, _stillness))
	_walked += step
	for i in get_child_count():
		var thief := get_child(i) as Sprite2D
		thief.position.x += step
		if thief.position.x > RIGHT_EDGE:
			thief.position.x -= RIGHT_EDGE - LEFT_EDGE
		_show_pose(thief, i)


func freeze() -> void:
	frozen = true


func carry_on() -> void:
	frozen = false


func _show_pose(thief: Sprite2D, index: int) -> void:
	# Each thief starts at a different point of the walk, so they are not in step.
	var at := fposmod(_walked / cycle_lengths[index] + index * 0.27, 1.0) * WALK_FRAMES
	var frame := int(at) % WALK_FRAMES
	if _stillness > 0.0:
		thief.set_instance_shader_parameter("frame_a", float(frame))
		thief.set_instance_shader_parameter("frame_b", float(FROZEN_FRAME))
		thief.set_instance_shader_parameter("blend", smoothstep(0.0, 1.0, _stillness))
	else:
		thief.set_instance_shader_parameter("frame_a", float(frame))
		thief.set_instance_shader_parameter("frame_b", float((frame + 1) % WALK_FRAMES))
		thief.set_instance_shader_parameter("blend", at - floorf(at))
