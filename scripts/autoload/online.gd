extends Node
## Playing together from different homes.
##
## One computer is the host: it runs the game. The others are guests: they send what their players
## press, and show what the host says. The host's Players, map and screen count for everyone.
##
## Each player's controller has a number here that is the same everywhere ("wire" number). On every
## computer its own controllers keep their normal numbers, and those of friends start at REMOTE.

## The room opened or closed, someone came or left, or something in it changed.
signal changed
## It didn't work, or it is over. Says why.
signal ended(words: String)

enum Role { OFF, HOST, GUEST }
## How far joining a room is.
enum Step { NONE, CALLING, LOOKING, CONNECTING }

## Goes up when guests and hosts with an older game can't understand each other any more.
const VERSION := 1
const REMOTE := HeistInput.FRIENDS
const GUESTS := 3
const WEBSITE := "https://clippt.github.io/TinyHeist/"
const HOME := "res://scenes/home/home.tscn"
const SCREENS: Array[String] = ["res://scenes/lobby/lobby.tscn", "res://scenes/maps/map_screen.tscn", "res://scenes/heist/heist.tscn"]
const LOBBY := 0
const MAPS := 1
const HEIST := 2
## Nobody paused. Otherwise it is the place of who did, or -1 when that is unknown.
const NOT_PAUSED := -2

const HELLO_TIME := 2.0
## The room is told again this often, so guests know the host is still there.
const BEAT_TIME := 0.5
const QUIET_TIME := 2.0
const SHARE_TIME := 1.0 / 30.0
## Without news from a guest's buttons for this long, they count as let go.
const INPUT_TIME := 400
## The heist starts without a guest who takes longer than this to load it.
const LOAD_TIME := 20.0

var role := Role.OFF
var step := Step.NONE
var code: RoomCode
## Counts the screens the host opened.
var round_now := 0
## Who plays this heist: [place, thief] for each.
var cast: Array = []
var paused_by := NOT_PAUSED
## The number of the last buttons this guest sent.
var sent := 0
## Called by a guest's heist for each picture and each thing that happened.
var follower: HeistFollower

## True while another tab is in front of the game.
var is_behind := false

## How long the host has not reached any meeting server.
var alone_for := 0.0

var _me := 1
var _post: RoomPost
var _links: Array[OnlineLink] = []
var _screen := LOBBY
## The map of the host. A guest in a heist keeps the map of that until it is left.
var _map := 0
var _dirty := false
var _beat := 0.0
var _hello := 0.0
var _name := ""
var _tries := 0
var _since := 0.0
var _quiet := 0.0
var _look_wait := 0.0
var _my_round := 0
var _told_here := -1
var _share_wait := 0.0
var _happened: Array = []
## What each friend's controller does: stick, grab, presses, seen, at, number.
var _inputs := {}
var _presses := {}
var _was_down := {}
var _going_home := false
## Links that still send their goodbye.
var _leaving: Array[OnlineLink] = []

var _layer := CanvasLayer.new()
var _notice: Notice = preload("res://scenes/ui/notice.tscn").instantiate()
var _waiting: Notice = preload("res://scenes/ui/notice.tscn").instantiate()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	HeistInput.friend_stick = stick_of
	HeistInput.friend_grab = grab_of
	HeistInput.friend_buzz = buzz
	_layer.layer = 101
	add_child(_layer)
	_layer.add_child(_notice)
	_layer.add_child(_waiting)
	_waiting.offset_top = 480
	Players.changed.connect(func() -> void: _dirty = true)


# --- Who is where

func is_on() -> bool:
	return role != Role.OFF


func is_host() -> bool:
	return role == Role.HOST


func is_guest() -> bool:
	return role == Role.GUEST


## False for the controllers of friends in other homes.
static func is_local(device: int) -> bool:
	return device < REMOTE


func friends() -> int:
	return _links.filter(func(link: OnlineLink) -> bool: return link.is_open()).size()


## True when friends can find this room.
func can_be_found() -> bool:
	return _post != null and _post.is_open()


func link_to_room() -> String:
	var site := WEBSITE
	if OS.has_feature("web"):
		site = str(JavaScriptBridge.eval("location.origin + location.pathname", true))
	return site + "#" + code.letters


## Browsers have what this needs built in. The Windows version doesn't.
static func can_play_online() -> bool:
	return OS.has_feature("web")


func to_wire(device: int) -> int:
	return device if device == Players.NOBODY or device >= REMOTE else _me * REMOTE + device + 10


func from_wire(number: int) -> int:
	return number % REMOTE - 10 if number / REMOTE == _me else number


