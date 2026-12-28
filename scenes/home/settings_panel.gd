extends Control
## Volume, full screen and the controller guide. Changes apply and save straight away.

signal closed
signal guide_opened
signal guide_closed

@onready var _volume: OptionRow = %Volume
@onready var _fullscreen: OptionRow = %Fullscreen


func _ready() -> void:
	_volume.steps = Settings.MAX_VOLUME
	_volume.value_changed.connect(func(value: int) -> void: Settings.volume = value)
	_fullscreen.value_changed.connect(func(value: int) -> void: Settings.fullscreen = value == 1)
	%Back.pressed.connect(close)
	%GuideButton.pressed.connect(_open_guide)
	%ControllerGuide.closed.connect(_on_guide_closed)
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


func _open_guide() -> void:
	guide_opened.emit()
	$Center.hide()
	%ControllerGuide.open()


func _on_guide_closed() -> void:
	guide_closed.emit()
	$Center.show()
	%GuideButton.grab_focus()


func close() -> void:
	hide()
	closed.emit()


func _refresh() -> void:
	_volume.value = Settings.volume
	_fullscreen.value = int(Settings.fullscreen)
