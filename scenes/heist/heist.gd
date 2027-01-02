class_name Heist
extends Node3D
## One heist in one room: the round from the mouse hole and back.

signal finished(reason: End)

enum End { TIME_UP, LEFT, ALL_CAUGHT, ALL_STOLEN }

const MODELS := HeistFigure.MODELS
## Big loot counts from here, so its carriers don't have to squeeze into the hole.
const HOLE_REACH := 2.3
const CAMERA_AT := Vector3(0, 13.5, 21)
const CAMERA_TO := Vector3(0, 2.6, -2.6)
const HINT_TIME := 14.0
## The last step of _draw_simpler().
const SIMPLEST := 4
const WEB_HEIGHTS: Array[float] = [720.0, 620.0, 540.0, 450.0, 450.0]

var map := HeistFloor.map
var room := HeistFloor.new()
var thieves: Array[HeistThief] = []
var loot: Array[HeistLoot] = []
var giant: HeistGiant
var cage := HeistCage.new()
var noise := 0.0
var score := 0
var time_left := map.difficulty.round_time
## How many of each kind went through the hole.
var stolen := {}
var over := false
## What can't be undone any more, for the goals.
var woken := false
var caught := false
## How long the way out has been held, from 0 to 1.
var leaving := 0.0
## Only when the heist runs on a friend's computer.
var follower: HeistFollower

var _started := false
var _quiet_for := 0.0
var _bump_wait := 0.0
var _step_wait := {}
var _shake := 0.0
var _hints_left := HINT_TIME
var _red := 0.0
var _vase: MeshInstance3D
var _boards: Array[MeshInstance3D] = []
var _shards: Array[Dictionary] = []
## Counts pictures a second, to see if this PC keeps up.
var _watched_time := 0.0
var _watched_frames := 0
var _sight_mesh := ImmediateMesh.new()

@onready var camera: Camera3D = %Camera
@onready var hud: HeistHud = %Hud
@onready var notice: Notice = %Notice
@onready var _hints: HintBar = %Hints
@onready var _pause: HeistPause = %Pause


func _ready() -> void:
	camera.look_at_from_position(CAMERA_AT, CAMERA_TO)
	%Sun.look_at_from_position(Vector3.ZERO, -Vector3(-0.3933, 0.7429, 0.5419))
	_furnish()
	hud.heist = self
	%Sight.mesh = _sight_mesh
	%HandShadow.hide()
	if Players.count() == 0:
		# Started from the editor, without the lobby.
		Players.join(Players.KEYBOARD_SPACE)
	Players.playing = true
	_add_players()
	_add_loot()
	giant = HeistGiant.new()
	giant.woke_up.connect(_on_giant_woke_up)
	giant.spotted.connect(_on_giant_spotted)
	giant.hand_down.connect(_on_hand_down)
	giant.stepped.connect(_on_giant_stepped)
	giant.gave_up.connect(func() -> void: _say("It gives up and goes back to sleep", 2.0))
	giant.got_up.connect(func() -> void: _say("It gets up to search the room. Keep out of its sight!", 2.4))
	giant.peeked.connect(func() -> void: _say("It looks under the table!", 1.8))
	giant.fell_asleep.connect(_on_giant_fell_asleep)
	giant.let_go.connect(_on_giant_let_go)
	add_child(giant)
	Players.controller_lost.connect(_pause.wait_for_controller)
	InputDevice.changed.connect(_refresh_hints)
	_refresh_hints()
	_draw_simpler()
	get_tree().root.size_changed.connect(_draw_simpler)
	Players.friend_left.connect(_on_friend_left)
	Online.changed.connect(_on_room_changed)
	%Snore.play()
	if Online.is_guest():
		follower = HeistFollower.new(self)
		Online.follower = follower
	if not Online.is_on():
		start_here()
	else:
		# Who left while the screen changed.
		for thief in thieves:
			if thief.device == Players.NOBODY and not follower:
				_on_friend_left(thief.place)


## Everyone is in the room: now it begins.
func start_here() -> void:
	_started = true
	var mine := thieves.filter(func(thief: HeistThief) -> bool: return is_mine(thief))
	if mine.is_empty():
		notice.say("You're watching this heist. Join the next one in the lobby", 4.0)
	elif Online.is_on() and mine.size() == 1:
		notice.say("You are P%d! Sneak in, grab the loot and bring it to the mouse hole" % (mine[0].place + 1), 4.0)
	else:
		notice.say("%s! Sneak in, grab the loot and bring it back to the mouse hole" % map.title, 4.0)


## False for friends in other homes, and for who left.
func is_mine(thief: HeistThief) -> bool:
	return thief.device != Players.NOBODY and Online.is_local(thief.device)