# --- Opening, joining and leaving

func open_room() -> void:
	close("")
	role = Role.HOST
	_me = 1
	code = RoomCode.make()
	_screen = LOBBY
	round_now = 1
	alone_for = 0.0
	_start_post("host")
	_keep_running(true)
	changed.emit()


func join_room(letters: String) -> void:
	close("")
	code = RoomCode.of(letters)
	step = Step.CALLING
	_since = 0.0
	_hello = 0.0
	_start_post(OS.get_entropy(8).hex_encode())
	changed.emit()


func _start_post(name: String) -> void:
	_name = name
	_post = RoomPost.new()
	_post.heard.connect(_on_post)
	_post.open(code, name, _servers())


func _servers() -> Array[String]:
	var servers := RoomPost.SERVERS
	if OS.has_feature("web"):
		# For trying it out with a meeting server on the same computer.
		var own := str(JavaScriptBridge.eval("window.meetingServer || ''", true))
		if own:
			servers = [own]
	return servers


## Leaves the room, or closes it for everyone when this is the host.
func close(words := "") -> void:
	if role != Role.OFF:
		_send_all(["bye"])
	_leaving.append_array(_links)
	for link in _leaving:
		link.age = 0.0
	_links.clear()
	if _post:
		_post.close()
		_post = null
	role = Role.OFF
	Players.ask_host = Callable()
	step = Step.NONE
	paused_by = NOT_PAUSED
	cast = []
	follower = null
	_inputs.clear()
	_happened.clear()
	_quiet = 0.0
	_my_round = 0
	_told_here = -1
	_waiting.modulate.a = 0.0
	_keep_running(false)
	changed.emit()
	if words:
		ended.emit(words)


## A guest's connection is gone: back to the home screen.
func _lose_room(words: String) -> void:
	close(words)
	say(words, 4.0)
	_going_home = true


func say(words: String, seconds := 2.5) -> void:
	_notice.say(words, seconds)


## The page then also goes on while another tab is in front of it.
func _keep_running(on: bool) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.online = %s" % ("true" if on else "false"), true)


## Behind another tab nobody sees the room, so then it isn't drawn.
func _watch_page(delta: float) -> void:
	_look_wait -= delta
	if _look_wait > 0.0 or not OS.has_feature("web"):
		return
	_look_wait = 0.25
	var hidden: bool = role != Role.OFF and JavaScriptBridge.eval("document.hidden", true)
	if hidden != is_behind:
		is_behind = hidden
		var scene := get_tree().current_scene
		# The result has the room switched off as well.
		get_tree().root.disable_3d = hidden or (scene is Heist and scene.shows_result())


func _process(delta: float) -> void:
	_watch_page(delta)
	for link in _leaving:
		link.poll(delta)
		if link.age > 1.0:
			link.close()
	_leaving = _leaving.filter(func(link: OnlineLink) -> bool: return link.age <= 1.0)
	if _going_home and not SceneChanger.busy:
		_going_home = false
		SceneChanger.go_to(HOME)
	if _post:
		_post.poll(delta)
	for link: OnlineLink in _links.duplicate():
		link.poll(delta)
	if role == Role.HOST:
		_run_host(delta)
	elif role == Role.GUEST:
		_run_guest(delta)
	elif step != Step.NONE:
		_run_joining(delta)


# --- Finding each other

func _on_post(message: Dictionary) -> void:
	var kind := str(message.get("kind"))
	var from := str(message.get("from"))
	if role == Role.HOST:
		_on_post_to_host(kind, from, message)
	elif step != Step.NONE and from == "host":
		if kind == "no":
			close(str(message.get("why")).left(200))
			return
		var number := int(message.get("link", 0))
		if _links.is_empty() or number > _links[0].number:
			for old in _links:
				old.close()
			_links = [_new_link("host", number, 1)]
			if not _links[0].open(false):
				close("This browser can't connect to friends. Try Chrome, Edge or Firefox.")
				return
			step = Step.CONNECTING
			_since = 0.0
			changed.emit()
		if number == _links[0].number:
			_links[0].take(kind, message)


