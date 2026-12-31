class_name HeistGiant
extends Node3D
## Sleeps, wakes up from noise, gets up to search the room, and hunts whoever it sees.

signal woke_up
signal got_up
signal peeked
signal spotted(thief: HeistThief)
signal hand_down(at: Vector2)
signal stepped
signal gave_up
signal fell_asleep

enum State { ASLEEP, WAKING, LOOKING, RISING, SEARCHING, HUNTING, GRABBING, GOING_BACK, SITTING_DOWN }

## The hand lands this far in front of the giant, and a little to its right.
const HAND := Vector2(4.10, -0.38)
const WALK_CYCLE := 4.54
## Where it goes to search: the place it stands, then what it looks at.
const STOPS: Array[Array] = [
	[Vector2(-8.6, 1.4), Vector2(-11.6, -4.4)],
	[Vector2(8.6, -5.6), Vector2(14.0, -5.2)],
	[Vector2(-10.4, 9.4), Vector2(-14.8, 12.4)],
	[Vector2(0.6, -3.6), Vector2(-4.0, -6.0)],
	[Vector2(14.2, 3.4), Vector2(15.0, 8.6)],
]
## From here it bends down and looks under the table.
const PEEK: Array = [Vector2(-11.2, 7.0), Vector2(-4.4, 7.2)]

var state := State.ASLEEP
var at := HeistFloor.CHAIR
var facing := -PI / 2
## Where it looks, and how wide.
var look := -PI / 2
var hunt_left := 0.0
var target: HeistThief
## Seconds since it last saw anyone.
var unseen := 0.0
## Where the hand is going to land, while it is coming down.
var hand := Vector2.ZERO
## True when the hand comes down on the table instead of the floor.
var hand_up := false
## The places it still wants to look at.
var stops: Array[Array] = []
## True while it stands bent, looking under the table.
var bent := false

var _time := 0.0
var _last_seen := Vector2.ZERO
var _seen_for := {}
var _heard := Vector2.INF
var _heard_wait := 0.0
## The noise that woke it, where it searches first.
var _woken_by := Vector2.INF
var _search_left := 0.0
## How long it has stood at this stop, or less than zero on the way there.
var _stop_time := -1.0
var _path := PackedVector2Array()
var _path_wait := 0.0
var _switch_wait := 0.0
var _slide := Vector2.ZERO

@onready var figure := HeistFigure.new()


func _ready() -> void:
	figure.setup("giant")
	add_child(figure)
	figure.play("sleep")
	_show_pose(0.0, 0.0)


func is_awake() -> bool:
	return state != State.ASLEEP


func is_hunting() -> bool:
	return state in [State.HUNTING, State.GRABBING] or (state == State.RISING and target != null)


## True while it can notice someone.
func is_looking() -> bool:
	return state in [State.LOOKING, State.HUNTING] or (state == State.SEARCHING and (not is_peeking() or bent))


func look_width() -> float:
	return {State.LOOKING: HeistRules.LOOK_WIDTH, State.SEARCHING: HeistRules.SEARCH_WIDTH}.get(state, HeistRules.HUNT_WIDTH)


func is_peeking() -> bool:
	return _stop_time >= 0.0 and not stops.is_empty() and stops[0] == PEEK


func eyes() -> Vector2:
	return HeistFloor.CHAIR_FRONT + Vector2(0, 1.2) if state in [State.WAKING, State.LOOKING] else at


func wake(noise_at := Vector2.INF) -> void:
	if state == State.ASLEEP:
		_go(State.WAKING)
		look = -PI / 2
		_heard = Vector2.INF
		_woken_by = noise_at
		woke_up.emit()


## A noise while it is awake: it looks there, and may chase whoever made it.
func hear(from: Vector2, maker: HeistThief = null) -> void:
	if state == State.LOOKING:
		_heard = from
		_heard_wait = 1.1
		_woken_by = from
	elif state == State.SEARCHING:
		_check_out(from)
	elif state == State.HUNTING and maker and maker != target and _switch_wait <= 0.0 \
			and maker.at.distance_to(at) < HeistRules.DISTRACT_DISTANCE and _can_hunt(maker):
		if target == null or maker.at.distance_to(at) < target.at.distance_to(at) + 2.0:
			_hunt(maker)


## Called after catching someone: look for the others for a moment.
func caught(thief: HeistThief, anyone_left: bool) -> void:
	if target == thief:
		target = null
	unseen = HeistRules.LOSE_TIME * (0.4 if anyone_left else 1.0)


