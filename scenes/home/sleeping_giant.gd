extends TextureRect
## The giant breathing in its chair. Now and then it half opens its eyes, then dozes off again.

signal stirred
signal settled

const FRAMES := 10
const STIR_START := 10

## Seconds for one breath in and out.
@export var breath_time := 4.4
## Shortest and longest wait between stirs, in seconds.
@export var stir_wait := Vector2(11, 18)
## Seconds the giant looks around before it falls asleep again.
@export var stir_hold := 1.8

var stirring := false

var _breath := 0.0
var _next_stir := 0.0


func _ready() -> void:
	_next_stir = randf_range(stir_wait.x, stir_wait.y)


func _process(delta: float) -> void:
	if stirring:
		return
	_next_stir -= delta
	_breath += delta / breath_time
	if _breath >= 1.0:
		_breath -= 1.0
		# Stir only between breaths, where the breathing and stirring pictures match.
		if _next_stir <= 0.0:
			stir()
			return
	_show(0, 1.0 - absf(_breath * 2.0 - 1.0))


## How far the giant has breathed out, from 0 to 1. Zero while it breathes in or stirs.
func breathing_out() -> float:
	return 0.0 if stirring else maxf(0.0, _breath * 2.0 - 1.0)


func stir() -> void:
	if stirring:
		return
	stirring = true
	_breath = 0.0
	stirred.emit()
	var tween := create_tween()
	tween.tween_method(_show_stir, 0.0, 1.0, 0.7)
	tween.tween_interval(stir_hold)
	tween.tween_method(_show_stir, 1.0, 0.0, 1.1)
	tween.tween_callback(_settle)


func _settle() -> void:
	stirring = false
	_next_stir = randf_range(stir_wait.x, stir_wait.y)
	settled.emit()


func _show_stir(amount: float) -> void:
	_show(STIR_START, amount)


func _show(first: int, amount: float) -> void:
	var at := clampf(amount, 0.0, 1.0) * (FRAMES - 1)
	var frame := mini(int(at), FRAMES - 2)
	var shader := material as ShaderMaterial
	shader.set_shader_parameter("frame_a", float(first + frame))
	shader.set_shader_parameter("frame_b", float(first + frame + 1))
	shader.set_shader_parameter("blend", at - frame)
