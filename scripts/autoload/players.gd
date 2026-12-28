extends Node
## Who is playing, and with which controller. The heist reads this when it starts.
##
## Each of the four places belongs to one thief. A player keeps their place when
## someone else leaves, so nobody changes colour halfway.

signal changed

const PLACES := 4
const FEWEST_TO_START := 2

## Controllers are numbered from 0. Two people can also share the keyboard.
const NOBODY := -1
const KEYBOARD_SPACE := -2
const KEYBOARD_ENTER := -3

var _devices := PackedInt32Array([NOBODY, NOBODY, NOBODY, NOBODY])
var _ready_places := PackedByteArray([0, 0, 0, 0])


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func device_at(place: int) -> int:
	return _devices[place]


func has_joined(place: int) -> bool:
	return _devices[place] != NOBODY


func is_ready_at(place: int) -> bool:
	return _ready_places[place] == 1


## The place of this controller, or -1 if it has not joined.
func place_of(device: int) -> int:
	return -1 if device == NOBODY else _devices.find(device)


func count() -> int:
	return PLACES - _devices.count(NOBODY)


func can_start() -> bool:
	return count() >= FEWEST_TO_START and _ready_places.count(1) == count()


## Returns the new player's place, or -1 when all places are taken.
func join(device: int) -> int:
	var place := _devices.find(NOBODY)
	if place == -1 or place_of(device) != -1:
		return -1
	_devices[place] = device
	changed.emit()
	return place


func leave(place: int) -> void:
	_devices[place] = NOBODY
	_ready_places[place] = 0
	changed.emit()


func set_ready(place: int, ready_now: bool) -> void:
	_ready_places[place] = int(ready_now)
	changed.emit()


func clear_ready() -> void:
	_ready_places.fill(0)
	changed.emit()


func clear() -> void:
	_devices.fill(NOBODY)
	clear_ready()


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	var place := place_of(device)
	if not connected and place != -1:
		leave(place)
