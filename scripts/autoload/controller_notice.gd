extends CanvasLayer
## Says it for a moment on any screen when a controller connects or switches off.

var _notice: Notice = preload("res://scenes/ui/notice.tscn").instantiate()


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_notice)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _on_joy_connection_changed(controller: int, connected: bool) -> void:
	if connected:
		_notice.say("Controller %d connected" % (controller + 1), 2.0)
	elif not Players.playing or Online.is_guest():
		# During a heist the pause screen says so.
		_notice.say("Controller %d disconnected" % (controller + 1), 2.0)