## The picture of this room, and the shape of its furniture.
func _furnish() -> void:
	%Room.mesh = load(map.mesh)
	%Room.material_override.set_shader_parameter("picture", load(map.picture))
	for kind in map.kinds():
		stolen[kind] = 0
	cage.at = map.cage
	cage.opened.connect(_on_cage_opened)
	cage.locked_for_good.connect(_on_locked_for_good)
	add_child(cage)


func _exit_tree() -> void:
	Players.playing = false
	if Online.follower == follower:
		Online.follower = null
	get_tree().root.disable_3d = false
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.pictures = 60", true)
	else:
		get_viewport().scaling_3d_scale = 1.0
		get_viewport().msaa_3d = Viewport.MSAA_4X


## Smooth movement matters more than sharp edges, so a slow PC gets a simpler picture.
func _keep_smooth() -> void:
	var delta := get_process_delta_time()
	# A single long frame is something loading, not a slow PC.
	if Settings.simpler >= SIMPLEST or map.difficulty.round_time - time_left < 0.5 or delta > 0.25 or SceneChanger.busy or Online.is_behind:
		return
	_watched_time += delta
	_watched_frames += 1
	if _watched_time < 0.7:
		return
	if _watched_frames / _watched_time < 45.0:
		Settings.simpler += 1
		_draw_simpler()
	_watched_time = 0.0
	_watched_frames = 0


## In the browser the 3D picture is never taller than this. Names, buttons and words stay sharp.
## Only its size changes: other changes would make the PC prepare everything again, and that
## stops the game for a moment.
func _draw_simpler() -> void:
	var view := get_viewport()
	var level := Settings.simpler
	if OS.has_feature("web"):
		view.scaling_3d_scale = clampf(WEB_HEIGHTS[level] / maxi(1, get_tree().root.size.y), 0.3, WarmUp.WEB_SCALE)
		# Too slow even so: an even, lower speed looks better and leaves the PC room to breathe.
		JavaScriptBridge.eval("window.pictures = %d" % (30 if level == SIMPLEST else 60), true)
		return
	view.msaa_3d = Viewport.MSAA_DISABLED if level >= 3 else (Viewport.MSAA_2X if level >= 1 else Viewport.MSAA_4X)
	view.scaling_3d_scale = [1.0, 1.0, 0.75, 0.6, 0.5][level]


func _input(event: InputEvent) -> void:
	HeistInput.watch(event)
	if over or SceneChanger.busy or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START:
		_pause.open(Players.place_of(event.device))
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.keycode == KEY_ESCAPE:
		_pause.open(_keyboard_place())
		get_viewport().set_input_as_handled()


func pause(place: int) -> void:
	_pause.open(place)


func resume() -> void:
	_pause.close()


func _notification(what: int) -> void:
	# In a browser or behind another window nobody can play, so wait.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not over and not Online.is_on() and DisplayServer.get_name() != "headless":
		_pause.open(-1)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if follower:
		if not over:
			Online.send_input()
		follower.tick(delta)
	elif not _started:
		if Online.everyone_here(delta):
			start_here()
	elif not over:
		for thief in thieves:
			thief.read_input()
		tick(delta)
	for thief in thieves:
		thief.show_pose(delta)
	for thing in loot:
		thing.show_place(delta)
	cage.show_place(delta)
	_move_shards(delta)
	_show_warnings(delta)
	_keep_smooth()
	Online.share(self, delta)


## Everything that happens in the round. Tests call this with their own sticks.
func tick(delta: float) -> void:
	time_left = maxf(0.0, time_left - delta)
	for thief in thieves:
		_use_grab(thief, delta)
	for thing in loot:
		if thing.is_big() and not thing.stolen:
			_carry(thing, delta)
	for thief in thieves:
		if thief.state == HeistThief.State.FREE and thief.held_by == null and not (thief.loot and thief.loot.is_big()):
			_walk(thief, delta)
	for thief in thieves:
		if thief.held_by:
			thief.be_held(delta, room)
	for thief in thieves:
		_step_on_board(thief)
	for thing in loot:
		thing.follow_hands()
	_quiet_down(delta)
	giant.tick(delta, thieves, room, noise)
	if giant.captive:
		giant.captive.hang(giant.fist(), giant.facing)
	cage.tick(delta)
	_leave(delta)
	if time_left <= 0.0:
		finish(End.TIME_UP)


# --- Players

