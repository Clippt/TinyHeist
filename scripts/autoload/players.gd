extends Node
## Who is playing, and with which controller. The heist reads this when it starts.
##
## A player keeps their place, and so their colour, when someone else leaves.
## Two players can pick the same thief.

signal changed
## During a heist: this player's controller switched off.
signal controller_lost(place: int)
## During a heist: this player's computer left the room.
signal friend_left(place: int)

const PLACES := 4

## Controllers are numbered from 0. Two people can also share the keyboard.
const NOBODY := -1
const KEYBOARD_SPACE := -2
const KEYBOARD_ENTER := -3

## True during a heist. Players then keep their place when their controller switches off,
## and take the next controller that connects.
var playing := false:
	set(value):
		playing = value
		_waiting.clear()

## Set while a friend's computer is the host: everything changed here is asked there first.
var ask_host: Callable

var _devices := PackedInt32Array([NOBODY, NOBODY, NOBODY, NOBODY])
## The thief of each player, as an index into Thieves.
var _thieves := PackedInt32Array([0, 1, 2, 3])
## Places whose controller switched off during a heist.
var _waiting: Array[int] = []
var _ready_places := PackedByteArray([0, 0, 0, 0])


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func device_at(place: int) -> int:
	return _devices[place]


func thief_at(place: int) -> int:
	return _thieves[place]


func has_joined(place: int) -> bool:
	return _devices[place] != NOBODY


func is_ready_at(place: int) -> bool:
	return _ready_places[place] == 1


## The place of this controller, or -1 if it has not joined.
func place_of(device: int) -> int:
	return -1 if device == NOBODY else _devices.find(device)


func count() -> int:
	return PLACES - _devices.count(NOBODY)


## One player is enough, as long as everyone who joined is ready.
func can_start() -> bool:
	return count() > 0 and _ready_places.count(1) == count()


## Returns the new player's place, or -1 when all places are taken.
func join(device: int) -> int:
	var place := _devices.find(NOBODY)
	if place == -1 or place_of(device) != -1:
		return -1
	if ask_host.is_valid():
		# The host decides, and tells when it is so.
		ask_host.call("join", device, 0)
		return place
	_thieves[place] = _unused_thief(place)
	_devices[place] = device
	changed.emit()
	return place


func leave(place: int) -> void:
	if ask_host.is_valid():
		ask_host.call("leave", place, 0)
		return
	_devices[place] = NOBODY
	_ready_places[place] = 0
	changed.emit()


func set_ready(place: int, ready_now: bool) -> void:
	if ask_host.is_valid():
		ask_host.call("ready", place, int(ready_now))
		return
	_ready_places[place] = int(ready_now)
	changed.emit()


## Switches to the next thief, or the previous one when [param step] is -1.
func change_thief(place: int, step: int) -> void:
	if ask_host.is_valid():
		ask_host.call("thief", place, step)
		return
	_thieves[place] = posmod(_thieves[place] + step, Thieves.NAMES.size())
	changed.emit()


## The thief that fits this place's colour, or the next one nobody has picked yet.
func _unused_thief(place: int) -> int:
	var used := range(PLACES).filter(has_joined).map(thief_at)
	for i in PLACES:
		var thief := (place + i) % PLACES
		if not thief in used:
			return thief
	return place


## What the host says about who plays. Returns true when that is new.
func take(devices: PackedInt32Array, thieves: PackedInt32Array, ready_places: PackedByteArray) -> bool:
	if devices.size() != PLACES or thieves.size() != PLACES or ready_places.size() != PLACES \
			or (devices == _devices and thieves == _thieves and ready_places == _ready_places):
		return false
	_devices = devices
	_thieves = thieves
	_ready_places = ready_places
	changed.emit()
	return true


## A friend's computer left the room.
func give_up(place: int) -> void:
	_devices[place] = NOBODY
	_ready_places[place] = 0
	changed.emit()
	if playing:
		friend_left.emit(place)


func clear_ready() -> void:
	if ask_host.is_valid():
		return
	_ready_places.fill(0)
	changed.emit()


func clear() -> void:
	_devices.fill(NOBODY)
	_waiting.clear()
	clear_ready()


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	var place := place_of(device)
	if ask_host.is_valid() and playing:
		# The thief waits until the controller is back.
		return
	if not connected and place != -1:
		if playing:
			_waiting.append(place)
			_devices[place] = NOBODY
			controller_lost.emit(place)
		else:
			leave(place)
	elif connected and playing and place == -1 and not _waiting.is_empty():
		_devices[_waiting.pop_front()] = device
		changed.emit()