func tick(delta: float, thieves: Array[HeistThief], room: HeistFloor, noise: float) -> void:
	_time += delta
	_switch_wait = maxf(0.0, _switch_wait - delta)
	var walked := 0.0
	match state:
		State.WAKING:
			if _time >= HeistRules.WAKE_TIME:
				_seen_for.clear()
				_go(State.LOOKING)
		State.LOOKING:
			_look_around(delta)
			_notice(delta, thieves, room)
			if state == State.LOOKING and _time >= HeistRules.LOOK_TIME:
				_go(State.RISING)
				got_up.emit()
		State.RISING:
			var up := clampf(_time / HeistRules.RISE_TIME, 0.0, 1.0)
			at = HeistFloor.CHAIR.lerp(HeistFloor.CHAIR_FRONT, smoothstep(0.25, 0.95, up))
			if up >= 1.0:
				unseen = 0.0
				if target:
					_go(State.HUNTING)
				else:
					_start_search()
		State.SEARCHING:
			walked = _search(delta, room)
			_notice(delta, thieves, room)
		State.HUNTING:
			walked = _chase(delta, thieves, room)
		State.GRABBING:
			_grab(delta, room)
		State.GOING_BACK:
			walked = _walk_to(HeistFloor.CHAIR_FRONT, HeistRules.CALM_SPEED, delta, room)
			if at.distance_to(HeistFloor.CHAIR_FRONT) < 0.35:
				at = HeistFloor.CHAIR_FRONT
				facing = rotate_toward(facing, -PI / 2, 4.0 * delta)
				if absf(angle_difference(facing, -PI / 2)) < 0.02:
					_go(State.SITTING_DOWN)
		State.SITTING_DOWN:
			var down := clampf(_time / HeistRules.RISE_TIME, 0.0, 1.0)
			at = HeistFloor.CHAIR_FRONT.lerp(HeistFloor.CHAIR, smoothstep(0.05, 0.75, down))
			if down >= 1.0:
				_fall_asleep()
	if is_hunting():
		hunt_left = maxf(0.0, hunt_left - delta)
	_show_pose(delta, noise, walked)


func _go(new_state: State) -> void:
	state = new_state
	_time = 0.0
	_path.clear()
	_path_wait = 0.0


func _fall_asleep() -> void:
	target = null
	at = HeistFloor.CHAIR
	facing = -PI / 2
	_go(State.ASLEEP)
	fell_asleep.emit()


## First to where the noise came from, then to a few other places.
func _start_search() -> void:
	stops.clear()
	if _woken_by != Vector2.INF:
		stops.append([_woken_by, _woken_by])
	var others := STOPS.duplicate()
	others.shuffle()
	# Under the table is a good place to hide, but not every time.
	if randf() < 0.6:
		others.insert(randi_range(0, 1), PEEK)
	for other: Array in others:
		if stops.size() < HeistRules.SEARCH_STOPS:
			stops.append(other)
	_search_left = HeistRules.SEARCH_TIME
	_stop_time = -1.0
	_go(State.SEARCHING)


## A noise during the search: that is where it goes next.
func _check_out(from: Vector2) -> void:
	if bent:
		return
	if not stops.is_empty() and _stop_time < 0.0 and stops[0][0] == stops[0][1]:
		stops[0] = [from, from]
	else:
		stops.push_front([from, from])
	_stop_time = -1.0
	_path_wait = 0.0


func _stop_searching() -> void:
	stops.clear()
	bent = false
	_stop_time = -1.0


## Walks from stop to stop. Returns how far it walked.
func _search(delta: float, room: HeistFloor) -> float:
	_search_left -= delta
	if stops.is_empty() or (_search_left <= 0.0 and _stop_time < 0.0):
		_stop_searching()
		_go(State.GOING_BACK)
		gave_up.emit()
		return 0.0
	var place: Vector2 = stops[0][0]
	var focus: Vector2 = stops[0][1]
	if _stop_time < 0.0:
		# A noise is checked from a few steps away.
		var near := 3.4 if place == focus else 0.15 if stops[0] == PEEK else 0.6
		var walked := _walk_to(place, HeistRules.SEARCH_SPEED, delta, room) if at.distance_to(place) > near else 0.0
		look = facing + 0.42 * sin(figure.phase * TAU)
		# When it can't get any closer, it looks from there.
		if walked > 0.1 * HeistRules.SEARCH_SPEED * delta:
			return walked
		_stop_time = 0.0
		if stops[0] == PEEK:
			peeked.emit()
	_stop_time += delta
	var length := HeistRules.STOP_TIME
	if is_peeking():
		length = HeistRules.PEEK_TIME
		bent = _stop_time > HeistRules.PEEK_DOWN and _stop_time < length - 0.5
		look = facing
	else:
		look = facing + 0.67 * sin(_stop_time / length * TAU)
	if at.distance_to(focus) > 0.5:
		facing = rotate_toward(facing, (focus - at).angle(), 3.6 * delta)
	if _stop_time >= length:
		stops.pop_front()
		_stop_time = -1.0
		bent = false
		_path_wait = 0.0
	return 0.0