func _on_post_to_host(kind: String, from: String, message: Dictionary) -> void:
	var known := _links.filter(func(link: OnlineLink) -> bool: return link.guest == from)
	if kind != "hello":
		for link: OnlineLink in known:
			if link.number == int(message.get("link", 0)):
				link.take(kind, message)
		return
	if int(message.get("version", 0)) != VERSION:
		_post.send(from, {kind = "no", why = "One of you has an older version of the game. Reload the page on both computers."})
		return
	if known:
		# It didn't work out the first time, so start over.
		if known[0].age < 8.0 or known[0].is_open():
			return
		_drop(known[0])
	if _links.size() >= GUESTS:
		_post.send(from, {kind = "no", why = "That room is full."})
		return
	_tries += 1
	var free := range(2, 2 + GUESTS).filter(func(machine: int) -> bool:
		return not _links.any(func(link: OnlineLink) -> bool: return link.machine == machine))
	var link := _new_link(from, _tries, free[0])
	_links.append(link)
	if not link.open(true):
		_links.erase(link)
		_post.send(from, {kind = "no", why = "The other computer can't connect to friends."})


func _new_link(other: String, number: int, machine: int) -> OnlineLink:
	var link := OnlineLink.new()
	link.guest = other
	link.number = number
	link.machine = machine
	link.post = func(kind: String, message: Dictionary) -> void:
		if _post:
			message.kind = kind
			message.link = number
			_post.send(other, message)
	link.heard = func(bytes: PackedByteArray, sure: bool) -> void:
		if link in _links:
			_on_heard(link, bytes, sure)
	return link


func _run_joining(delta: float) -> void:
	_since += delta
	if step == Step.CALLING and _post.is_open():
		step = Step.LOOKING
		_since = 0.0
		changed.emit()
	if step == Step.CALLING and _since > 20.0:
		close("Can't reach the meeting server. Online play needs the internet, and only works on clippt.github.io/TinyHeist")
		return
	if step == Step.CONNECTING and _since > 25.0:
		close("Found the room, but your networks don't let you connect. Try another network, such as a phone hotspot.")
		return
	if step == Step.LOOKING and _since > 60.0:
		close("Nobody answers in room %s. Check the letters, and that your friend still has it open." % code.letters)
		return
	_hello -= delta
	if step != Step.CALLING and _hello <= 0.0:
		_hello = HELLO_TIME
		_post.send("host", {kind = "hello", version = VERSION})


## How long this step has taken, for what the home screen says.
func waited() -> float:
	return _since


# --- The host

func _run_host(delta: float) -> void:
	alone_for = 0.0 if can_be_found() else alone_for + delta
	for link: OnlineLink in _links.duplicate():
		if link.is_open() and link.machine > 0 and not link.has_meta("welcome"):
			link.set_meta("welcome", true)
			say("A friend is here!")
			_dirty = true
			changed.emit()
		if link.is_lost() or (not link.is_open() and link.age > 40.0):
			_drop(link)
	_beat -= delta
	if _dirty or _beat <= 0.0:
		_dirty = false
		_beat = BEAT_TIME
		for link in _links:
			_send(link, ["room", _room(link)])
	if _happened:
		_send_all(["happened", round_now, _clock(), _happened])
		_happened = []


func _room(link: OnlineLink) -> Dictionary:
	return {
		you = link.machine, round = round_now, screen = _screen, map = HeistMap.all().find(HeistFloor.map), cast = cast, pause = paused_by,
		devices = range(Players.PLACES).map(func(place: int) -> int: return to_wire(Players.device_at(place))),
		thieves = range(Players.PLACES).map(Players.thief_at), ready = range(Players.PLACES).map(Players.is_ready_at),
	}


func _drop(link: OnlineLink) -> void:
	_links.erase(link)
	link.close()
	var had_come := link.has_meta("welcome")
	# In a heist, that says which player it was.
	var told := false
	for place in Players.PLACES:
		var device := Players.device_at(place)
		if device / REMOTE == link.machine:
			_inputs.erase(device)
			told = told or Players.playing
			Players.give_up(place)
	if had_come:
		if not told:
			say("A friend left the room")
		_dirty = true
	changed.emit()


## The host's game goes to another screen, so everyone does.
func on_go(path: String) -> void:
	if role != Role.HOST or path not in SCREENS:
		return
	_screen = SCREENS.find(path)
	round_now += 1
	paused_by = NOT_PAUSED
	_happened.clear()
	if _screen == HEIST:
		cast = []
		for place in Players.PLACES:
			if Players.has_joined(place):
				cast.append([place, Players.thief_at(place)])
	_since = 0.0
	_dirty = true


## True when every guest has loaded this heist.
func everyone_here(delta: float) -> bool:
	if role != Role.HOST:
		return true
	_since += delta
	return _since > LOAD_TIME or _links.all(func(link: OnlineLink) -> bool: return not link.is_open() or link.round_here == round_now)


func set_paused(by: int) -> void:
	if role == Role.HOST and paused_by != by:
		paused_by = by
		_dirty = true


