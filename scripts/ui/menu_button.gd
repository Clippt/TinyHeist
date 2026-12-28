class_name HeistButton
extends Button
## A large menu button. It turns gold when selected and shows the button to press.

const GROW := Vector2(1.04, 1.04)

var _tween: Tween


func _ready() -> void:
	focus_entered.connect(_on_focus_changed.bind(GROW))
	focus_exited.connect(_on_focus_changed.bind(Vector2.ONE))
	# With a mouse, pointing at a button selects it, so only one is ever gold.
	mouse_entered.connect(grab_focus)
	resized.connect(_center_pivot)
	InputDevice.changed.connect(queue_redraw)
	_center_pivot()


func _draw() -> void:
	if has_focus():
		ButtonBadge.draw_select(self, Vector2(size.x - 28, size.y / 2), get_theme_font("font"))


func _center_pivot() -> void:
	pivot_offset = size / 2


func _on_focus_changed(target: Vector2) -> void:
	queue_redraw()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "scale", target, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