func _add_players() -> void:
	var keyboards := range(Players.PLACES).filter(func(place: int) -> bool: return Players.device_at(place) < Players.NOBODY).size()
	var players: Array = Online.cast if Online.is_on() else range(Players.PLACES).filter(Players.has_joined).map(
			func(place: int) -> Array: return [place, Players.thief_at(place)])
	for player: Array in players:
		var place: int = player[0]
		var thief := HeistThief.new()
		thief.place = place
		thief.thief = player[1]
		thief.device = Players.device_at(place)
		thief.alone_on_keyboard = keyboards == 1
		thief.at = map.starts[thieves.size()]
		thief.facing = -PI / 2
		thief.rope_is_free = _rope_is_free
		thieves.append(thief)
		add_child(thief)


func _rope_is_free(rope: int) -> bool:
	return not thieves.any(func(thief: HeistThief) -> bool: return thief.rope == rope)


func _keyboard_place() -> int:
	for thief in thieves:
		if thief.device < 0 and is_mine(thief):
			return thief.place
	return -1


## The controller whose buttons to show when it could be anyone's.
func shown_device() -> int:
	var mine := thieves.filter(is_mine)
	for thief: HeistThief in mine:
		if thief.device >= 0 and thief.state == HeistThief.State.FREE:
			return thief.device
	if mine:
		return mine[0].device
	return InputDevice.last_controller if InputDevice.shows_controller() else Players.KEYBOARD_SPACE


func _walk(thief: HeistThief, delta: float) -> void:
	if thief.freeing:
		thief.speed = 0.0
		thief.velocity = Vector2.ZERO
		return
	thief.device = Players.device_at(thief.place)
	thief.walk(delta, room)
	var loud := thief.loudness()
	if loud > 0.0:
		make_noise(HeistRules.NOISE_RUN * loud * delta, thief.at, thief)
		_step_wait[thief] = _step_wait.get(thief, 0.0) - delta
		if _step_wait[thief] <= 0.0:
			_step_wait[thief] = 0.24
			_ring(thief.at, 40 + 34 * loud, thief.height)
			_play(%StepSound, randf_range(0.9, 1.15))
	if thief.landed:
		make_noise(HeistRules.NOISE_JUMP, thief.at, thief)
		_ring(thief.at, 150)
		_play(%DropSound, 1.35)
	if thief.up or not thief.on_ground():
		return
	if room.touches_vase(thief.at, HeistThief.RADIUS) and thief.velocity.length() > HeistRules.RUN_SPEED * 0.75 and _runs_at_vase(thief.at, thief.velocity):
		break_vase()
	elif thief.bumped and _bump_wait <= 0.0:
		_bump(thief.at, thief)


func _runs_at_vase(from: Vector2, way: Vector2) -> bool:
	return absf(way.angle_to(Vector2(room.vase.x, room.vase.y) - from)) < 0.9


# --- Grabbing: open the cage first, then loot, then a rope, then a friend

func _use_grab(thief: HeistThief, delta: float) -> void:
	thief.freeing = false
	if thief.state != HeistThief.State.FREE:
		if thief.state == HeistThief.State.CAGED and thieves.size() == 1:
			cage.freedom += thief.shake(HeistRules.WIGGLE_STEP)
		return
	if thief.held_by:
		if thief.loot and not thief.grabbing:
			_let_go(thief)
		_shake_off(thief, delta)
		return
	if thief.holding:
		_hold_on(thief, delta)
		return
	if thief.loot:
		if not thief.grabbing:
			_let_go(thief)
		elif not thief.loot.is_big() and thief.height < 0.5 and thief.at.distance_to(HeistFloor.map.hole) < 1.7:
			_steal(thief.loot)
		return
	if not thief.grabbing or not thief.on_ground():
		return
	if can_open_cage(thief):
		thief.freeing = true
		thief.grab_is_new = false
		thief.turn_to((cage.at - thief.at).angle(), delta)
		cage.help(delta)
		return
	if HeistFloor.in_hole(thief.at):
		return
	var best: HeistLoot
	var distance := INF
	for thing in loot:
		if not thing.stolen and thing.place_for(thief) != -1 and thing.at.distance_to(thief.at) - thing.rules().radius < distance:
			distance = thing.at.distance_to(thief.at) - thing.rules().radius
			best = thing
	if best:
		best.take(thief, best.place_for(thief))
		thief.grab_is_new = false
		_play(%PickSound)
		return
	# Nothing to grab here, so maybe a rope.
	var rope := rope_for(thief)
	if rope != -1 and thief.grab_is_new:
		thief.grab_is_new = false
		thief.start_climbing(rope, 1.0)
		_play(%CreakSound, 1.7)
		return
	var friend := friend_for(thief)
	if friend and thief.grab_is_new:
		thief.grab_is_new = false
		thief.hold(friend)
		_play(%PickSound, 0.75)


func can_open_cage(thief: HeistThief) -> bool:
	return thief.state == HeistThief.State.FREE and thief.on_ground() and not thief.up and thief.loot == null \
			and cage.in_reach(thief.at) and not cage.waiting().is_empty()


