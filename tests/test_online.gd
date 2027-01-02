extends SceneTree
## Checks online play without a network: the room codes, what guests may ask, and that a guest
## sees the same heist as the host over a slow, uneven connection.
## Run: godot --headless --path . -s tests/test_online.gd

const STEP := 1.0 / 60.0

var _failures := 0
var _checks := 0
var _players: Node
var _online: Node
var _changer: Node
# This uses the autoloads, so it can only be loaded once the game runs.
var _share: GDScript


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_players = root.get_node("Players")
	_online = root.get_node("Online")
	_changer = root.get_node("SceneChanger")
	_share = load("res://scripts/online/heist_share.gd")
	load("res://scripts/heist/heist_progress.gd").path = "user://progress_online_test.cfg"
	_test_codes()
	_test_meeting_server_words()
	_test_numbers()
	await _test_wishes()
	await _test_guest_sees_the_heist()
	await _test_friend_leaves()
	_online.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://progress_online_test.cfg"))
	print("%d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(good: bool, what: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("FAILED: ", what)


func _test_codes() -> void:
	var code := RoomCode.make()
	_check(code.letters.length() == 5 and RoomCode.clean(code.letters) == code.letters, "a code has five letters")
	_check(RoomCode.clean(" k-r t1aBmzz") == "KRTBM", "typing a code is forgiving")
	var same := RoomCode.of(code.letters.to_lower())
	_check(same.address == code.address, "the same letters lead to the same room")
	var locked := code.lock({kind = "hello", words = "größer"})
	_check(same.unlock(locked).get("words") == "größer", "a friend can read what is posted")
	_check(RoomCode.of("BBBBB").unlock(locked).is_empty() or code.letters == "BBBBB", "others can't")
	_check(locked.get_string_from_ascii().find("hello") == -1, "it is not readable on the server")
	locked[20] ^= 1
	_check(same.unlock(locked).is_empty(), "changed messages are thrown away")
	_check(same.unlock(PackedByteArray([1, 2, 3])).is_empty(), "nonsense is thrown away")


func _test_meeting_server_words() -> void:
	var line := RoomPost.Line.new()
	var got := []
	line.heard = func(bytes: PackedByteArray) -> void: got.append(bytes.get_string_from_utf8())
	var body := RoomPost.Line._text("topic") + "x".repeat(200).to_utf8_buffer()
	var packet := PackedByteArray([0x30, (body.size() & 127) | 128, body.size() >> 7]) + body
	# In pieces, and two at once.
	line._got = packet.slice(0, 50)
	line._read()
	_check(got.is_empty(), "half a message waits for the rest")
	line._got.append_array(packet.slice(50) + packet)
	line._read()
	_check(got == ["x".repeat(200), "x".repeat(200)] and line._got.is_empty(), "messages are read one by one")


func _test_numbers() -> void:
	_online._me = 2
	for device in [-3, -2, -1, 0, 3]:
		_check(_online.from_wire(_online.to_wire(device)) == device, "my own controller %d keeps its number" % device)
	_check(_online.from_wire(1010) == 1010, "the host's controller is a friend's")
	_online._me = 1
	_check(_online.from_wire(1010) == 0 and _online.to_wire(2008) == 2008, "the host sees it the other way round")


# --- A guest in this same game: its link only writes down what is sent

class PretendLink extends OnlineLink:
	var sent: Array = []
	func is_open() -> bool: return true
	func is_lost() -> bool: return false
	func poll(_delta: float) -> void: pass
	func close() -> void: pass
	func send(bytes: PackedByteArray, sure: bool) -> void: sent.append([bytes, sure])


func _host_room() -> PretendLink:
	_players.clear()
	_online.role = _online.Role.HOST
	_online._me = 1
	_online.round_now = 1
	_online._screen = _online.LOBBY
	_online.code = RoomCode.of("KRTBM")
	var link := PretendLink.new()
	link.machine = 2
	_online._links.assign([link])
	return link


func _ask(link: OnlineLink, what: Array) -> void:
	_online._on_heard(link, var_to_bytes(what), true)


func _test_wishes() -> void:
	change_scene_to_file("res://scenes/lobby/lobby.tscn")
	await scene_changed
	var link := _host_room()
	_players.join(0)
	_ask(link, ["join", 1, 2008, 0])
	_check(_players.device_at(1) == 2008, "a guest can join")
	_ask(link, ["join", 1, 3008, 0])
	_ask(link, ["join", 1, 0, 0])
	_check(_players.count() == 2, "but not for someone else")
	_ask(link, ["ready", 1, 1, 1])
	_check(_players.is_ready_at(1), "a guest gets ready")
	_ask(link, ["ready", 1, 0, 1])
	_ask(link, ["leave", 1, 0, 0])
	_check(not _players.is_ready_at(0) and _players.has_joined(0), "a guest can't decide for the host's players")
	_ask(link, ["go", 1, _online.MAPS, 0])
	_check(not _changer.busy, "nobody goes on before everyone is ready")
	for nonsense: Variant in [[], ["go"], ["thief", 1, 99, 1], ["leave", 1, -5, 0], ["join", "x", {}, []], [7], "hm", ["here"]]:
		_online._on_heard(link, var_to_bytes(nonsense), true)
	_online._on_heard(link, PackedByteArray([9, 9]), false)
	_check(_players.count() == 2, "nonsense changes nothing")
	_ask(link, ["go", 0, _online.MAPS, 0])
	_players.set_ready(0, true)
	_check(not _changer.busy, "a wish for an earlier screen is too late")
	_ask(link, ["go", 1, _online.MAPS, 0])
	_check(_changer.busy and _online.round_now == 2, "a guest can go on when everyone is ready")
	await create_timer(0.9).timeout
	_check(current_scene.name == "Maps", "and the map screen opens")
	_ask(link, ["map", 2, 4, 0])
	_check(HeistFloor.map == HeistMap.all()[4], "a guest can choose the map")
	_ask(link, ["pause", 2, 1, 0])
	_check(not paused, "there is nothing to pause here")


## The host's heist in the tree, and the guest's in a window of its own.
func _open_heists(map: String) -> Array:
	HeistFloor.map = HeistMap.named(map)
	_online.cast = [[0, 2], [1, 5]]
	_online.round_now = 7
	_players.take(PackedInt32Array([0, 2010, -1, -1]), PackedInt32Array([2, 5, 2, 3]), PackedByteArray([0, 0, 0, 0]))
	var scene: PackedScene = load("res://scenes/heist/heist.tscn")
	var both := []
	for i in 2:
		_online.role = [_online.Role.HOST, _online.Role.GUEST][i]
		var heist: Node = scene.instantiate()
		var window := SubViewport.new()
		root.add_child(window)
		window.add_child(heist)
		heist.set_process(false)
		both.append(heist)
	_online.role = _online.Role.HOST
	return both


func _test_guest_sees_the_heist() -> void:
	# The host's Players would forget the friend while the screen changes.
	change_scene_to_node(Node.new())
	await scene_changed
	_online.role = _online.Role.HOST
	_online.round_now = 7
	var both := _open_heists("living_room")
	var host: Node = both[0]
	var guest: Node = both[1]
	_check(guest.follower != null and host.follower == null, "only the guest follows")
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var clock := 0.0
	var on_the_way: Array = []
	var biggest_jump := 0.0
	var own_wrong := 0.0
	var late := 0.0
	var was := Vector2.INF
	var largest := 0
	_online._links[0].sent.clear()
	# Pictures and buttons take 60 to 90 thousandths of a second, and one in twenty gets lost.
	for i in 900:
		clock += STEP
		var friend: HeistThief = host.thieves[1]
		var push := Vector2.from_angle(i / 120.0 * 1.3) if i < 700 else Vector2.ZERO
		if i % 240 > 150:
			push *= 0.4
		on_the_way.append(["buttons", clock + random.randf_range(0.06, 0.09), push, i + 1, random.randf() < 0.05])
		for thing: Array in on_the_way.duplicate():
			if thing[1] > clock:
				continue
			on_the_way.erase(thing)
			if thing[0] == "buttons":
				if not thing[4]:
					_online._inputs[2010] = {stick = thing[2], grab = false, presses = 0, seen = 0, at = Time.get_ticks_msec(), number = thing[3]}
			elif not thing[3]:
				guest.follower.add(thing[2])
				guest.follower._came = clock
		if i == 300:
			host.break_vase()
			host.noise = 0.1
		if i == 420:
			host.giant.wake(friend.at)
		host.thieves[0].stick = Vector2(0.4, 0.1)
		friend.stick = _online.stick_of(2010)
		host.tick(STEP)
		if i % 2 == 0:
			var bytes: PackedByteArray = _share.pack(host, 7, int(clock * 1000))
			largest = maxi(largest, bytes.size())
			on_the_way.append(["picture", clock + random.randf_range(0.06, 0.09), bytes, random.randf() < 0.05])
		# The guest's own controller, and its own clock.
		_players._devices = PackedInt32Array([1010, 1, -1, -1])
		guest.follower.now_for_test = clock
		_online.sent = i + 1
		guest.follower.input_for_test = push
		guest.follower.tick(STEP)
		_players._devices = PackedInt32Array([0, 2010, -1, -1])
		var mine: HeistThief = guest.thieves[1]
		if i > 60 and mine.state == HeistThief.State.FREE and friend.state == HeistThief.State.FREE:
			biggest_jump = maxf(biggest_jump, mine.at.distance_to(was))
			own_wrong = maxf(own_wrong, mine.at.distance_to(friend.at))
		if i > 60 and guest.thieves[0].state == HeistThief.State.FREE and host.thieves[0].state == HeistThief.State.FREE:
			var off: float = guest.thieves[0].at.distance_to(host.thieves[0].at)
			late = maxf(late, off)
		was = mine.at
	print("biggest step %.2f, own thief off by %.2f, friend off by %.2f, %d bytes" % [biggest_jump, own_wrong, late, largest])
	_check(largest < 1100, "a picture fits in one packet")
	_check(biggest_jump < HeistRules.RUN_SPEED * STEP * 2.0, "the guest's own thief never jumps")
	_check(own_wrong < 2.2, "it stays near where the host has it")
	_check(late < 1.2, "friends are shown only a moment late")
	_check(guest.woken and not guest.room.has_vase, "the guest knows what happened")
	_check(absf(guest.time_left - host.time_left) < 0.5, "both clocks show the same")
	# The goal list comes from the same numbers.
	_check(guest.giant.is_awake() == host.giant.is_awake(), "the giant does the same")
	# Loot through the hole, and the end.
	var coin: HeistLoot = host.loot[0]
	host._steal(coin)
	_players._devices = PackedInt32Array([1010, 1, -1, -1])
	for i in 30:
		clock += STEP
		guest.follower.now_for_test = clock
		guest.follower.add(_share.pack(host, 7, int(clock * 1000)))
		guest.follower.tick(STEP)
	_check(guest.score == host.score and guest.loot[0].stolen and guest.stolen == host.stolen, "stolen loot is gone for the guest as well")
	guest.follower.add_end(int(clock * 1000) + 10, 1, _share.pack(host, 7, int(clock * 1000) + 10))
	for i in 30:
		clock += STEP
		guest.follower.now_for_test = clock
		guest.follower.tick(STEP)
	_check(guest.over, "the heist ends for the guest")
	_players._devices = PackedInt32Array([0, 2010, -1, -1])
	for heist: Node in both:
		heist.get_parent().queue_free()
	await create_timer(0.1).timeout


func _test_friend_leaves() -> void:
	var both := _open_heists("kitchen")
	var host: Node = both[0]
	both[1].get_parent().queue_free()
	var coin: HeistLoot = host.loot[0]
	var friend: HeistThief = host.thieves[1]
	friend.at = coin.at
	coin.take(friend, 0)
	_players.playing = true
	_online._drop(_online._links[0])
	_check(friend.gone and not friend.visible and coin.carriers[0] == null, "a friend who leaves drops everything")
	_check(not host.over and _players.count() == 1, "the others play on")
	host.thieves[0].at = HeistFloor.map.hole
	_check(host.can_leave(), "nobody has to wait for them at the hole")
	_check(_online.stick_of(2010) == Vector2.ZERO, "their buttons are let go")
	host.get_parent().queue_free()
	await create_timer(0.1).timeout