func _look_around(delta: float) -> void:
	_heard_wait -= delta
	var goal := -PI / 2 + HeistRules.LOOK_ANGLE * sin(_time / HeistRules.LOOK_TIME * TAU * 1.25)
	if _heard_wait > 0.0:
		goal = clampf((_heard - eyes()).angle(), -PI / 2 - HeistRules.LOOK_ANGLE, -PI / 2 + HeistRules.LOOK_ANGLE)
	look = rotate_toward(look, goal, 2.4 * delta)


## Someone who stays in sight long enough is noticed.
func _notice(delta: float, thieves: Array[HeistThief], room: HeistFloor) -> void:
	for thief in thieves:
		if _can_hunt(thief) and sees(thief, room):
			_seen_for[thief] = _seen_for.get(thief, 0.0) + delta
			if _seen_for[thief] >= HeistRules.NOTICE_TIME:
				hunt_left = HeistRules.HUNT_TIME
				_hunt(thief)
				if state == State.LOOKING:
					facing = -PI / 2
					_go(State.RISING)
				else:
					_stop_searching()
					_go(State.HUNTING)
				return
		else:
			_seen_for[thief] = maxf(0.0, _seen_for.get(thief, 0.0) - delta * 0.5)


func _can_hunt(thief: HeistThief) -> bool:
	return thief.state == HeistThief.State.FREE and thief.safe_time <= 0.0 and not HeistFloor.in_hole(thief.at)


func sees(thief: HeistThief, room: HeistFloor) -> bool:
	var way := thief.at - eyes()
	if absf(angle_difference(look, way.angle())) > look_width() and not (state == State.HUNTING and way.length() < 3.0):
		return false
	if state == State.SEARCHING and way.length() > HeistRules.SEARCH_SIGHT:
		return false
	return room.can_see(eyes(), thief.at, thief.up, bent)


func _hunt(thief: HeistThief) -> void:
	if target:
		target.hunted = false
	target = thief
	thief.hunted = true
	_last_seen = thief.at
	_switch_wait = 1.5
	unseen = 0.0
	spotted.emit(thief)


func _chase(delta: float, thieves: Array[HeistThief], room: HeistFloor) -> float:
	look = facing
	unseen += delta
	if target and not _can_hunt(target):
		target.hunted = false
		target = null
	if target and sees(target, room):
		unseen = 0.0
		_last_seen = target.at
	else:
		for thief in thieves:
			if thief != target and _can_hunt(thief) and sees(thief, room):
				_hunt(thief)
				break
	if unseen >= HeistRules.LOSE_TIME or hunt_left <= 0.0:
		if target:
			target.hunted = false
		target = null
		_go(State.GOING_BACK)
		gave_up.emit()
		return 0.0
	var way := _last_seen - at
	if target and unseen == 0.0:
		var ahead := absf(angle_difference(facing, way.angle()))
		if way.length() < HAND.x + 0.9 and ahead < 0.45:
			_go(State.GRABBING)
			hand = target.at + target.velocity * 0.15
			hand_up = target.height > HeistFloor.TABLE_TOP * 0.5
			_slide = at
			return 0.0
		if way.length() < 2.4:
			facing = rotate_toward(facing, way.angle(), 3.2 * delta)
			return 0.0
	if way.length() < 1.6:
		# Nobody here. Look left and right.
		facing += sin(_time * 2.2) * 1.6 * delta
		return 0.0
	return _walk_to(_last_seen, HeistRules.HUNT_SPEED, delta, room)