## Something to see, hear or feel in the host's heist that guests need as well.
func tell(what: Array) -> void:
	if role == Role.HOST and _links:
		_happened.append(what)


func buzz(device: int, weak: float, strong: float, seconds: float) -> void:
	for link in _links:
		if link.machine == device / REMOTE:
			_send(link, ["buzz", device, weak, strong, seconds])


## Sends how the heist looks now.
func share(heist: Heist, delta: float) -> void:
	if role != Role.HOST or _links.is_empty():
		return
	_share_wait -= delta
	if _share_wait > 0.0:
		return
	_share_wait = maxf(_share_wait + SHARE_TIME, 0.0)
	var picture := HeistShare.pack(heist, round_now, _clock())
	for link in _links:
		link.send(picture, false)


func share_end(heist: Heist, reason: int) -> void:
	if role == Role.HOST:
		_send_all(["happened", round_now, _clock(), _happened])
		_happened = []
		_send_all(["end", round_now, _clock(), reason, HeistShare.pack(heist, round_now, _clock())])


static func _clock() -> int:
	return Time.get_ticks_msec()


func stick_of(device: int) -> Vector2:
	var input: Dictionary = _inputs.get(device, {})
	return input.stick if input and Time.get_ticks_msec() - input.at < INPUT_TIME else Vector2.ZERO


func grab_of(device: int) -> bool:
	var input: Dictionary = _inputs.get(device, {})
	if input.is_empty() or Time.get_ticks_msec() - input.at >= INPUT_TIME:
		return false
	# A quick tap can be over before it gets here. It still counts.
	if input.presses != input.seen:
		input.seen = input.presses
		return true
	return input.grab


## The number of the last buttons that came from this controller.
func heard_from(device: int) -> int:
	return _inputs.get(device, {}).get("number", 0)


func _on_guest_input(link: OnlineLink, bytes: PackedByteArray) -> void:
	if bytes.size() < 6 or bytes.size() != 6 + bytes[5] * 5:
		return
	var number := bytes.decode_u32(1)
	for i in bytes[5]:
		var at := 6 + i * 5
		var device := link.machine * REMOTE + bytes[at]
		if Players.place_of(device) == -1:
			continue
		var input: Dictionary = _inputs.get_or_add(device, {number = 0, seen = bytes[at + 4]})
		if number <= input.number:
			continue
		input.number = number
		input.at = Time.get_ticks_msec()
		input.stick = Vector2(bytes.decode_s8(at + 1), bytes.decode_s8(at + 2)).limit_length(127) / 127.0
		input.grab = bytes[at + 3] == 1
		input.presses = bytes[at + 4]


## What a guest wants to do. Only for their own players, and only on the screen they see.
func _on_wish(link: OnlineLink, wish: Array) -> void:
	var kind: String = wish[0]
	if kind == "bye":
		_drop(link)
		return
	var numbers := wish.slice(1)
	if numbers.any(func(number: Variant) -> bool: return not number is int):
		return
	if kind == "here" and numbers.size() == 1:
		link.round_here = numbers[0]
		return
	if numbers.size() != 3 or numbers[0] != round_now or SceneChanger.busy:
		return
	var what: int = numbers[1]
	var more: int = numbers[2]
	var mine := what >= 0 and what < Players.PLACES and Players.device_at(what) / REMOTE == link.machine
	var scene := get_tree().current_scene
	match kind:
		"join" when _screen == LOBBY and what / REMOTE == link.machine:
			Players.join(what)
		"leave" when mine and _screen != HEIST:
			Players.leave(what)
		"ready" when mine and _screen == LOBBY:
			Players.set_ready(what, more == 1)
		"thief" when mine and _screen == LOBBY and not Players.is_ready_at(what):
			Players.change_thief(what, signi(more))
		"map" when _screen != LOBBY and what >= 0 and what < HeistMap.all().size():
			choose_map(HeistMap.all()[what])
		"go" when what >= 0 and what < SCREENS.size():
			if _may_go(what, scene):
				SceneChanger.go_to(SCREENS[what])
		"pause" when scene is Heist and not scene.over:
			scene.pause(what if mine else -1)
		"resume" when scene is Heist:
			scene.resume()


func _may_go(screen: int, scene: Node) -> bool:
	match _screen:
		LOBBY:
			return screen == MAPS and Players.can_start()
		MAPS:
			return screen != MAPS and Players.count() > 0
	return screen != LOBBY and scene is Heist and (scene.over or paused_by != NOT_PAUSED)


# --- The guest

func _ask_about_player(kind: String, what: int, more: int) -> void:
	wish(kind, to_wire(what) if kind == "join" else what, more)


