extends Control
## Volume and full screen. Changes apply and save straight away.

signal closed

@onready var _volume: OptionRow = %Volume
@onready var _fullscreen: OptionRow = %Fullscreen


func _ready() -> void:
	_volume.steps = Settings.MAX_VOLUME
	_volume.value_changed.connect(func(value: int) -> void: Settings.volume = value)
	_fullscreen.value_changed.connect(func(value: int) -> void: Settings.fullscreen = value == 1)
	%Back.pressed.connect(close)
	# F11 also switches full screen, so keep the rows up to date.
	Settings.changed.connect(_refresh)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	_refresh()
	show()
	_volume.grab_focus()


func close() -> void:
	hide()
	closed.emit()


func _refresh() -> void:
	_volume.value = Settings.volume
	_fullscreen.value = int(Settings.fullscreen)
