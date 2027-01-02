class_name HeistThief
extends Node3D
## One player's thief: walks, runs, carries, gets caught and gets away.

## In the giant's fist, in the cage while friends can still help, and locked up for the rest of the round.
enum State { FREE, CARRIED, CAGED, OUT }

const RADIUS := 0.42
## How far one round of each walk takes a thief, so the feet stay with the floor.
const SNEAK_CYCLE := 1.0
const RUN_CYCLE := 2.35
const CARRY_CYCLE := 0.85
const CLIMB_CYCLE := 1.05
## Some are a little bigger than others.
const HEIGHTS: Array[float] = [2.0, 1.95, 1.55, 1.6, 2.2, 1.65, 1.75]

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
## How far it has shaken off whoever holds it. From 0 to 1.
var freedom := 0.0
## True while it works on the lock of the cage.
var freeing := false
## Seconds left in the cage before it is locked up for good.
var cage_left := 0.0
## The friend in its arms, and since when.
var holding: HeistThief
var hold_time := 0.0
var held_by: HeistThief
## Nobody can take it again for this long.
var hold_wait := 0.0
## How often this player pushed or held someone, so they know how.
var holds := 0
var safe_time := 0.0
var bumped := false
## The loose board it stands on, or -1.
var board := -1
## Above the floor.
var height := 0.0
## True on top of the table.
var up := false
## The rope it hangs on, or -1.
var rope := -1
## True in the air after jumping off the table.
var jumping := false
var landed := false
## True when this player left the room during the heist.
var gone := false

var _climb_way := 1.0
var _edge_time := 0.0
## Time left of flying off after a push.
var _shoved := 0.0
var _pushing := 0.0
var _fall := 0.0
var _cage_spot := Vector2.ZERO
var _jump_start := 0.0
var _jump_arc := 0.0
var _jump_long := 0.0
var _jump_from := Vector2.ZERO
var _jump_to := Vector2.ZERO
var _jump_time := 0.0

## Asks whether nobody else hangs on a rope.
var rope_is_free := func(_rope: int) -> bool: return true

var _wiggle_side := 0
var _mood := ""

@onready var figure := HeistFigure.new()


func _ready() -> void:
	figure.setup("t%d" % thief)
	figure.lod_bias = HeistFigure.SMALL
	figure.dress(thief, place)
	add_child(figure)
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
	if holding:
		return HeistRules.HOLD_SPEED * minf(1.0, push / HeistRules.SNEAK_STICK)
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
	hold_wait = maxf(0.0, hold_wait - delta)
	_pushing = maxf(0.0, _pushing - delta)
	bumped = false
	landed = false
	if rope != -1:
		_climb(delta)
		return
	if jumping:
		_fly(delta)
		return
	if _shoved > 0.0:
		_shoved -= delta
		velocity = velocity.move_toward(Vector2.ZERO, HeistRules.PUSH_SLOWS * delta)
	else:
		velocity = velocity.move_toward(stick.normalized() * wanted_speed(), 42.0 * delta)
	var next := at + velocity * delta
	var open := HeistFloor.push_on_table(next, RADIUS) if up else room.push_out(next, RADIUS)
	var blocked := next.distance_to(open)
	# Running into furniture, not just along it.
	bumped = not up and blocked > velocity.length() * delta * 0.72 and velocity.length() > HeistRules.RUN_SPEED * 0.7
	speed = at.distance_to(open) / delta if delta > 0 else 0.0
	at = open
	if holding:
		turn_to((holding.at - at).angle(), delta)
	elif velocity.length() > 0.3 and _shoved <= 0.0:
		turn_to(velocity.angle(), delta, 14.0)
	if up:
		_mind_the_edge(delta, room)