## Asks the host to do something.
func wish(kind: String, what := 0, more := 0) -> void:
	_send_all([kind, round_now, what, more])


func wish_go(path: String) -> void:
	if path in SCREENS:
		wish("go", SCREENS.find(path))


func _run_guest(delta: float) -> void:
	if _links.is_empty() or _links[0].is_lost():
		_lose_room("The connection to the room is gone")
		return
	_quiet += delta
	_waiting.modulate.a = 1.0 if _quiet > QUIET_TIME else 0.0
	if SceneChanger.busy:
		return
	if _my_round != round_now:
		_my_round = round_now
		HeistFloor.map = HeistMap.all()[_map]
		SceneChanger.open(SCREENS[_screen])
	elif _told_here != _my_round:
		_told_here = _my_round
		_send_all(["here", _my_round])


## The buttons of everyone on this computer. The heist calls this for every picture.
func send_input() -> void:
	sent += 1
	var bytes := PackedByteArray([1, 0, 0, 0, 0, 0])
	bytes.encode_u32(1, sent)
	var alone := alone_on_keyboard()
	for place in Players.PLACES:
		var device := Players.device_at(place)
		if device == Players.NOBODY or not is_local(device):
			continue
		var stick := HeistInput.stick(device, alone)
		var down := HeistInput.grab(device, alone)
		if down and not _was_down.get(device, false):
			_presses[device] = (_presses.get(device, 0) + 1) % 256
		_was_down[device] = down
		var at := bytes.size()
		bytes.resize(at + 5)
		bytes[at] = device + 10
		bytes.encode_s8(at + 1, roundi(stick.x * 127))
		bytes.encode_s8(at + 2, roundi(stick.y * 127))
		bytes[at + 3] = int(down)
		bytes[at + 4] = _presses.get(device, 0)
		bytes[5] += 1
	for link in _links:
		link.send(bytes, false)


## True when one player has the whole keyboard of this computer.
func alone_on_keyboard() -> bool:
	return range(Players.PLACES).filter(func(place: int) -> bool: return Players.device_at(place) < Players.NOBODY).size() == 1


func _on_room(room: Dictionary) -> void:
	var first := role != Role.GUEST
	_quiet = 0.0
	_me = int(room.you)
	role = Role.GUEST
	Players.ask_host = _ask_about_player
	round_now = int(room.round)
	_screen = clampi(int(room.screen), 0, SCREENS.size() - 1)
	cast = room.cast
	var devices := PackedInt32Array(room.devices.map(from_wire))
	var news := Players.take(devices, PackedInt32Array(room.thieves), PackedByteArray(room.ready.map(func(yes: bool) -> int: return int(yes))))
	_map = clampi(int(room.map), 0, HeistMap.all().size() - 1)
	if HeistMap.all()[_map] != HeistFloor.map and not get_tree().current_scene is Heist:
		HeistFloor.map = HeistMap.all()[_map]
		news = true
	if paused_by != int(room.pause):
		paused_by = int(room.pause)
		news = true
	if first:
		step = Step.NONE
		_my_round = 0
		_post.close()
		_post = null
		_waiting.get_node("Text").text = "Waiting for the computer with the room…"
		_keep_running(true)
	if news or first:
		changed.emit()


# --- Both

func choose_map(map: HeistMap) -> void:
	if role == Role.GUEST:
		wish("map", HeistMap.all().find(map))
		return
	HeistFloor.map = map
	_dirty = true
	if role == Role.HOST:
		changed.emit()


func _send(link: OnlineLink, message: Array) -> void:
	link.send(var_to_bytes(message), true)


func _send_all(message: Array) -> void:
	for link in _links:
		_send(link, message)


func _on_heard(link: OnlineLink, bytes: PackedByteArray, sure: bool) -> void:
	if not sure:
		if role == Role.HOST:
			_on_guest_input(link, bytes)
		elif follower:
			_quiet = 0.0
			follower.add(bytes)
		return
	var message: Variant = bytes_to_var(bytes)
	if not message is Array or message.is_empty() or not message[0] is String:
		return
	if role == Role.HOST:
		_on_wish(link, message)
		return
	match message[0]:
		"room":
			_on_room(message[1])
		"happened" when follower and message[1] == _my_round:
			follower.add_events(message[2], message[3])
		"end" when follower and message[1] == _my_round:
			follower.add_end(message[2], message[3], message[4])
		"buzz":
			HeistInput.buzz(from_wire(message[1]), message[2], message[3], message[4])
		"bye":
			_lose_room("Your friend closed the room")