## The nearest friend this thief could push or hold, or null.
func friend_for(thief: HeistThief) -> HeistThief:
	if not thief.on_ground() or thief.loot or thief.held_by or thief.holding or HeistFloor.in_hole(thief.at):
		return null
	var best: HeistThief
	for friend in thieves:
		if friend == thief or friend.up != thief.up or not friend.can_be_held() or HeistFloor.in_hole(friend.at):
			continue
		var distance := friend.at.distance_to(thief.at)
		if distance < HeistRules.HOLD_REACH and (best == null or distance < best.at.distance_to(thief.at)):
			best = friend
	return best


## Holding a friend: a quick tap pushes them away, holding on takes them along.
func _hold_on(thief: HeistThief, delta: float) -> void:
	var friend := thief.holding
	thief.hold_time += delta
	if not thief.grabbing:
		if thief.hold_time < HeistRules.TAP_TIME:
			thief.push_friend()
			make_noise(HeistRules.NOISE_PUSH, friend.at, friend)
			_ring(friend.at, 90, friend.height)
			_play(%BumpSound, 1.3)
			HeistInput.buzz(friend.device, 0.4, 0.2, 0.15)
		else:
			thief.let_friend_go()
	elif friend.at.distance_to(thief.at) > HeistRules.HOLD_REACH + 0.8 or HeistFloor.in_hole(thief.at):
		# They got stuck behind something.
		thief.let_friend_go()


func _shake_off(thief: HeistThief, delta: float) -> void:
	thief.freedom = maxf(0.0, thief.freedom - HeistRules.BREAK_FADE * delta) + thief.shake(HeistRules.BREAK_STEP)
	if thief.freedom >= 1.0:
		thief.held_by.let_friend_go()
		thief.hold_wait = HeistRules.BREAK_WAIT
		_play(%PickSound, 1.4)


## The free rope this thief could climb from the floor, or -1.
func rope_for(thief: HeistThief) -> int:
	if thief.state != HeistThief.State.FREE or thief.loot or thief.up or not thief.on_ground():
		return -1
	var rope := HeistFloor.rope_at(thief.at, false)
	return rope if rope != -1 and _rope_is_free(rope) else -1


func _let_go(thief: HeistThief) -> void:
	var thing := thief.loot
	var fell := thing.drop(thief)
	if not thing.is_big():
		thing.at = HeistFloor.push_on_table(thing.at, 0.3) if thing.up else room.push_out(thing.at, 0.3)
		make_noise(HeistRules.NOISE_DROP_COIN, thing.at, thief)
	elif fell:
		make_noise(HeistRules.NOISE_DROP, thing.at, thief)
		_ring(thing.at, 190)
		_play(%DropSound)


func _carry(thing: HeistLoot, delta: float) -> void:
	if thing.hands() == 0:
		return
	thing.carry(delta, room)
	if room.touches_vase(thing.at, thing.rules().radius) and thing.velocity.length() > 1.2 and _runs_at_vase(thing.at, thing.velocity):
		break_vase()
	elif thing.bumped and _bump_wait <= 0.0:
		_bump(thing.at)
	if thing.velocity.length() > thing.best_speed() * 0.75:
		make_noise(HeistRules.NOISE_RUSH * delta, thing.at, thing.anyone())
	if thing.is_lifted() and thing.at.distance_to(HeistFloor.map.hole) < HOLE_REACH + thing.rules().radius * 0.5:
		_steal(thing)


func _steal(thing: HeistLoot) -> void:
	var worth: int = thing.rules().value
	score += worth
	stolen[thing.kind] += 1
	thing.go_through_hole()
	_pop("+%d" % worth, HeistFloor.spot(HeistFloor.map.hole, 3.2), Palette.GOLD)
	_pop_score()
	_play(%LootSound, 1.0 if thing.is_big() else 1.25)
	if loot.all(func(other: HeistLoot) -> bool: return other.stolen):
		finish(End.ALL_STOLEN)


# --- Noise

func make_noise(amount: float, where: Vector2, maker: HeistThief = null) -> void:
	giant.hear(where, maker)
	if giant.is_awake():
		return
	noise = minf(1.0, noise + amount * map.difficulty.noise * HeistRules.noise_share(thieves.size()))
	_quiet_for = 0.0
	if noise >= 1.0:
		giant.wake(where)


func _quiet_down(delta: float) -> void:
	_bump_wait -= delta
	_quiet_for += delta
	if not giant.is_awake() and _quiet_for > HeistRules.NOISE_FADE_WAIT:
		noise = maxf(0.0, noise - HeistRules.NOISE_FADE * delta)