func _grab(delta: float, room: HeistFloor) -> void:
	var before := _time - delta
	var part := _time / HeistRules.GRAB_TIME
	if part < HeistRules.GRAB_AIM and target and target.up == hand_up and room.can_see(at, target.at, target.up):
		hand = hand.move_toward(target.at, HeistRules.GRAB_FOLLOW_SPEED * delta)
	if part < HeistRules.GRAB_HIT:
		# Turn and shuffle so that the hand comes down right on the shadow.
		var turn := (hand - at).angle() - HAND.angle()
		facing = lerp_angle(facing, turn, 1.0 - exp(-9.0 * delta))
		var stand := hand - HAND.rotated((hand - at).angle() - HAND.angle())
		at = at.move_toward(room.push_out(stand, 0.7, true), 5.5 * delta)
	if before < HeistRules.GRAB_HIT * HeistRules.GRAB_TIME and _time >= HeistRules.GRAB_HIT * HeistRules.GRAB_TIME:
		hand_down.emit(hand)
	if part >= 1.0:
		_go(State.HUNTING)


func _walk_to(goal: Vector2, speed: float, delta: float, room: HeistFloor) -> float:
	_path_wait -= delta
	if _path_wait <= 0.0:
		_path = room.path(at, goal)
		_path_wait = 0.25
		# Skip corners it can already walk past, so it doesn't follow the grid's zigzag.
		while _path.size() > 1 and _walks_straight(_path[1], room):
			_path.remove_at(0)
	while not _path.is_empty() and at.distance_to(_path[0]) < 0.3:
		_path.remove_at(0)
	var next := _path[0] if not _path.is_empty() else goal
	var way := next - at
	if way.length() < 0.05:
		return 0.0
	facing = lerp_angle(facing, way.angle(), 1.0 - exp(-6.0 * delta))
	# It has to turn before it can go.
	var go := speed * clampf(cos(angle_difference(facing, way.angle())) * 1.3, 0.15, 1.0)
	var before := at
	at = room.push_out(at + way.normalized() * minf(go * delta, way.length()), 0.9, true)
	return at.distance_to(before)


func _walks_straight(to: Vector2, room: HeistFloor) -> bool:
	var steps := ceili(at.distance_to(to) / 0.5)
	for i in range(1, steps + 1):
		var spot := at.lerp(to, float(i) / steps)
		if spot.distance_to(room.push_out(spot, 0.95, true)) > 0.02:
			return false
	return true


func _show_pose(delta: float, noise: float, walked := 0.0) -> void:
	position = HeistFloor.spot(at)
	rotation.y = facing
	var loops := true
	match state:
		State.ASLEEP:
			if noise >= HeistRules.NOISE_STIR:
				figure.play("stir", 0.4)
				figure.phase += delta * 0.8
			else:
				figure.play("sleep", 0.8)
				figure.phase += delta / 3.2
		State.WAKING:
			figure.play("wake", 0.15)
			figure.phase = _time / (HeistRules.WAKE_TIME * 0.9)
			loops = false
		State.LOOKING:
			figure.play("look", 0.3)
			# Its head turns as far as it looks.
			figure.phase = 0.5 + (look + PI / 2) / HeistRules.LOOK_ANGLE * 0.5
			loops = false
		State.RISING:
			figure.play("rise", 0.15)
			figure.phase = _time / HeistRules.RISE_TIME
			loops = false
		State.SITTING_DOWN:
			figure.play("rise", 0.25)
			figure.phase = 1.0 - _time / HeistRules.RISE_TIME
			loops = false
		State.GRABBING:
			figure.play("grab_table" if hand_up else "grab", 0.15)
			figure.phase = _time / HeistRules.GRAB_TIME
			loops = false
		State.SEARCHING when is_peeking():
			figure.play("peek", 0.2)
			figure.phase = minf(_stop_time, HeistRules.PEEK_TIME - _stop_time) / (HeistRules.PEEK_DOWN * 0.9)
			loops = false
		_:
			if walked > 0.0:
				var before := figure.phase
				if figure.clip not in ["walk", "calm", "prowl"]:
					before = 0.0
					figure.phase = 0.0
				figure.play({State.HUNTING: "walk", State.SEARCHING: "prowl"}.get(state, "calm"), 0.25)
				figure.phase += walked / WALK_CYCLE
				if int(before * 2) != int(figure.phase * 2):
					stepped.emit()
			else:
				figure.play("stand_look", 0.25)
				figure.phase = 0.5 + 0.35 * sin(_stop_time / HeistRules.STOP_TIME * TAU if state == State.SEARCHING else _time * 2.2)
				loops = false
	figure.pose(delta, loops)
