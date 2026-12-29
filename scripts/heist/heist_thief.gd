class_name HeistThief
extends Node3D
## One player's thief: walks, runs, carries, gets caught and gets away.

enum State { FREE, TRAPPED }

const RADIUS := 0.42
## How far one round of each walk takes a thief, so the feet stay with the floor.
const SNEAK_CYCLE := 1.0
const RUN_CYCLE := 2.35
const CARRY_CYCLE := 0.85
## Some are a little bigger than others.
const HEIGHTS: Array[float] = [2.0, 1.95, 1.55, 1.95]

var place := 0
var thief := 0
var device := 0
var alone_on_keyboard := false

var state := State.FREE
var at := Vector2.ZERO
var facing := 0.0
var speed := 0.0
var velocity := Vector2.ZERO
## What the player does right now.
var stick := Vector2.ZERO
var grabbing := false
## True from the moment the button goes down until it has done something.
var grab_is_new := false
var loot: HeistLoot
var hunted := false
## How far a friend, or shaking, has come with taking the glass off. From 0 to 1.
var freedom := 0.0
var freeing: HeistThief
var safe_time := 0.0
var bumped := false
## The loose board it stands on, or -1.
var board := -1

var _wiggle_side := 0
var _mood := ""

@onready var figure := HeistFigure.new()
@onready var glass := MeshInstance3D.new()


func _ready() -> void:
	figure.setup("t%d" % thief)
	figure.dress(thief, place)
	add_child(figure)
	glass.mesh = preload("res://assets/heist/models/glass.res")
	glass.material_override = HeistFigure.make_material(preload("res://shaders/heist_glass.gdshader"))
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.hide()
	add_child(glass)
	figure.play("idle")
	figure.phase = place * 0.3
	show_pose(0.0)


func read_input() -> void:
	stick = HeistInput.stick(device, alone_on_keyboard)
	var pressed := HeistInput.grab(device, alone_on_keyboard)
	if pressed and not grabbing:
		grab_is_new = true
	elif not pressed:
		grab_is_new = false
	grabbing = pressed


func wanted_speed() -> float:
	var push := stick.length()
	if push <= HeistRules.DEAD_ZONE:
		return 0.0
	if push <= HeistRules.SNEAK_STICK + 0.001:
		return HeistRules.SNEAK_SPEED * push / HeistRules.SNEAK_STICK
	var most := HeistRules.COIN_RUN_SPEED if loot else HeistRules.RUN_SPEED
	return lerpf(HeistRules.SNEAK_SPEED, most, clampf(inverse_lerp(HeistRules.SNEAK_STICK, HeistRules.RUN_STICK, push), 0.0, 1.0))


## From 0 when sneaking to 1 at full speed.
func loudness() -> float:
	return clampf(inverse_lerp(HeistRules.SNEAK_SPEED * 1.1, HeistRules.COIN_RUN_SPEED, speed), 0.0, 1.0)


## Walks by itself. A thief who holds big loot is moved by the loot.
func walk(delta: float, room: HeistFloor) -> void:
	safe_time = maxf(0.0, safe_time - delta)
	bumped = false
	var goal := stick.normalized() * wanted_speed()
	velocity = velocity.move_toward(goal, 42.0 * delta)
	var next := at + velocity * delta
	var open := room.push_out(next, RADIUS)
	var blocked := next.distance_to(open)
	# Running into furniture, not just along it.
	bumped = blocked > velocity.length() * delta * 0.72 and velocity.length() > HeistRules.RUN_SPEED * 0.7
	speed = at.distance_to(open) / delta if delta > 0 else 0.0
	at = open
	if velocity.length() > 0.3:
		turn_to(velocity.angle(), delta, 14.0)


func turn_to(angle: float, delta: float, quickness := 14.0) -> void:
	facing = lerp_angle(facing, angle, 1.0 - exp(-quickness * delta))


## Pushing from side to side, or pressing the button, shakes the glass.
func wiggle(delta: float) -> void:
	freedom = maxf(0.0, freedom - HeistRules.WIGGLE_FADE * delta)
	var side := int(signf(stick.x)) if absf(stick.x) > 0.5 else 0
	if (side != 0 and side != _wiggle_side) or grab_is_new:
		freedom += HeistRules.WIGGLE_STEP
		grab_is_new = false
	if side != 0:
		_wiggle_side = side


func trap() -> void:
	state = State.TRAPPED
	velocity = Vector2.ZERO
	speed = 0.0
	freedom = 0.0
	hunted = false
	glass.show()
	glass.position = Vector3(0, 7, 0)
	glass.material_override.set_shader_parameter("shown", 1.0)
	create_tween().tween_property(glass, "position:y", 0.03, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func set_free() -> void:
	state = State.FREE
	freedom = 0.0
	safe_time = HeistRules.SAFE_TIME
	var tween := create_tween().set_parallel()
	tween.tween_property(glass, "position:y", 4.0, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(glass.material_override, "shader_parameter/shown", 0.0, 0.45)
	tween.chain().tween_callback(glass.hide)


## Sets a mood that wins over walking, such as "cheer". Empty goes back to normal.
func show_mood(mood: String) -> void:
	_mood = mood


func show_pose(delta: float) -> void:
	position = HeistFloor.spot(at, 0.05)
	rotation.y = facing
	if _mood != "":
		figure.play(_mood)
		figure.phase += delta * {"cheer": 1.15, "sad": 0.5}.get(_mood, 1.0)
	elif state == State.TRAPPED:
		figure.play("trapped")
		figure.phase += delta * 1.1
		if freedom > 0.0:
			glass.rotation = Vector3(0, 0, sin(Time.get_ticks_msec() * 0.03) * 0.035 * (0.3 + freedom))
	elif freeing:
		figure.play("free")
		figure.phase += delta * 1.6
	elif loot:
		if speed > 0.25:
			figure.play("carry")
			figure.phase += speed * delta / CARRY_CYCLE * (0.6 if speed > 4.0 else 1.0)
		else:
			figure.play("hold")
			figure.phase += delta * 0.5
	elif speed > 0.25:
		if speed > HeistRules.SNEAK_SPEED * 1.25:
			figure.play("panic" if hunted else "run")
			figure.phase += speed * delta / RUN_CYCLE
		else:
			figure.play("sneak")
			figure.phase += speed * delta / SNEAK_CYCLE
	else:
		figure.play("idle", 0.2)
		figure.phase += delta / 2.6
	figure.pose(delta)