func _bump(where: Vector2, maker: HeistThief = null) -> void:
	_bump_wait = 0.7
	make_noise(HeistRules.NOISE_BUMP, where, maker)
	_ring(where, 110)
	_play(%BumpSound, randf_range(0.9, 1.1))


## A loose board creaks once for everyone who steps on it.
func _step_on_board(thief: HeistThief) -> void:
	var board := HeistFloor.board_at(thief.at) if thief.height < 0.1 else -1
	if board != -1 and board != thief.board and thief.state == HeistThief.State.FREE:
		make_noise(HeistRules.NOISE_BOARD, thief.at, thief)
		_ring(thief.at, 130)
		_pop(map.board_word, HeistFloor.spot(thief.at, 2.2), Palette.CREAM)
		_play(%CreakSound, randf_range(0.9, 1.15))
		_tip_board(board, signf(HeistFloor.map.boards[board].x - thief.at.x + 0.01))
		Online.tell(["board", board, signf(HeistFloor.map.boards[board].x - thief.at.x + 0.01)])
	thief.board = board


func _tip_board(board: int, side: float) -> void:
	var tween := create_tween()
	tween.tween_property(_boards[board], "rotation:z", 0.07 * side, 0.07)
	tween.tween_property(_boards[board], "rotation:z", 0.0, 0.25)


func break_vase() -> void:
	room.has_vase = false
	var where := Vector2(room.vase.x, room.vase.y)
	hide_vase()
	_rock(0.25)
	_play(%CrashSound)
	_pop("CRASH!", HeistFloor.spot(where, 2.0), Palette.GOLD)
	_ring(where, 320)
	# Loud, but on its own it only just doesn't wake a deep sleeper.
	if giant.is_awake():
		giant.hear(where)
	else:
		noise = minf(1.0, noise + HeistRules.NOISE_VASE)
		_quiet_for = 0.0
		if noise >= 1.0:
			giant.wake(where)


## The pieces fly off.
func hide_vase() -> void:
	_vase.hide()
	var where := Vector2(room.vase.x, room.vase.y)
	for i in 8:
		var shard := _add_model("shard%d" % i, HeistFloor.spot(where, 0.8))
		var way := Vector2.from_angle(i * TAU / 8 + 0.3) * (2.2 + 0.5 * (i % 3))
		_shards.append({node = shard, speed = Vector3(way.x, 4.4 + i % 4, way.y), age = 0.0})


func _move_shards(delta: float) -> void:
	for shard in _shards:
		var node: MeshInstance3D = shard.node
		shard.age += delta
		if node.position.y > 0.15 or shard.speed.y > 0.0:
			shard.speed.y -= 19.0 * delta
			node.position += shard.speed * delta
			node.position.y = maxf(node.position.y, 0.14)
			node.rotation += Vector3(7, 5, 3) * delta
		elif shard.age > 3.0:
			node.scale = Vector3.ONE * maxf(0.01, 1.0 - (shard.age - 3.0) * 2.0)
			node.visible = shard.age < 3.5
	_shards = _shards.filter(func(shard: Dictionary) -> bool: return shard.age < 3.6)


# --- The giant

func _on_giant_woke_up() -> void:
	noise = 1.0
	woken = true
	%Snore.stop()
	_play(%WakeSound)
	_buzz_all(0.4, 0.5, 0.5)
	_say("The giant is waking up. Hide!", 2.2)
	_refresh_hints()


func _on_giant_spotted(thief: HeistThief) -> void:
	_play(%SpottedSound)
	HeistInput.buzz(thief.device, 0.6, 0.6, 0.3)
	_refresh_hints()


func _on_giant_stepped() -> void:
	_rock(0.07)
	_play(%GiantStepSound, randf_range(0.92, 1.05))
	_buzz_all(0.12, 0.0, 0.12)


func _on_hand_down(where: Vector2) -> void:
	_rock(0.2)
	_play(%SlamSound)
	var caught: HeistThief
	for thief in thieves:
		if thief.state != HeistThief.State.FREE or thief.safe_time > 0.0 or HeistFloor.in_hole(thief.at) or thief.jumping:
			continue
		if (thief.height > HeistFloor.TABLE_TOP * 0.5) != giant.hand_up or (HeistFloor.under_table(thief.at) and not thief.up):
			continue
		var distance := thief.at.distance_to(where)
		if distance < HeistRules.GRAB_RADIUS and (caught == null or distance < caught.at.distance_to(where)):
			caught = thief
	if caught:
		_catch(caught)