## Pushing over the edge climbs down where a rope is, and jumps off everywhere else.
func _mind_the_edge(delta: float, room: HeistFloor) -> void:
	var way := HeistFloor.table_edge(at)
	if _shoved > 0.0 and way != Vector2.ZERO and velocity.dot(way) > 1.5:
		_jump_off(way, room)
		return
	if way == Vector2.ZERO or stick.dot(way) < 0.35 or holding:
		_edge_time = 0.0
		return
	var near := HeistFloor.rope_at(at, true)
	if near != -1 and HeistFloor.map.rope_ways[near] == -way:
		if rope_is_free.call(near):
			start_climbing(near, -1.0)
		return
	_edge_time += delta
	if _edge_time >= HeistRules.JUMP_WAIT:
		_jump_off(way, room)


func _jump_off(way: Vector2, room: HeistFloor) -> void:
	_edge_time = 0.0
	_jump(room.push_out(at + way * 1.5, RADIUS), HeistFloor.TABLE_TOP, 1.6, HeistRules.JUMP_TIME)


func _jump(to: Vector2, from_height: float, arc: float, long: float) -> void:
	up = false
	jumping = true
	speed = 0.0
	velocity = Vector2.ZERO
	_shoved = 0.0
	_jump_time = 0.0
	_jump_from = at
	_jump_to = to
	_jump_start = from_height
	_jump_arc = arc
	_jump_long = long


func start_climbing(new_rope: int, way: float) -> void:
	rope = new_rope
	_climb_way = way
	up = false
	velocity = Vector2.ZERO


## Goes on by itself. Up and down on the stick changes the way.
func _climb(delta: float) -> void:
	if absf(stick.y) > 0.4:
		_climb_way = signf(stick.y)
	speed = 0.0
	velocity = Vector2.ZERO
	var inward := HeistFloor.map.rope_ways[rope]
	turn_to(inward.angle(), delta, 16.0)
	height = clampf(height + _climb_way * HeistRules.CLIMB_SPEED * delta, 0.0, HeistFloor.TABLE_TOP)
	# The last bit goes over the edge.
	var over := smoothstep(HeistFloor.TABLE_TOP - 0.75, HeistFloor.TABLE_TOP, height)
	at = at.move_toward(HeistFloor.map.ropes[rope].lerp(HeistFloor.rope_end(rope), over * over), 6.0 * delta)
	if _climb_way > 0.0 and height >= HeistFloor.TABLE_TOP:
		rope = -1
		up = true
	elif _climb_way < 0.0 and height <= 0.0:
		rope = -1


func _fly(delta: float) -> void:
	_jump_time += delta
	var part := minf(1.0, _jump_time / _jump_long)
	at = _jump_from.lerp(_jump_to, part)
	height = maxf(0.0, _jump_start * (1.0 - part * part) + _jump_arc * part * (1.0 - part))
	if part >= 1.0:
		height = 0.0
		jumping = false
		# Hopping out of the cage is quiet.
		landed = _jump_start > 1.0


func on_ground() -> bool:
	return rope == -1 and not jumping


func turn_to(angle: float, delta: float, quickness := 14.0) -> void:
	facing = lerp_angle(facing, angle, 1.0 - exp(-quickness * delta))


## How much shaking the stick from side to side, or pressing the button, adds right now.
func shake(step: float) -> float:
	var side := int(signf(stick.x)) if absf(stick.x) > 0.5 else 0
	var shook := (side != 0 and side != _wiggle_side) or grab_is_new
	if grab_is_new:
		grab_is_new = false
	if side != 0:
		_wiggle_side = side
	return step if shook else 0.0


# --- Pushing and holding

## Free hands and both feet on the ground, so a friend can take hold of it.
func can_be_held() -> bool:
	return state == State.FREE and on_ground() and held_by == null and holding == null and hold_wait <= 0.0 \
			and not freeing and not (loot and loot.is_big())


func hold(friend: HeistThief) -> void:
	holding = friend
	hold_time = 0.0
	holds += 1
	friend.held_by = self
	friend.freedom = 0.0


func let_friend_go() -> void:
	if holding:
		holding.held_by = null
		holding.freedom = 0.0
	holding = null


## Sends the friend flying a few steps.
func push_friend() -> void:
	var friend := holding
	let_friend_go()
	_pushing = 0.35
	friend.be_pushed((friend.at - at).normalized() if friend.at != at else Vector2.from_angle(facing))


