class_name HeistFollower
## Shows a guest the heist that runs on the host's computer.
##
## It shows everything a moment late, so there is always a next picture to move towards.
## The guest's own thieves don't wait for that: they walk at once, and are pulled to where the
## host has them.

## How far behind the newest picture it shows things, in seconds.
const BEHIND := 0.085
## How much of a mistake in the guest's own walking goes away with each picture.
const CORRECT := 0.14
const TOO_FAR := 2.5

var heist: Heist
var started := false

## Tests have a clock and a stick of their own.
var now_for_test := -1.0
var input_for_test := Vector2.INF

var _pictures: Array[Dictionary] = []
var _events: Array = []
var _end: Array = []
## The host's time that is shown now, in seconds.
var _now := 0.0
## Our own clock when the newest picture came.
var _came := 0.0
## For each thief that walks by itself: where it was after each sent input.
var _walked := {}
## For each thief: how far it is shown from where the host has it, which quickly goes to zero.
var _off := {}
var _checked := -1


func _init(shown: Heist) -> void:
	heist = shown


func add(bytes: PackedByteArray) -> void:
	var picture := HeistShare.read(bytes)
	if picture.is_empty() or picture.round != Online.round_now & 0xffff or picture.thieves.size() != heist.thieves.size() \
			or picture.loot.size() != heist.loot.size():
		return
	if _pictures and picture.clock <= _pictures[-1].clock:
		return
	_pictures.append(picture)
	_came = _time()


func add_events(clock: int, events: Array) -> void:
	_events.append([clock * 0.001, events])


func add_end(clock: int, reason: int, bytes: PackedByteArray) -> void:
	add(bytes)
	_end = [clock * 0.001, reason]


func _time() -> float:
	return now_for_test if now_for_test >= 0.0 else Time.get_ticks_msec() * 0.001


func tick(delta: float) -> void:
	if _pictures.is_empty() or heist.over:
		return
	if not started:
		started = true
		_now = _pictures[-1].clock * 0.001 - BEHIND
		_catch_up(_pictures[-1])
		heist.start_here()
	# The pictures come a little unevenly, so the clock only slowly follows them.
	var goal: float = _pictures[-1].clock * 0.001 + minf(_time() - _came, 0.2) - BEHIND
	var behind := goal - _now
	_now = goal if absf(behind) > 0.4 else _now + delta * (1.0 + clampf(behind * 3.0, -0.25, 0.25))
	while _pictures.size() > 2 and _pictures[1].clock * 0.001 <= _now:
		_pictures.pop_front()
	var a := _pictures[0]
	var b := _pictures[1] if _pictures.size() > 1 else a
	if b.clock * 0.001 <= _now:
		a = b
	var long: float = (b.clock - a.clock) * 0.001
	_show(a, b, clampf((_now - a.clock * 0.001) / long, 0.0, 1.0) if long > 0.0 else 0.0, delta)
	while _events and _events[0][0] <= _now:
		for event: Array in _events.pop_front()[1]:
			heist.happen(event)
	if _end and (_end[0] <= _now or behind > 0.4):
		_show(_pictures[-1], _pictures[-1], 0.0, 0.0)
		heist.finish(_end[1])


## Whoever comes in later didn't see what happened before.
func _catch_up(picture: Dictionary) -> void:
	_events.clear()
	for i in heist.loot.size():
		if picture.loot[i].stolen:
			heist.loot[i].stolen = true
			heist.loot[i].hide()
			heist.stolen[heist.loot[i].kind] += 1
	if not picture.has_vase:
		heist.room.has_vase = false
		heist.hide_vase()


func _show(a: Dictionary, b: Dictionary, part: float, delta: float) -> void:
	heist.noise = lerpf(a.noise, b.noise, part)
	heist.score = a.score
	heist.time_left = lerpf(a.time_left, b.time_left, part)
	heist.leaving = lerpf(a.leaving, b.leaving, part)
	heist.woken = a.woken
	heist.caught = a.caught
	if heist.room.has_vase and not a.has_vase:
		heist.room.has_vase = false
		heist.hide_vase()
	for i in heist.loot.size():
		_show_loot(heist.loot[i], a.loot[i], b.loot[i], part)
	for i in heist.thieves.size():
		_show_thief(heist.thieves[i], a.thieves[i], b.thieves[i], part, delta)
	_show_giant(a.giant, b.giant, part, delta)
	var cage := heist.cage
	cage.freedom = lerpf(a.freedom, b.freedom, part)
	cage.prisoners.assign(a.prisoners.map(func(i: int) -> HeistThief: return heist.thieves[i]))
	cage.open_lid(0.1 if a.lid else 0.0)
	for thing in heist.loot:
		thing.follow_hands()


func _show_loot(thing: HeistLoot, a: Dictionary, b: Dictionary, part: float) -> void:
	if a.stolen and not thing.stolen:
		heist.stolen[thing.kind] += 1
		thing.go_through_hole()
	if thing.stolen:
		return
	thing.at = a.at.lerp(b.at, part)
	thing.turn = lerp_angle(a.turn, b.turn, part)
	thing.up = a.up
	for i in thing.carriers.size():
		thing.carriers[i] = _thief(a.carriers[i])


