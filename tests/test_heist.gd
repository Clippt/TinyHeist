extends SceneTree
## Plays the heist with pretend players.
## Run: godot --headless --path . -s tests/test_heist.gd

const STEP := 1.0 / 60.0
const TEST_PROGRESS := "user://progress_heist_test.cfg"
const SCENE := "res://scenes/heist/heist.tscn"

var _failures := 0
var _checks := 0
var _heist: Node
var _players: Node


# These use the autoloads, so they can only be loaded once the game runs.
var _giant: GDScript
var _thief: GDScript
var _input: GDScript
var _loot_script: GDScript


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_players = root.get_node("Players")
	_giant = load("res://scripts/heist/heist_giant.gd")
	_thief = load("res://scripts/heist/heist_thief.gd")
	_input = load("res://scripts/heist/heist_input.gd")
	_loot_script = load("res://scripts/heist/heist_loot.gd")
	HeistProgress.path = TEST_PROGRESS
	HeistFloor.map = HeistMap.named("living_room")
	for test: Callable in [
		_test_lobby_opens_heist, _test_controllers, _test_keyboard, _test_walking_and_noise, _test_furniture, _test_hiding,
		_test_coin, _test_watch_needs_two, _test_phone, _test_drop_is_loud, _test_vase, _test_loose_boards, _test_giant_wakes_and_sleeps, _test_search, _test_peek,
		_test_climbing, _test_table_loot, _test_jump_off, _test_caught_on_table,
		_test_hunt_and_escape, _test_sees_who_is_in_front, _test_caught_and_freed, _test_too_late, _test_distract, _test_all_caught,
		_test_push, _test_hold, _test_leaving, _test_bed, _test_other_rooms,
		_test_solo, _test_solo_shakes_free, _test_time_up_and_result, _test_all_stolen, _test_pause, _test_controller_lost,
	]:
		await test.call()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROGRESS))
	print("%d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _test_lobby_opens_heist() -> void:
	change_scene_to_file("res://scenes/lobby/lobby.tscn")
	await scene_changed
	await process_frame
	for button in [JOY_BUTTON_A, JOY_BUTTON_A, JOY_BUTTON_START]:
		await _pad(0, button)
	await create_timer(1.2).timeout
	_check(current_scene.name == "Maps", "the lobby opens the map screen")
	await _pad(0, JOY_BUTTON_A)
	await create_timer(1.2).timeout
	_check(_is_heist(), "and that opens the heist")
	_check(current_scene.thieves.size() == 1, "with the players who joined")


func _test_controllers() -> void:
	await _start([2, 0])
	_push(2, 0.4, 0.0)
	_push(0, 0.0, -1.0)
	await process_frame
	_check(_input.stick(2).is_equal_approx(Vector2(0.4, 0)), "a controller's stick is read")
	_check(_input.stick(0).is_equal_approx(Vector2(0, 1)), "up on the stick is away from the camera")
	_check(_heist.thieves[0].device == 2 and _heist.thieves[1].device == 0, "each controller has its own thief")
	_push(0, 0.05, 0.1)
	await process_frame
	_check(_input.stick(0) == Vector2.ZERO, "a worn stick that doesn't rest at zero does nothing")
	_heist.set_process(true)
	var before = _heist.thieves[0].at.x
	_push(2, 1.0, 0.0)
	await create_timer(0.3).timeout
	_check(_heist.thieves[0].at.x > before + 0.3, "the thief walks where the stick points")
	_push(2, 0.0, 0.0)
	_push(0, 0.0, 0.0)


func _test_keyboard() -> void:
	await _start([-2])
	_key(KEY_D, true)
	await process_frame
	_check(_input.stick(-2, true).is_equal_approx(Vector2.RIGHT), "D runs right")
	_key(KEY_SHIFT, true, KEY_LOCATION_LEFT)
	await process_frame
	_check(is_equal_approx(_input.stick(-2, true).length(), HeistRules.SNEAK_STICK), "Shift sneaks")
	_key(KEY_D, false)
	_key(KEY_RIGHT, true)
	await process_frame
	_check(_input.stick(-2, true).x > 0.5, "arrows work too when alone on the keyboard")
	_check(_input.stick(-2) == Vector2.ZERO and _input.stick(-3).is_equal_approx(Vector2.RIGHT), "with two, arrows belong to the Enter player, and so does the right Shift")
	_key(KEY_RIGHT, false)
	_key(KEY_SHIFT, false, KEY_LOCATION_LEFT)
	_key(KEY_ENTER, true)
	await process_frame
	_check(_input.grab(-3) and not _input.grab(-2), "Enter grabs for the Enter player only")
	_key(KEY_ENTER, false)


func _test_walking_and_noise() -> void:
	await _start([0, 1])
	var thief = _put(0, Vector2(-8, -3))
	thief.stick = Vector2(HeistRules.SNEAK_STICK, 0)
	_play(2.0)
	_check(absf(thief.at.x + 8 - 2 * HeistRules.SNEAK_SPEED) < 0.4, "sneaking goes at its own speed")
	_check(_heist.noise == 0.0, "sneaking makes no noise")
	thief = _put(0, Vector2(-8, -3))
	thief.stick = Vector2(1, 0)
	_play(2.0)
	_check(thief.at.x > 3.5, "running is much faster")
	_check(_heist.noise > 0.05, "running makes noise")
	var loud = _heist.noise
	thief.stick = Vector2.ZERO
	_play(3.0)
	_check(_heist.noise < loud, "it gets quiet again")


func _test_furniture() -> void:
	await _start([0, 1])
	var room = _heist.room
	var fine := true
	for i in 4000:
		var at := Vector2(randf_range(-25, 25), randf_range(-12, 20))
		for j in 4:
			at = room.push_out(at, _thief.RADIUS)
		for box in room.boxes:
			fine = fine and at.distance_to(at.clamp(box.position, box.end)) > _thief.RADIUS - 0.05
		fine = fine and at.y >= HeistFloor.FRONT and (at.y <= HeistFloor.WALL or absf(at.x - HeistFloor.map.hole.x) < HeistFloor.HOLE_WIDTH)
	_check(fine, "nobody can stand in furniture or leave the room")
	var thief = _put(0, Vector2(4, -1.5))
	thief.stick = Vector2(1, -0.1).normalized()
	_play(1.6)
	_check(thief.at.x < 10.8 and _heist.noise > HeistRules.NOISE_BUMP * 0.5, "running into the blocks stops you and makes noise")
	for goal: Vector2 in [Vector2(-13, 10), Vector2(-14, -4), Vector2(1, 11), Vector2(11, -5), Vector2(14.5, 8)]:
		var path = room.path(HeistFloor.map.chair_front, goal)
		_check(not path.is_empty() and path[-1].distance_to(goal) < 2.6, "the giant can get to %s" % goal)


func _test_hiding() -> void:
	await _start([0, 1])
	var room = _heist.room
	var chair := HeistFloor.map.chair_front + Vector2(0, 1.2)
	_check(room.can_see(chair, Vector2(0, -2)), "the giant sees the middle of the rug")
	_check(not room.can_see(chair, Vector2(-4, 7)), "it doesn't see under the table")
	_check(not room.can_see(chair, Vector2(-12.3, -3.3)), "it doesn't see behind the ball")
	_check(not room.can_see(chair, Vector2(12.0, -5.2)), "it doesn't see behind the blocks")
	_check(not room.can_see(chair, Vector2(-13, 14.5)), "it doesn't see into the mouse hole")


func _test_coin() -> void:
	await _start([0, 1])
	var coin = _loot("coin")
	var thief = _put(0, coin.at + Vector2(0.6, 0))
	thief.grabbing = true
	_play(0.1)
	_check(thief.loot == coin, "holding the button picks up a coin")
	thief.stick = Vector2(1, 0)
	_play(0.5)
	_check(coin.at.distance_to(thief.at) < 0.7, "the coin comes along")
	thief.grabbing = false
	thief.stick = Vector2.ZERO
	_play(0.1)
	_check(thief.loot == null and not coin.stolen, "letting go drops it")
	thief.grabbing = true
	_play(0.1)
	_put(0, HeistFloor.map.hole - Vector2(0, 2.5))
	thief.stick = Vector2(0, 1)
	_play(1.0)
	_check(coin.stolen and _heist.score == 10 and _heist.stolen.coin == 1, "at the mouse hole it counts")


func _test_watch_needs_two() -> void:
	await _start([0, 1])
	var watch = _loot("watch")
	var start = watch.at
	var a = _put(0, start - Vector2(1.4, 0))
	a.grabbing = true
	a.stick = Vector2(0, -1)
	_play(1.0)
	_check(a.loot == watch and watch.at.distance_to(start) < 0.05, "one thief can't move a watch")
	var b = _put(1, start + Vector2(1.4, 0))
	b.grabbing = true
	b.stick = Vector2(0, -1)
	_play(1.0)
	_check(watch.is_lifted() and watch.at.y < start.y - 1.5, "two can")
	_check(absf(a.at.distance_to(b.at) - 2.6) < 0.3, "one on each side")
	var here = watch.at
	b.stick = Vector2(0, 1)
	_play(1.0)
	_check(watch.at.distance_to(here) < 0.8, "pulling apart gets nowhere")
	watch.at = HeistFloor.map.hole - Vector2(0, 5)
	a.stick = Vector2(0, 1)
	_play(1.8)
	_check(watch.stolen and _heist.score == 200, "a watch is worth 200")
	_check(a.loot == null and b.loot == null, "both have free hands again")


func _test_phone() -> void:
	await _start([0, 1, 2, 3])
	var phone = _loot("phone")
	_check(phone.needs() == 4, "four players carry the phone with four")
	for i in 4:
		_put(i, phone.at + _loot_script.PLACES.phone[i]).grabbing = true
		_heist.thieves[i].stick = Vector2(-1, 0)
	var start = phone.at
	_play(1.0)
	_check(phone.hands() == 4 and phone.at.x < start.x - 1.5, "all four move it")
	# All the way home, around the table.
	for goal: Vector2 in [Vector2(-10, -1), Vector2(-11.5, 7), Vector2(-13, 13)]:
		for i in 900:
			if phone.stolen or phone.at.distance_to(goal) < 0.4:
				break
			for thief in _heist.thieves:
				thief.stick = (goal - phone.at).normalized()
			_heist.tick(STEP)
	_check(phone.stolen and _heist.score == 500, "it fits through the room to the mouse hole")
	await _start([0, 1, 2])
	_check(_loot("phone").needs() == 3 and _loot("watch").needs() == 2, "with three players, three carry it")


func _test_drop_is_loud() -> void:
	await _start([0, 1])
	var watch = _loot("watch")
	for i in 2:
		_put(i, watch.at + _loot_script.PLACES.watch[i]).grabbing = true
	_play(0.3)
	_check(_heist.noise == 0.0, "lifting is quiet")
	_heist.thieves[0].grabbing = false
	_play(0.05)
	_check(_heist.noise > 0.1, "dropping big loot is loud")


func _test_vase() -> void:
	await _start([0, 1])
	var thief = _put(0, Vector2(1.2, -1))
	thief.stick = Vector2(0, HeistRules.SNEAK_STICK)
	_play(2.5)
	_check(_heist.room.has_vase, "sneaking against the vase is safe")
	thief = _put(0, Vector2(1.2, -1))
	thief.stick = Vector2(0, 1)
	_play(1.2)
	_check(not _heist.room.has_vase and _heist.noise > 0.7, "running into it breaks it, very loudly")


func _test_loose_boards() -> void:
	await _start([0, 1])
	var thief = _put(0, HeistFloor.map.boards[1] - Vector2(0, 2))
	thief.stick = Vector2(0, HeistRules.SNEAK_STICK)
	_play(1.0)
	var loud: float = _heist.noise
	_check(loud > 0.05, "a loose board creaks, even when sneaking")
	thief.stick = Vector2.ZERO
	_play(0.3)
	_check(_heist.noise <= loud, "but only once for each step on it")
	var free := true
	for at in _heist.map.coins + _heist.map.pairs + _heist.map.starts:
		free = free and HeistFloor.board_at(at) == -1 and _heist.room.push_out(at, 0.3).distance_to(at) < 0.01
	_check(free, "nothing starts on a board or inside furniture")


func _test_giant_wakes_and_sleeps() -> void:
	await _start([0, 1])
	_put(0, HeistFloor.map.hole + Vector2(0, 0.5))
	_put(1, HeistFloor.map.hole + Vector2(0, 1.5))
	_heist.make_noise(5.0, Vector2.ZERO)
	_check(_heist.giant.state == _giant.State.WAKING, "a full noise bar wakes the giant")
	_play(HeistRules.WAKE_TIME + 1.0)
	_check(_heist.giant.state == _giant.State.LOOKING, "then it looks around")
	_play(HeistRules.LOOK_TIME + HeistRules.RISE_TIME)
	_check(_heist.giant.state == _giant.State.SEARCHING, "then it gets up to search")
	_check(_heist.giant.stops[0][0] == Vector2.ZERO, "first where the noise came from")
	_check(_wait_for(func() -> bool: return not _heist.giant.is_awake(), 40.0), "it finds nobody in the mouse hole and falls asleep")
	_check(_heist.giant.at.is_equal_approx(HeistFloor.map.chair), "back in its chair")
	_check(_heist.noise == 0.0, "the noise bar starts again from empty")


func _test_search() -> void:
	await _start([0, 1])
	var thief = _put(0, HeistFloor.map.hole + Vector2(0, 0.5))
	_put(1, HeistFloor.map.hole + Vector2(0, 1.5))
	var giant = _heist.giant
	# It really gets to every place it wants to see.
	var reached := true
	for stop: Array in HeistFloor.map.stops + [HeistFloor.map.peek]:
		giant._start_search()
		giant.stops.assign([stop])
		reached = reached and _wait_for(func() -> bool: return giant._stop_time >= 0.0, 16.0) and giant.at.distance_to(stop[0]) < 1.0
		giant._stop_searching()
	_check(reached, "the giant can walk to every place it searches")
	giant._start_search()
	giant.stops.assign([HeistFloor.map.stops[0]])
	_heist.make_noise(0.1, Vector2(6, -4))
	_check(giant.stops[0][0] == Vector2(6, -4), "a noise during the search draws it there")
	_check(_wait_for(func() -> bool: return giant._stop_time >= 0.0, 12.0) and giant.at.distance_to(Vector2(6, -4)) < 4.0, "and it goes to look")
	giant._start_search()
	giant.at = Vector2(0, 0)
	giant.facing = 0.0
	giant.stops.assign([[Vector2(6, -1), Vector2(9, -1)]])
	_put(0, Vector2(6, -1))
	_play(HeistRules.NOTICE_TIME + 0.3)
	_check(giant.target == thief and giant.is_hunting(), "it hunts whoever it meets")


func _test_peek() -> void:
	await _start([0, 1])
	var thief = _put(0, Vector2(-4, 7))
	_put(1, HeistFloor.map.hole + Vector2(0, 1.0))
	var giant = _heist.giant
	giant._start_search()
	giant.at = Vector2(1.2, 3.6)
	giant.stops.assign([[Vector2(-4, 1), Vector2(-4, 7)]])
	_play(3.5)
	_check(not thief.hunted, "under the table you are safe while it walks by")
	giant._start_search()
	giant.stops.assign([HeistFloor.map.peek])
	_check(_wait_for(func() -> bool: return giant.is_peeking(), 12.0) and not thief.hunted, "it stops beside the table")
	_play(HeistRules.PEEK_DOWN * 0.8)
	_check(not giant.is_looking() and not thief.hunted, "bending down gives you a moment to run")
	_play(1.2)
	_check(thief.hunted, "then it sees you under there")


func _test_climbing() -> void:
	await _start([0, 1])
	var foot := HeistFloor.map.ropes[0] - Vector2(0, 0.5)
	var thief = _put(0, foot)
	_check(_heist.rope_for(thief) == 0, "beside a rope you can climb")
	_press(thief)
	_play(0.5)
	_check(thief.rope == 0 and thief.height > 0.5, "the button climbs")
	var friend = _put(1, foot)
	_check(_heist.rope_for(friend) == -1, "one at a time")
	thief.stick = Vector2(0, -1)
	_play(0.2)
	var before: float = thief.height
	_play(0.2)
	_check(thief.height < before, "down on the stick goes back down")
	thief.stick = Vector2(0, HeistRules.SNEAK_STICK)
	_play(1.7)
	_check(thief.up and is_equal_approx(thief.height, HeistFloor.TABLE_TOP), "up on the stick gets to the top")
	_check(_heist.noise == 0.0, "climbing is quiet")
	thief.stick = Vector2.ZERO
	var inside := true
	for i in 2000:
		var at := HeistFloor.push_on_table(HeistFloor.push_on_table(HeistFloor.map.table.get_center() + Vector2(randf_range(-5, 5), randf_range(-4, 4)), 0.42), 0.42)
		inside = inside and HeistFloor.map.table.has_point(at) and not HeistFloor.map.table_box.has_point(at)
	_check(inside, "nobody stands off the table or in the books")
	_put(0, HeistFloor.rope_end(0))
	thief.stick = Vector2(0, -HeistRules.SNEAK_STICK)
	_play(1.8)
	_check(not thief.up and thief.rope == -1 and thief.height == 0.0 and _heist.noise == 0.0, "walking over the edge at the rope climbs down, quietly")


func _test_table_loot() -> void:
	await _start([0, 1])
	var ring = _loot("trophy")
	_check(ring.up, "the trophy lies on the table")
	var thief = _put(0, Vector2(ring.at.x, HeistFloor.map.table.position.y + 1.2))
	thief.grabbing = true
	_play(0.2)
	_check(thief.loot == null, "from under the table you can't reach it")
	thief.grabbing = false
	thief.up = true
	thief.height = HeistFloor.TABLE_TOP
	_put(0, ring.at)
	thief.grabbing = true
	_play(0.2)
	_check(thief.loot == ring, "up there you can take it")
	_put(0, HeistFloor.rope_end(0))
	thief.stick = Vector2(0, -1)
	_play(1.9)
	_check(thief.loot == ring and thief.height == 0.0 and not ring.up, "and climb down with it")
	_put(0, HeistFloor.map.hole - Vector2(0, 2.5))
	thief.stick = Vector2(0, 1)
	_play(1.0)
	_check(ring.stolen and _heist.score == HeistRules.LOOT.trophy.value, "at the mouse hole it counts")
	thief = _on_table(0, Vector2(-1.8, 7.0))
	thief.grabbing = true
	_play(0.1)
	thief.grabbing = false
	_play(0.1)
	var coin = _heist.loot.filter(func(thing) -> bool: return thing.kind == "coin" and thing.up)
	_check(coin.size() == 2, "a coin dropped on the table stays there")


func _test_jump_off() -> void:
	await _start([0, 1])
	var room = _heist.room
	for from: Array in [[Vector2(-2.2, 5.5), Vector2(0, -1)], [Vector2(-7.4, 5.8), Vector2(-1, 0)], [Vector2(-3.6, 9.0), Vector2(0, 1)]]:
		var thief = _on_table(0, from[0])
		thief.stick = from[1] * HeistRules.SNEAK_STICK
		_play(0.15)
		_check(thief.up, "touching the edge doesn't drop you")
		_play(1.2)
		_check(not thief.up and thief.height == 0.0 and not HeistFloor.map.table.has_point(thief.at), "pushing over it jumps off")
		_check(room.push_out(thief.at, _thief.RADIUS).distance_to(thief.at) < 0.05, "to a free place")
		_check(_heist.noise > 0.05, "with a thump")
		_heist.noise = 0.0


func _test_caught_on_table() -> void:
	await _start([0, 1])
	var thief = _on_table(0, Vector2(-3.0, 6.0))
	var friend = _put(1, Vector2(-3.0, 6.5))
	_heist.giant._start_search()
	_heist.giant.stops.assign([[Vector2(0.6, -3.6), Vector2(-3, 6)]])
	_check(_wait_for(func() -> bool: return thief.state == _thief.State.CARRIED, 20.0), "on the table it sees and catches you")
	_check(friend.state == _thief.State.FREE and _heist.giant.hand_up, "but not the friend below")
	_check(_wait_for(func() -> bool: return thief.state == _thief.State.CAGED, 15.0) and not thief.up, "from there it takes you to the cage too")
	# Caught on a rope.
	thief = _put(1, HeistFloor.map.ropes[0])
	thief.up = false
	thief.start_climbing(0, 1.0)
	thief.height = 1.4
	_heist._catch(thief)
	_check(thief.rope == -1, "caught on a rope, you let go of it")


func _test_hunt_and_escape() -> void:
	await _start([0, 1])
	var thief = _put(0, Vector2(2, -3))
	_put(1, Vector2(-4, 7))
	_heist.make_noise(5.0, Vector2.ZERO)
	_play(HeistRules.WAKE_TIME + 2.6)
	_check(_heist.giant.is_hunting() and _heist.giant.target == thief and thief.hunted, "it hunts the thief it sees")
	_put(0, Vector2(-3, 7))
	var waited := 0.0
	while _heist.giant.is_hunting() and waited < 15.0:
		_play(0.1)
		waited += 0.1
	_check(waited < 9.0, "out of sight, it gives up (%.1f s)" % waited)
	_check(not thief.hunted, "nobody is hunted any more")
	_play(14.0)
	_check(not _heist.giant.is_awake() and _heist.giant.at.is_equal_approx(HeistFloor.map.chair), "it goes back to its chair and sleeps")


func _test_sees_who_is_in_front() -> void:
	# Right in front of the chair, a bit to each side, and further away: all are chased as soon as its eyes open.
	for at: Vector2 in [Vector2(8, 1), Vector2(4.5, 0), Vector2(11.4, 0.4), Vector2(6, -5)]:
		await _start([0, 1])
		_put(0, HeistFloor.map.hole + Vector2(0, 1))
		var thief = _put(1, at)
		_heist.make_noise(5.0, Vector2(-9, 0))
		_play(HeistRules.WAKE_TIME + 0.05)
		_check(_heist.giant.target == thief and thief.hunted, "waking up, it chases whoever stands at %s" % at)
	await _start([0, 1])
	_put(0, HeistFloor.map.hole + Vector2(0, 1))
	_put(1, Vector2(-4, 7))
	var giant = _heist.giant
	_heist.make_noise(5.0, Vector2.ZERO)
	_play(HeistRules.WAKE_TIME + 0.1)
	_check(not giant.is_hunting(), "but not someone under the table")
	# On the way: near it or in front of it is enough, whatever it is doing.
	giant._go(_giant.State.GOING_BACK)
	giant.at = Vector2(-2, -1)
	giant.facing = 0.0
	giant.look = 0.0
	var thief = _put(1, Vector2(4, -1))
	_play(0.4)
	_check(giant.target == thief and giant.is_hunting(), "going back to its chair it still sees who is in front")
	giant._forget_target()
	giant._start_search()
	giant.at = Vector2(-2, -1)
	giant.facing = 0.0
	giant.look = 0.0
	giant.stops.assign([[Vector2(6, -1), Vector2(9, -1)]])
	_put(1, Vector2(-1.6, -4.4))
	_play(0.2)
	_check(giant.target == thief, "and it notices someone right beside it")
	giant._forget_target()
	giant._start_search()
	giant.at = Vector2(-2, -1)
	giant.facing = 0.0
	giant.look = 0.0
	giant.stops.assign([[Vector2(6, -1), Vector2(9, -1)]])
	_put(1, Vector2(-9, -1))
	_play(0.5)
	_check(giant.target == null, "but not someone far behind its back")


func _test_caught_and_freed() -> void:
	await _start([0, 1])
	var thief = _put(0, Vector2(2, -3))
	var friend = _put(1, Vector2(-4, 7))
	var giant = _heist.giant
	var cage = _heist.cage
	_heist.make_noise(5.0, Vector2.ZERO)
	_check(_wait_for(func() -> bool: return thief.state == _thief.State.CARRIED, 20.0), "standing still gets you caught")
	_check(giant.captive == thief and not thief.hunted, "the giant takes you in its hand")
	_play(HeistRules.LIFT_TIME)
	_check(thief.height > 2.5 and thief.at.distance_to(giant.at) < 4.5, "and lifts you up")
	thief.stick = Vector2.RIGHT
	_check(_wait_for(func() -> bool: return thief.state == _thief.State.CAGED, 15.0), "it carries you to the cage")
	_play(1.0)
	_check(giant.captive == null and thief.at.distance_to(cage.at) < 1.2 and thief.height < 0.5, "and drops you in")
	var at = thief.at
	_play(0.5)
	_check(thief.at == at, "the cage holds you")
	_check(is_equal_approx(thief.cage_left, cage.time_left()) and thief.cage_left < HeistRules.CAGE_TIME and thief.cage_left > HeistRules.CAGE_TIME - 4.0, "the time to free you runs")
	_check(_wait_for(func() -> bool: return not giant.is_awake(), 25.0), "the giant goes back to sleep")
	_check(thief.cage_left > HeistRules.CAGE_TIME * 0.4, "with time left for a friend (%.0f s)" % thief.cage_left)
	_put(1, cage.at + Vector2(-2.4, 0))
	_check(_heist.can_open_cage(friend), "a friend beside the cage can help")
	friend.grabbing = true
	var left: float = thief.cage_left
	_play(HeistRules.FREE_TIME * 0.5)
	_check(thief.state == _thief.State.CAGED and cage.freedom > 0.3, "opening the lock takes a moment")
	_check(thief.cage_left == left, "and the time stops while someone works on it")
	_play(HeistRules.FREE_TIME * 0.6)
	_check(thief.state == _thief.State.FREE and cage.prisoners.is_empty(), "then the cage opens")
	thief.stick = Vector2.ZERO
	friend.grabbing = false
	_play(1.0)
	_check(thief.on_ground() and thief.height == 0.0 and thief.at.distance_to(cage.at) > HeistCage.SIZE, "and you hop out")
	_check(_heist.room.push_out(thief.at, _thief.RADIUS).distance_to(thief.at) < 0.05, "to a free place")
	# Caught while carrying: the loot stays behind.
	await _start([0, 1])
	thief = _heist.thieves[0]
	var coin = _loot("coin")
	_put(0, coin.at).grabbing = true
	_play(0.1)
	_heist._catch(thief)
	_check(thief.loot == null and not coin.stolen, "you drop your loot when caught")


func _test_too_late() -> void:
	await _start([0, 1, 2])
	for i in 2:
		_heist._catch(_heist.thieves[i])
	_heist.thieves[0].cage_left = 1.0
	_play(1.1)
	_check(_heist.thieves[0].state == _thief.State.OUT and not _heist.over, "after that you are locked up for good")
	_put(2, _heist.cage.at + Vector2(-2.4, 0)).grabbing = true
	_play(HeistRules.FREE_TIME + 0.1)
	_check(_heist.thieves[1].state == _thief.State.FREE and _heist.thieves[0].state == _thief.State.OUT, "a friend can still free the other one")
	_check(not _heist.can_open_cage(_heist.thieves[2]), "but not you")


func _test_push() -> void:
	await _start([0, 1])
	var thief = _put(0, Vector2(-6, -2))
	var friend = _put(1, Vector2(-5, -2))
	_check(_heist.friend_for(thief) == friend, "a friend in reach")
	_press(thief)
	_play(0.1)
	thief.grabbing = false
	_play(0.8)
	_check(friend.at.x > -3.6 and absf(friend.at.y + 2) < 0.1, "a tap pushes them away (%.1f steps)" % (friend.at.x + 5))
	_check(thief.holding == null and friend.held_by == null and friend.speed < 0.1, "and that's all")
	friend.stick = Vector2(0, 1)
	_play(0.3)
	_check(friend.at.y > -1.5, "they can walk again")
	# Off the table.
	thief = _on_table(0, Vector2(-5.0, 6.4))
	friend = _on_table(1, Vector2(-5.9, 6.4))
	_press(thief)
	_play(0.1)
	thief.grabbing = false
	_play(1.2)
	_check(not friend.up and friend.height == 0.0 and thief.up, "on the table a push sends them over the edge")
	# Loot first.
	var coin = _loot("coin")
	_put(0, coin.at)
	thief.up = false
	thief.height = 0.0
	_put(1, coin.at + Vector2(0.9, 0))
	_press(thief)
	_play(0.1)
	_check(thief.loot == coin and thief.holding == null, "loot in reach goes first")


func _test_hold() -> void:
	await _start([0, 1])
	var thief = _put(0, Vector2(-6, -2))
	var friend = _put(1, Vector2(-5, -2))
	_press(thief)
	thief.stick = Vector2(0, -1)
	_play(1.5)
	_check(thief.holding == friend and friend.held_by == thief, "keeping the button down holds them")
	_check(thief.at.y < -4.5 and friend.at.distance_to(thief.at) < 1.2, "and drags them along")
	_check(_heist.noise == 0.0, "quietly")
	thief.stick = Vector2.ZERO
	thief.grabbing = false
	_play(0.1)
	_check(friend.held_by == null, "letting go frees them")
	_put(0, Vector2(-6, -2))
	_put(1, Vector2(-5, -2))
	_press(thief)
	var waited := 0.0
	while waited < 5.0 and (friend.held_by or waited < 0.1):
		friend.stick = Vector2(1 if fmod(waited, 0.4) < 0.2 else -1, 0)
		_heist.tick(STEP)
		waited += STEP
	_check(waited > 0.5 and waited < 2.5, "shaking the stick breaks away (%.1f s)" % waited)
	_check(_heist.friend_for(thief) == null, "and they can't be taken again at once")
	friend.stick = Vector2.ZERO
	_play(HeistRules.BREAK_WAIT)
	_put(0, Vector2(-6, -2))
	_put(1, Vector2(-5, -2))
	_press(thief)
	_play(0.5)
	_heist._catch(friend)
	_check(thief.holding == null and friend.state == _thief.State.CAGED, "the giant takes them out of your arms")


## In the bedroom the giant lies under its blanket, sits up to wake, and lies down again.
func _test_bed() -> void:
	HeistFloor.map = HeistMap.all().filter(func(map) -> bool: return map.bed)[0]
	await _start([0, 1])
	_put(0, HeistFloor.map.hole + Vector2(0, 0.5))
	_put(1, HeistFloor.map.hole + Vector2(0, 1.5))
	var giant = _heist.giant
	_check(giant.figure.clip == "bed_sleep" and giant._blanket.visible, "the giant lies in its bed, under the blanket")
	_check(giant.head().x > giant.position.x + 5.0, "with its head on the pillow")
	_heist.make_noise(9.0, Vector2.ZERO)
	_play(HeistRules.WAKE_TIME + 0.1)
	_check(giant.state == _giant.State.LOOKING and giant.figure.clip == "bed_look" and not giant._blanket.visible, "it throws off the blanket and sits up")
	_check(_wait_for(func() -> bool: return giant.state == _giant.State.LYING_DOWN, 50.0), "after the search it sits down on the bed")
	_check(_wait_for(func() -> bool: return not giant.is_awake(), HeistRules.LIE_DOWN_TIME + 0.2), "and lies down to sleep")
	_play(0.1)
	_check(giant.figure.clip == "bed_sleep" and giant._blanket.visible, "under the blanket again")
	HeistFloor.map = HeistMap.named("living_room")


## Everything has to be in reach in every other room too.
func _test_other_rooms() -> void:
	# The way home for the biggest loot.
	var ways := {
		"Kitchen": [Vector2(-9, -0.4), Vector2(-5, 1), Vector2(-1, 1), Vector2(12.6, 1.5), Vector2(13.2, 7), Vector2(12.5, 13)],
		"Bathroom": [Vector2(-1, 1.6), Vector2(6, 1.2), Vector2(13, 1.2), Vector2(13.2, 7), Vector2(12.8, 13)],
		"Bedroom": [Vector2(-1, 0), Vector2(-5.6, 0.6), Vector2(-5.6, 7), Vector2(-6, 13)],
		"Garden": [Vector2(-2.5, 0), Vector2(-0.5, 5), Vector2(0, 13)],
	}
	for map in HeistMap.all():
		if map.id == "living_room":
			continue
		HeistFloor.map = map
		print("  ", HeistFloor.map.title)
		await _test_room(ways[HeistFloor.map.title])
	HeistFloor.map = HeistMap.named("living_room")


func _test_room(way: Array) -> void:
	await _start([0, 1, 2, 3])
	var map = HeistFloor.map
	var room = _heist.room
	_check(_heist.map == map and _heist.stolen.has(map.team_kind), "the room opens")
	_check(_heist.loot.all(func(thing) -> bool: return thing.kind in map.kinds() and ResourceLoader.exists(HeistFigure.MODELS + thing.kind + ".res")), "with its own loot")
	_check(_heist.giant.figure.mesh == load(HeistFigure.MODELS + map.giant + ".res"), "and the giant dressed for it")
	var giant = _heist.giant
	for i in 4:
		_put(i, map.hole + Vector2(0, 1))
	var free := true
	for at: Vector2 in map.coins + map.pairs + map.starts + [map.team]:
		free = free and HeistFloor.board_at(at) == -1 and room.push_out(at, 0.3).distance_to(at) < 0.01
		free = free and absf(at.x) < HeistFloor.half_width(at.y) - 0.5
	_check(free, "nothing starts on a loose tile, inside furniture or off the screen")
	_check(HeistFloor.push_on_table(map.treasure, 0.3).distance_to(map.treasure) < 0.01, "the treasure lies free on the table")
	var reached := true
	for stop: Array in map.stops + [map.peek]:
		giant.at = map.chair_front
		giant._start_search()
		giant.stops.assign([stop])
		reached = reached and _wait_for(func() -> bool: return giant._stop_time >= 0.0, 16.0) and giant.at.distance_to(stop[0]) < 1.0
		giant._stop_searching()
	_check(reached, "the giant can walk to every place it searches")
	var thief = _put(0, Vector2(-6, -1))
	giant._fall_asleep()
	_heist.noise = 0.0
	_heist.make_noise(9.0, Vector2.ZERO)
	_check(_wait_for(func() -> bool: return thief.state == _thief.State.CARRIED, 20.0), "it catches you")
	_check(_wait_for(func() -> bool: return thief.state == _thief.State.CAGED, 20.0), "and brings you to the cage")
	giant._fall_asleep()
	_put(1, _heist.cage.at + _heist.cage.at.direction_to(map.cage_stand) * 2.4).grabbing = true
	_play(HeistRules.FREE_TIME + 1.0)
	_check(thief.state == _thief.State.FREE and room.push_out(thief.at, _thief.RADIUS).distance_to(thief.at) < 0.05, "a friend can open it")
	_heist.thieves[1].grabbing = false
	giant._forget_target()
	giant._fall_asleep()
	var big = _loot(map.team_kind)
	for i in 4:
		_put(i, big.at + _loot_script.PLACES[map.team_kind][i]).grabbing = true
	for goal: Vector2 in way:
		for i in 900:
			if big.stolen or big.at.distance_to(goal) < 0.5:
				break
			for one in _heist.thieves:
				one.stick = (goal - big.at).normalized()
				one.safe_time = 1.0
			_heist.tick(STEP)
	_check(big.stolen and _heist.stolen[map.team_kind] == 1, "the biggest loot fits through the room to the mouse hole")
	for i in 2:
		thief = _put(0, map.ropes[i])
		thief.up = false
		thief.height = 0.0
		thief.grabbing = false
		_play(0.05)
		_press(thief)
		thief.stick = Vector2(0, 0.6)
		_play(1.6)
		_check(thief.up, "rope %d goes up to the table" % i)
		thief.stick = Vector2.ZERO
		thief.grabbing = false
	thief = _put(0, Vector2(room.vase.x, room.vase.y - 3.5))
	thief.up = false
	thief.height = 0.0
	thief.stick = Vector2(0, 1)
	_play(1.0)
	_check(not room.has_vase, "what breaks there breaks")
	HeistFloor.map = HeistMap.named("living_room")


func _test_distract() -> void:
	await _start([0, 1])
	var a = _put(0, Vector2(2, -3))
	var b = _put(1, Vector2(-4, 7))
	_heist.make_noise(5.0, Vector2.ZERO)
	_check(_wait_for(func() -> bool: return _heist.giant.state == _giant.State.HUNTING, 20.0), "the hunt starts")
	a.safe_time = 0.0
	_play(0.6)
	var giant = _heist.giant
	giant._switch_wait = 0.0
	_put(1, giant.at + Vector2(-3, 0))
	b.stick = Vector2(-1, 0)
	_play(0.4)
	_check(giant.target == b and b.hunted and not a.hunted, "running close to the giant draws it away")


func _test_all_caught() -> void:
	await _start([0, 1])
	_heist._catch(_heist.thieves[0])
	_check(not _heist.over, "one caught is not the end")
	_heist._catch(_heist.thieves[1])
	_check(_heist.over, "everyone caught ends the round")


func _test_leaving() -> void:
	await _start([0, 1])
	var a = _put(0, HeistFloor.map.hole + Vector2(0, 0.5))
	_put(1, HeistFloor.map.hole - Vector2(0, 3))
	_press(a)
	_play(1.5)
	_check(not _heist.over, "nobody leaves while someone is still in the room")
	a.grabbing = false
	_put(1, HeistFloor.map.hole + Vector2(0, 1.5))
	_play(2.0)
	_check(_heist.can_leave() and not _heist.over, "hiding in the hole doesn't end the round")
	_press(a)
	_play(HeistRules.LEAVE_TIME + 0.1)
	_check(_heist.over, "holding the button there does")


func _test_solo() -> void:
	await _start([0])
	var watch = _loot("watch")
	var start = watch.at
	var thief = _put(0, start - Vector2(1.3, 0))
	thief.grabbing = true
	thief.stick = Vector2(-1, 0)
	_play(1.0)
	_check(watch.at.x < start.x - 1.0, "alone you can move a watch")
	_check(watch.at.x > start.x - HeistRules.LOOT.watch.speed, "but slower")
	_check(_loot("phone").needs() == 1, "and the phone")


func _test_solo_shakes_free() -> void:
	await _start([0])
	var thief = _put(0, Vector2(2, -3))
	_heist._catch(thief)
	_check(not _heist.over, "alone, being caught is not the end")
	_play(3.0)
	_check(thief.state == _thief.State.CAGED, "waiting doesn't help")
	var waited := 0.0
	while thief.state == _thief.State.CAGED and waited < 10.0:
		thief.stick = Vector2(1 if fmod(waited, 0.4) < 0.2 else -1, 0)
		_heist.tick(STEP)
		waited += STEP
	_check(waited > 1.5 and waited < 5.5, "shaking left and right does (%.1f s)" % waited)
	_heist._catch(thief)
	thief.stick = Vector2.ZERO
	_play(HeistRules.CAGE_TIME + 0.2)
	_check(_heist.over, "alone, too late means the end")


func _test_time_up_and_result() -> void:
	await _start([0, 1])
	_heist._steal(_loot("watch"))
	_heist.time_left = 0.05
	_play(0.1)
	_check(_heist.over, "the round ends when time is up")
	await create_timer(2.6).timeout
	var result = _heist.get_node("%Result")
	_check(result.visible and _heist.get_node("%Outcome").text == "Time ran out", "the result shows")
	_check(_heist.get_node("%Again").has_focus(), "with Play again selected")
	_check(_heist.get_node("%NextRoom").text == "Next: bedroom", "and the next room below it")
	await _pad(0, JOY_BUTTON_A)
	await create_timer(1.2).timeout
	_check(_is_heist() and current_scene != _heist and current_scene.score == 0, "Play again starts a new round")
	_check(current_scene.thieves.size() == 2, "with the same players")
	current_scene.get_node("%Result")._go_to_next_room.call_deferred()
	current_scene.get_node("%Result")._heist = current_scene
	await create_timer(1.2).timeout
	_check(_is_heist() and current_scene.map.id == "bedroom", "Next opens the bedroom")
	HeistFloor.map = HeistMap.named("living_room")


func _test_all_stolen() -> void:
	await _start([0, 1])
	for thing in _heist.loot:
		_heist._steal(thing)
	_check(_heist.over and _heist.score == 1050 + 10 * _heist.stolen.coin, "stealing everything ends the round")
	await _start([0, 1, 2, 3])
	_check(_heist.loot.size() == 23, "a bigger team finds more loot")


func _test_pause() -> void:
	await _start([0, 1])
	_heist.set_process(true)
	await _pad(1, JOY_BUTTON_START)
	var pause = _heist.get_node("%Pause")
	_check(paused and pause.visible, "Menu pauses")
	_check(_heist.get_node("%By").text == "by P2", "and shows who paused")
	var left = _heist.time_left
	await create_timer(0.2).timeout
	_check(_heist.time_left == left, "the clock stops")
	await _pad(0, JOY_BUTTON_B)
	_check(not paused and not pause.visible, "B goes on")
	await _pad(0, JOY_BUTTON_START)
	await _pad(0, JOY_BUTTON_A)
	_check(not paused, "so does A on Keep playing")
	await _pad(0, JOY_BUTTON_START)
	await _pad(0, JOY_BUTTON_DPAD_DOWN)
	await _pad(0, JOY_BUTTON_DPAD_DOWN)
	await _pad(0, JOY_BUTTON_A)
	await create_timer(1.0).timeout
	_check(current_scene.name == "Home" and not paused, "Quit to title goes home")


func _test_controller_lost() -> void:
	await _start([0, 1])
	_heist.set_process(true)
	_players._on_joy_connection_changed(1, false)
	await process_frame
	_check(paused, "a controller that switches off pauses the heist")
	await _pad(0, JOY_BUTTON_START)
	_check(paused, "and waits")
	_players._on_joy_connection_changed(5, true)
	await process_frame
	_check(_players.device_at(1) == 5, "the next controller takes that place")
	await _pad(0, JOY_BUTTON_START)
	_check(not paused, "then the heist goes on")


# --- Helpers

func _is_heist() -> bool:
	return current_scene != null and current_scene.scene_file_path == SCENE

## Opens a fresh heist that only moves when the test says so.
func _start(devices: Array) -> void:
	paused = false
	_players.playing = false
	_players.clear()
	for device: int in devices:
		_players.join(device)
	change_scene_to_file(SCENE)
	await scene_changed
	_heist = current_scene
	_heist.set_process(false)
	await process_frame


func _play(seconds: float) -> void:
	for i in roundi(seconds / STEP):
		_heist.tick(STEP)


func _wait_for(done: Callable, longest: float) -> bool:
	for i in roundi(longest / STEP):
		if done.call():
			return true
		_heist.tick(STEP)
	return false


func _put(place: int, at: Vector2) -> Node3D:
	var thief = _heist.thieves[place]
	thief.at = at
	thief.stick = Vector2.ZERO
	thief.velocity = Vector2.ZERO
	return thief


func _on_table(place: int, at: Vector2) -> Node3D:
	var thief = _put(place, at)
	thief.rope = -1
	thief.jumping = false
	thief.up = true
	thief.height = HeistFloor.TABLE_TOP
	return thief


func _press(thief: Node3D) -> void:
	thief.grabbing = true
	thief.grab_is_new = true


func _loot(kind: String) -> Node3D:
	for thing in _heist.loot:
		if thing.kind == kind and not thing.stolen:
			return thing
	return null


func _push(device: int, x: float, y: float) -> void:
	for axis in 2:
		var event := InputEventJoypadMotion.new()
		event.device = device
		event.axis = axis as JoyAxis
		event.axis_value = [x, y][axis]
		Input.parse_input_event(event)


func _pad(device: int, button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = device
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await process_frame


func _key(key: Key, pressed: bool, location := KEY_LOCATION_UNSPECIFIED) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.location = location
	event.pressed = pressed
	Input.parse_input_event(event)


func _check(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
	print("%s  %s" % ["ok  " if passed else "FAIL", what])