func _catch(thief: HeistThief) -> void:
	if thief.loot:
		_let_go(thief)
	thief.be_caught()
	caught = true
	_play(%SpottedSound, 0.7)
	HeistInput.buzz(thief.device, 1.0, 1.0, 0.6)
	var free := thieves.any(func(other: HeistThief) -> bool: return other.state == HeistThief.State.FREE)
	if giant.state == HeistGiant.State.GRABBING:
		giant.take(thief)
	else:
		cage.put_in(thief)
	_refresh_hints()
	if not free and thieves.size() > 1:
		finish(End.ALL_CAUGHT)
	elif thieves.size() > 1:
		_say("P%d is caught, and off to the cage!" % (thief.place + 1), 2.2)
	else:
		_say("Caught! It takes you to the cage", 2.2)


func _on_giant_let_go(thief: HeistThief) -> void:
	cage.put_in(thief)
	_play(%GlassSound, 0.8)
	_ring(cage.at, 170)
	if over:
		return
	if thieves.size() > 1:
		_say("Free P%d from the cage within %d seconds!" % [thief.place + 1, int(map.difficulty.cage_time)], 3.0)
	else:
		_say("Shake the cage open within %d seconds!" % int(map.difficulty.cage_time), 3.0)


func _on_cage_opened(prisoners: Array[HeistThief]) -> void:
	_play(%GlassSound, 1.3)
	_play(%PickSound, 0.8)
	_pop("Free!", HeistFloor.spot(cage.at, 3.6), Palette.GOLD)
	var way := (Vector2.ZERO - cage.at).angle()
	for i in prisoners.size():
		var to := cage.at + Vector2.from_angle(way + (i - (prisoners.size() - 1) / 2.0) * 0.6) * (HeistCage.SIZE + 1.0)
		prisoners[i].hop_out(room.push_out(to, HeistThief.RADIUS))
	_refresh_hints()


func _on_locked_for_good(thief: HeistThief) -> void:
	if over:
		return
	_play(%GlassSound, 0.6)
	if thieves.size() == 1:
		finish(End.ALL_CAUGHT)
	else:
		_say("Too late! P%d stays locked up" % (thief.place + 1), 2.6)


func _on_giant_fell_asleep() -> void:
	noise = 0.0
	_quiet_for = 0.0
	%Snore.play()
	_refresh_hints()


# --- Friends in other homes

## The thief of a friend who left disappears.
func _on_friend_left(place: int) -> void:
	if follower:
		return
	for thief in thieves:
		if thief.place != place or thief.gone:
			continue
		if thief.loot:
			_let_go(thief)
		thief.let_friend_go()
		if thief.held_by:
			thief.held_by.let_friend_go()
		thief.gone = true
		thief.hide()
		thief.device = Players.NOBODY
		if thief == giant.captive:
			giant.captive = null
		thief.hunted = false
		thief.rope = -1
		thief.freeing = false
		thief.stay_locked_up()
		_say("P%d left the room" % (place + 1), 2.2)
	if not over and not thieves.any(func(thief: HeistThief) -> bool: return thief.state == HeistThief.State.FREE):
		finish(End.ALL_CAUGHT)


func _on_room_changed() -> void:
	if Online.is_guest():
		_pause.follow()


## Something that happened in the host's heist.
func happen(event: Array) -> void:
	match event[0]:
		"play":
			_sound(get_node("%" + str(event[1])), event[2])
		"ring":
			hud.ring(event[1], event[2], event[3])
		"pop":
			hud.pop(event[1], event[2], event[3])
		"score":
			hud.pop_score()
		"say":
			notice.say(event[1], event[2])
		"rock":
			_shake = maxf(_shake, event[1])
		"board":
			_tip_board(event[1], event[2])


## A guest sees the giant wake up or fall asleep.
func giant_changed() -> void:
	if giant.is_awake():
		%Snore.stop()
	else:
		%Snore.play()
	_refresh_hints()


# --- The end of the round

func can_leave() -> bool:
	var free := thieves.filter(func(thief: HeistThief) -> bool: return thief.state == HeistThief.State.FREE)
	return not over and not free.is_empty() and free.all(func(thief: HeistThief) -> bool: return HeistFloor.in_hole(thief.at))


func _leave(delta: float) -> void:
	# Still holding the button from bringing in loot doesn't count.
	if can_leave() and thieves.any(func(thief: HeistThief) -> bool: return thief.grabbing and thief.grab_is_new):
		leaving += delta / HeistRules.LEAVE_TIME
		if leaving >= 1.0:
			finish(End.LEFT)
	else:
		leaving = 0.0


func finish(reason: End) -> void:
	if over:
		return
	over = true
	HeistProgress.add(map, goals_done(), score)
	%Snore.stop()
	for thief in thieves:
		thief.stick = Vector2.ZERO
		thief.speed = 0.0
		thief.hunted = false
	_hints.hide()
	notice.say({
		End.TIME_UP: "Time's up!", End.LEFT: "Everyone out!",
		End.ALL_CAUGHT: "The giant caught everyone!" if thieves.size() > 1 else "Locked up!", End.ALL_STOLEN: "You stole everything!",
	}[reason], 1.6)
	finished.emit(reason)
	Online.share_end(self, reason)
	await get_tree().create_timer(1.7, false).timeout
	%Result.open(self, reason)


