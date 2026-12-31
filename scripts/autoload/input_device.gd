extends Node
## Remembers what the players used last, so menus can show the right button.

signal changed

enum Kind { CONTROLLER, KEYBOARD, MOUSE }

## Smaller stick movements are ignored, because worn sticks never rest at zero.
const STICK_THRESHOLD := 0.5

## Sony's number in the list of USB makers.
const SONY := 0x054c
const PLAYSTATION_WORDS: Array[String] = ["playstation", "dualsense", "dualshock", "ps3", "ps4", "ps5", "sony", "054c"]

var kind := Kind.CONTROLLER
## The controller that was used last.
var last_controller := 0

## Remembers for each controller whether it is a PlayStation one.
var _playstation := {}


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	if Input.get_connected_joypads().is_empty():
		kind = Kind.KEYBOARD
	else:
		last_controller = Input.get_connected_joypads()[0]


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		_use(Kind.CONTROLLER, event.device)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > STICK_THRESHOLD:
		_use(Kind.CONTROLLER, event.device)
	elif event is InputEventKey:
		_use(Kind.KEYBOARD)
	elif event is InputEventMouseButton:
		_use(Kind.MOUSE)
	elif event is InputEventMouseMotion and not event.relative.is_zero_approx():
		_use(Kind.MOUSE)


func _use(new_kind: Kind, controller := last_controller) -> void:
	if new_kind == kind and controller == last_controller:
		return
	kind = new_kind
	last_controller = controller
	changed.emit()


## True when a menu should show controller buttons rather than keys.
func shows_controller() -> bool:
	if kind == Kind.MOUSE:
		return not Input.get_connected_joypads().is_empty()
	return kind == Kind.CONTROLLER


## True when a controller is connected or in use. B goes back then, so the Back
## buttons in the corner are only there for people with a mouse and no controller.
func has_controller() -> bool:
	return kind == Kind.CONTROLLER or not Input.get_connected_joypads().is_empty()


func is_playstation(controller := last_controller) -> bool:
	if not _playstation.has(controller):
		_playstation[controller] = _looks_like_playstation(controller)
	return _playstation[controller]


## The name of the A or B button on this controller, as Paint.button() draws it.
func button_name(xbox_name: String, controller := last_controller) -> String:
	if not is_playstation(controller):
		return xbox_name
	return {"A": "Cross", "B": "Circle", "Y": "Triangle"}.get(xbox_name, xbox_name)


static func is_playstation_name(controller_name: String) -> bool:
	var words := controller_name.to_lower()
	# A PlayStation 4 controller on Bluetooth only calls itself "Wireless Controller".
	if words.begins_with("wireless controller"):
		return true
	return PLAYSTATION_WORDS.any(func(word: String) -> bool: return word in words)


static func _looks_like_playstation(controller: int) -> bool:
	if not controller in Input.get_connected_joypads():
		return false
	if is_playstation_name(Input.get_joy_name(controller)) or is_playstation_name(_name_in_browser(controller)):
		return true
	var info := Input.get_joy_info(controller)
	return str(info.get("vendor_id", "")).to_int() == SONY or is_playstation_name(str(info.get("raw_name", "")))


## In a browser Godot calls every controller "Standard Gamepad", so ask the browser itself.
static func _name_in_browser(controller: int) -> String:
	if not OS.has_feature("web"):
		return ""
	var navigator := JavaScriptBridge.get_interface("navigator")
	var gamepads: JavaScriptObject = navigator.getGamepads() if navigator else null
	var gamepad: JavaScriptObject = gamepads.at(controller) if gamepads else null
	return str(gamepad.id) if gamepad else ""


func _on_joy_connection_changed(controller: int, connected: bool) -> void:
	_playstation.erase(controller)
	if connected:
		kind = Kind.CONTROLLER
		last_controller = controller
	changed.emit()
