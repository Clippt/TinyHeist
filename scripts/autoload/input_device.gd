extends Node
## Remembers what the players used last, so menus can show the right button.

signal changed

enum Kind { CONTROLLER, KEYBOARD, MOUSE }

## Smaller stick movements are ignored, because worn sticks never rest at zero.
const STICK_THRESHOLD := 0.5

var kind := Kind.CONTROLLER


func _ready() -> void:
	if Input.get_connected_joypads().is_empty():
		kind = Kind.KEYBOARD


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		_use(Kind.CONTROLLER)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > STICK_THRESHOLD:
		_use(Kind.CONTROLLER)
	elif event is InputEventKey:
		_use(Kind.KEYBOARD)
	elif event is InputEventMouseButton:
		_use(Kind.MOUSE)
	elif event is InputEventMouseMotion and not event.relative.is_zero_approx():
		_use(Kind.MOUSE)


func _use(new_kind: Kind) -> void:
	if new_kind == kind:
		return
	kind = new_kind
	changed.emit()


## True when a menu should show controller buttons rather than keys.
func shows_controller() -> bool:
	if kind == Kind.MOUSE:
		return not Input.get_connected_joypads().is_empty()
	return kind == Kind.CONTROLLER