## The numbers of the goals that are reached.
func goals_done() -> Array[int]:
	var done: Array[int] = []
	for i in map.goals.size():
		if map.goals[i].state(self) == HeistGoal.State.DONE:
			done.append(i)
	return done


func shows_result() -> bool:
	return %Result.visible


func goal_reached(goal: int) -> void:
	_sound(%LootSound, 0.8)
	notice.say("Enough loot! Leave, or take more" if goal == 0 else "Goal reached: %s" % map.goals[goal].words.to_lower(), 2.6)


# --- What you see

func _add_loot() -> void:
	for at in map.coins.slice(0, HeistRules.COINS + HeistRules.COINS_EACH * thieves.size()):
		_add_one(map.small_kind, at)
	for at in map.pairs.slice(0, 2 if thieves.size() < 3 else 3):
		_add_one(map.pair_kind, at)
	_add_one(map.team_kind, map.team)
	_add_one(map.treasure_kind, map.treasure, true)
	for at in map.table_coins:
		_add_one(map.small_kind, at, true)
	for i in map.ropes.size():
		_add_model("rope", HeistFloor.spot(map.ropes[i] + map.rope_ways[i] * 0.48)).rotation.y = (-map.rope_ways[i]).angle()
	for at in map.boards:
		_boards.append(_add_model(map.board_model, HeistFloor.spot(at)))
	_vase = _add_model(map.vase_model, HeistFloor.spot(Vector2(room.vase.x, room.vase.y), 0.05))


func _add_one(kind: String, at: Vector2, up := false) -> void:
	var thing := HeistLoot.new()
	thing.kind = kind
	thing.at = at
	thing.up = up
	thing.players = thieves.size()
	loot.append(thing)
	add_child(thing)