func _thief(i: int) -> HeistThief:
	return heist.thieves[i] if i >= 0 else null


func _show_thief(thief: HeistThief, a: Dictionary, b: Dictionary, part: float, delta: float) -> void:
	thief.device = Players.device_at(thief.place)
	thief.state = a.state
	thief.rope = a.rope
	thief.up = a.up
	thief.jumping = a.jumping
	thief.freeing = a.freeing
	thief.hunted = a.hunted
	thief.holds = a.holds
	thief.loot = heist.loot[a.loot] if a.loot >= 0 else null
	thief.holding = _thief(a.holding)
	thief.held_by = _thief(a.held_by)
	thief.hold_time = a.hold_time
	thief.cage_left = a.cage_left
	thief.freedom = lerpf(a.freedom, b.freedom, part)
	thief.height = lerpf(a.height, b.height, part)
	thief._pushing = a.pushing
	thief._shoved = 0.1 if a.shoved else 0.0
	if a.gone and not thief.gone:
		thief.gone = true
		thief.hide()
	if _walks_itself(thief):
		_walk(thief, delta)
		return
	var was := thief.at
	thief.at = a.at.lerp(b.at, part)
	if _walked.erase(thief):
		_off[thief] = was - thief.at
	if _off.has(thief):
		_off[thief] *= exp(-10.0 * delta)
		thief.at += _off[thief]
		if _off[thief].length() < 0.01 or _off[thief].length() > TOO_FAR:
			_off.erase(thief)
	thief.velocity = Vector2.ZERO
	thief.speed = lerpf(a.speed, b.speed, part)
	thief.facing = lerp_angle(a.facing, b.facing, part)


## Only plain walking on the floor: for everything else the host decides.
func _walks_itself(thief: HeistThief) -> bool:
	if thief.device == Players.NOBODY or not Online.is_local(thief.device):
		return false
	var newest: Dictionary = _pictures[-1].thieves[heist.thieves.find(thief)]
	for picture: Dictionary in [newest, {state = thief.state, up = thief.up, rope = thief.rope, jumping = thief.jumping, height = thief.height,
			freeing = thief.freeing, shoved = thief._shoved > 0.0, held_by = 0 if thief.held_by else -1, holding = 0 if thief.holding else -1,
			pushing = thief._pushing, loot = heist.loot.find(thief.loot)}]:
		if picture.state != HeistThief.State.FREE or picture.up or picture.rope != -1 or picture.jumping or picture.height > 0.05 or picture.freeing \
				or picture.shoved or picture.held_by != -1 or picture.holding != -1 or picture.pushing > 0.0 \
				or (picture.loot != -1 and heist.loot[picture.loot].is_big()):
			return false
	return true


func _walk(thief: HeistThief, delta: float) -> void:
	if not _walked.has(thief):
		_walked[thief] = []
		_off.erase(thief)
	var steps: Array = _walked[thief]
	_correct(thief, steps)
	thief.read_input()
	if input_for_test != Vector2.INF:
		thief.stick = input_for_test
	if delta > 0.0:
		thief.walk(delta, heist.room)
	steps.append([Online.sent, thief.at])


## Compares where the host had this thief with where it was here after the same input.
func _correct(thief: HeistThief, steps: Array) -> void:
	var newest := _pictures[-1]
	if thief.get_meta("checked", -1) == newest.clock:
		return
	thief.set_meta("checked", newest.clock)
	var there: Dictionary = newest.thieves[heist.thieves.find(thief)]
	while steps.size() > 1 and steps[1][0] <= there.heard:
		steps.pop_front()
	if steps.is_empty() or steps[0][0] > there.heard:
		return
	var wrong: Vector2 = there.at - steps[0][1]
	if wrong.length() < TOO_FAR:
		wrong *= CORRECT
	thief.at += wrong
	for walked: Array in steps:
		walked[1] += wrong


func _show_giant(a: Dictionary, b: Dictionary, part: float, delta: float) -> void:
	var giant := heist.giant
	var was_awake := giant.is_awake()
	giant.state = a.state
	giant.at = a.at.lerp(b.at, part)
	giant.facing = lerp_angle(a.facing, b.facing, part)
	giant.look = lerp_angle(a.look, b.look, part)
	giant._time = lerpf(a.time, b.time, part) if a.state == b.state and b.time >= a.time else a.time
	giant._stop_time = a.stop_time
	giant.hunt_left = a.hunt_left
	giant.hand = a.hand.lerp(b.hand, part)
	giant.hand_up = a.hand_up
	giant.bent = a.bent
	giant.target = _thief(a.target)
	giant.stops.clear()
	if a.peeking:
		giant.stops.append(HeistFloor.map.peek)
	giant.show_picture(HeistShare.clip_name(giant, a.clip), lerpf(a.phase, b.phase, part) if a.clip == b.clip else a.phase, a.loops, delta)
	for thief in heist.thieves:
		if thief.state == HeistThief.State.CARRIED:
			thief.hang(giant.fist(), giant.facing)
	if giant.is_awake() != was_awake:
		heist.giant_changed()