func be_pushed(way: Vector2) -> void:
	velocity = way * HeistRules.PUSH_SPEED
	facing = (-way).angle()
	_shoved = HeistRules.PUSH_TIME


## In someone's arms: goes where they go.
func be_held(delta: float, room: HeistFloor) -> void:
	hold_wait = 0.0
	landed = false
	bumped = false
	var away := at - held_by.at
	var goal := held_by.at + (away.normalized() if away.length() > 0.01 else Vector2.from_angle(held_by.facing)) * HeistRules.HOLD_DISTANCE
	var next := at.lerp(goal, 1.0 - exp(-18.0 * delta))
	var open := HeistFloor.push_on_table(next, RADIUS) if up else room.push_out(next, RADIUS)
	speed = at.distance_to(open) / delta if delta > 0 else 0.0
	at = open
	velocity = Vector2.ZERO
	turn_to((held_by.at - at).angle(), delta)


# --- Caught

func be_caught() -> void:
	let_friend_go()
	if held_by:
		held_by.let_friend_go()
	state = State.CARRIED
	rope = -1
	jumping = false
	up = false
	velocity = Vector2.ZERO
	speed = 0.0
	_shoved = 0.0
	freedom = 0.0
	freeing = false
	hunted = false


## Hangs from the giant's fist by its hood.
func hang(from: Vector3, giant_facing: float) -> void:
	at = Vector2(from.x, -from.z)
	height = maxf(0.0, from.y - HEIGHTS[thief] * 0.92)
	facing = giant_facing


func lock_up(where: Vector2) -> void:
	state = State.CAGED
	cage_left = HeistFloor.map.difficulty.cage_time
	facing = -PI / 2
	_cage_spot = where
	_fall = 0.0


func stay_locked_up() -> void:
	state = State.OUT
	cage_left = 0.0


## The cage is open: it hops over the rim.
func hop_out(to: Vector2) -> void:
	state = State.FREE
	freedom = 0.0
	safe_time = HeistRules.SAFE_TIME
	facing = (to - at).angle()
	_jump(to, HeistCage.FLOOR, 11.0, 0.65)


func stay_in_cage(delta: float) -> void:
	at = at.move_toward(_cage_spot, 3.0 * delta)
	_fall += 26.0 * delta
	height = maxf(HeistCage.FLOOR, height - _fall * delta)


## Sets a mood that wins over walking, such as "cheer". Empty goes back to normal.
func show_mood(mood: String) -> void:
	_mood = mood


func show_pose(delta: float) -> void:
	position = HeistFloor.spot(at, 0.05 + height)
	rotation.y = facing
	if _mood != "":
		figure.play(_mood)
		figure.phase += delta * {"cheer": 1.15, "sad": 0.5}.get(_mood, 1.0)
	elif state == State.CARRIED or (state == State.CAGED and height > HeistCage.FLOOR + 0.05):
		figure.play("panic", 0.1)
		figure.phase += delta * 1.7
	elif state == State.CAGED:
		figure.play("trapped")
		figure.phase += delta * 1.1
	elif state == State.OUT:
		figure.play("sad", 0.3)
		figure.phase += delta * 0.4
	elif _shoved > 0.0 or held_by:
		figure.play("stumble", 0.1)
		figure.phase += delta * (2.4 if _shoved > 0.0 else 0.6 + 0.25 * speed + 2.0 * freedom)
	elif _pushing > 0.0:
		if figure.clip != "push":
			figure.play("push", 0.06)
		figure.phase = 1.0 - _pushing / 0.35
		figure.pose(delta, false)
		return
	elif holding and hold_time >= HeistRules.TAP_TIME:
		figure.play("carry" if speed > 0.25 else "hold", 0.1)
		figure.phase += delta * (0.5 if speed <= 0.25 else speed / CARRY_CYCLE)
	elif rope != -1:
		figure.play("climb", 0.12)
		figure.phase = height / CLIMB_CYCLE
	elif jumping:
		figure.play("panic", 0.1)
		figure.phase += delta * 1.5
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