func _add_model(model: String, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = load(MODELS + model + ".res")
	node.lod_bias = HeistFigure.SMALL
	node.material_override = HeistFigure.make_material()
	node.position = at
	add_child(node)
	return node


func _refresh_hints() -> void:
	if not thieves.any(is_mine):
		_hints.hide()
		return
	_hints_left = HINT_TIME
	var device := shown_device()
	var grab := HeistHud.button_for(device)
	if giant.is_awake():
		_hints.hints = [["Stick" if device >= 0 else "Arrows", "Run and hide"]]
		if thieves.size() > 1:
			_hints.hints += [[grab, "Hold at the cage to free a friend"]]
	elif device >= 0:
		_hints.hints = [["Stick", "Push a little to sneak, fully to run"], [grab, "Hold to grab, or climb a rope"]]
	elif Online.alone_on_keyboard():
		_hints.hints = [["WASD", "Run"], ["Shift", "Sneak"], [grab, "Hold to grab, or climb a rope"], ["Esc", "Pause"]]
	else:
		_hints.hints = [["WASD", "P1"], ["Arrows", "P2"], ["Shift", "Sneak"], ["Space / Enter", "Grab, climb, push"]]


func _show_warnings(delta: float) -> void:
	# The hints make place for the floor once everyone has read them, or walks there.
	_hints_left -= delta
	var in_the_way := thieves.any(func(thief: HeistThief) -> bool: return thief.at.y < -4.6)
	_hints.modulate.a = move_toward(_hints.modulate.a, 0.0 if _hints_left <= 0.0 else 0.25 if in_the_way else 1.0, delta * 3.0)
	_shake = move_toward(_shake, 0.0, delta * 0.7)
	var now := Time.get_ticks_msec() * 0.001
	camera.v_offset = _shake * sin(now * 61.0)
	camera.h_offset = _shake * 0.6 * sin(now * 47.0)
	_red = move_toward(_red, 1.0 if giant.is_hunting() else 0.0, delta * 2.0)
	%RedEdge.modulate.a = _red * (0.8 + 0.2 * sin(now * 6.0))
	%RedEdge.visible = _red > 0.0
	var warm := Vector3.ONE.lerp(Vector3(1.12, 0.86, 0.88), _red)
	%Room.material_override.set_shader_parameter("tint", warm)
	_show_sight()
	_show_hand_shadow()


## Paints what the giant can see on the floor.
func _show_sight() -> void:
	_sight_mesh.clear_surfaces()
	if not giant.is_looking() and not giant.is_opening_eyes():
		return
	var hunting := giant.state == HeistGiant.State.HUNTING
	var material: ShaderMaterial = %Sight.material_override
	material.set_shader_parameter("color", Vector3(1.0, 0.25, 0.2) if hunting else Vector3(1.0, 0.8, 0.25))
	material.set_shader_parameter("strength", 0.30 if hunting else 0.5)
	var from := giant.eyes()
	var width := giant.look_width()
	var side := maxf(width, HeistRules.NEAR_WIDTH) if not giant.bent else width
	_sight_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	# A wide short piece beside the long one: that close it notices everyone.
	for piece: Array in [[-side, -width, 8, HeistRules.NEAR_SIGHT], [-width, width, 44, _sight_reach()], [width, side, 8, HeistRules.NEAR_SIGHT]]:
		if piece[0] < piece[1]:
			_add_sight(from, piece[0], piece[1], piece[2], piece[3])
	_sight_mesh.surface_end()
	if not giant.bent:
		_show_sight_on_table(from, width, _sight_reach())


func _sight_reach() -> float:
	return minf(giant.sight(giant.look), 14.0 if giant.state == HeistGiant.State.HUNTING else INF)


func _add_sight(from: Vector2, first: float, end_angle: float, rays: int, reach: float) -> void:
	var last := Vector2.ZERO
	var last_part := 0.0
	var furniture := room.walls(from, giant.bent)
	for i in rays + 1:
		var way := Vector2.from_angle(giant.look + lerpf(first, end_angle, float(i) / rays))
		var part := room.ray_past(furniture, from, from + way * reach)
		var end := from + way * reach * part
		if i > 0:
			for corner: Array in [[from, 0.0, i - 0.5], [last, last_part, i - 1.0], [end, part, i]]:
				_sight_mesh.surface_set_uv(Vector2(corner[1], corner[2] / rays))
				_sight_mesh.surface_add_vertex(HeistFloor.spot(corner[0], 0.08))
		last = end
		last_part = part


## The table top is higher, so the giant sees all of it that lies in front of it.
func _show_sight_on_table(from: Vector2, width: float, reach: float) -> void:
	var cone := PackedVector2Array([from])
	for i in 13:
		cone.append(from + Vector2.from_angle(giant.look + lerpf(-width, width, i / 12.0)) * reach)
	var table := HeistFloor.map.table
	var corners := PackedVector2Array([table.position, Vector2(table.end.x, table.position.y), table.end, Vector2(table.position.x, table.end.y)])
	for piece in Geometry2D.intersect_polygons(cone, corners):
		var points := Geometry2D.triangulate_polygon(piece)
		if points.is_empty():
			continue
		_sight_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in points:
			var way := piece[i] - from
			_sight_mesh.surface_set_uv(Vector2(way.length() / reach, 0.5 + angle_difference(giant.look, way.angle()) / (2.0 * width)))
			_sight_mesh.surface_add_vertex(HeistFloor.spot(piece[i], HeistFloor.TABLE_TOP + 0.06))
		_sight_mesh.surface_end()


func _show_hand_shadow() -> void:
	var part := giant._time / HeistRules.GRAB_TIME
	%HandShadow.visible = giant.state == HeistGiant.State.GRABBING and part < HeistRules.GRAB_HIT + 0.05
	if %HandShadow.visible:
		var near := clampf(part / HeistRules.GRAB_HIT, 0.0, 1.0)
		%HandShadow.position = HeistFloor.spot(giant.hand, 0.1 + (HeistFloor.TABLE_TOP if giant.hand_up else 0.0))
		%HandShadow.rotation.y = giant.facing - PI / 2
		%HandShadow.scale = Vector3.ONE * lerpf(1.5, 1.0, near)
		%HandShadow.material_override.set_shader_parameter("near", near)


func _buzz_all(weak: float, strong: float, seconds: float) -> void:
	for thief in thieves:
		HeistInput.buzz(thief.device, weak, strong, seconds)


# --- What happens here, guests see and hear as well

func _play(player: AudioStreamPlayer, pitch := 1.0) -> void:
	_sound(player, pitch)
	Online.tell(["play", str(player.name), pitch])


func _sound(player: AudioStreamPlayer, pitch := 1.0) -> void:
	player.pitch_scale = pitch
	player.play()


func _ring(where: Vector2, size: float, height := 0.0) -> void:
	hud.ring(where, size, height)
	Online.tell(["ring", where, size, height])


func _pop(words: String, where: Vector3, color: Color) -> void:
	hud.pop(words, where, color)
	Online.tell(["pop", words, where, color])


func _pop_score() -> void:
	hud.pop_score()
	Online.tell(["score"])


func _say(words: String, seconds: float) -> void:
	notice.say(words, seconds)
	Online.tell(["say", words, seconds])


func _rock(amount: float) -> void:
	_shake = maxf(_shake, amount)
	Online.tell(["rock", amount])
