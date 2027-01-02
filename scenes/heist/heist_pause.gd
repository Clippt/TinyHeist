class_name HeistPause
extends CanvasLayer
## The pause menu. It also waits here when a controller switches off.

var _missing := -1

@onready var _by: Label = %By
@onready var _keep: Button = %KeepPlaying


func _ready() -> void:
	hide()
	_keep.pressed.connect(close)
	%StartAgain.pressed.connect(_go.bind("res://scenes/heist/heist.tscn"))
	%Quit.pressed.connect(_go.bind("res://scenes/home/home.tscn"))
	if Online.is_on():
		%Quit.text = "Close the room" if Online.is_host() else "Leave the room"
	Players.changed.connect(_look_for_controller)
	for button: Button in [_keep, %StartAgain, %Quit]:
		button.focus_entered.connect(func() -> void: if visible: %MoveSound.play())


## [param place] is the player who paused, or -1.
func open(place: int) -> void:
	if visible:
		return
	if Online.is_guest():
		Online.wish("pause", place)
		return
	Online.set_paused(place)
	_show(place)


## Shows a guest what the host's computer does.
func follow() -> void:
	if Online.paused_by == Online.NOT_PAUSED:
		if visible:
			hide()
			get_tree().paused = false
	elif not visible and not owner.over:
		_show(Online.paused_by)


func _show(place: int) -> void:
	get_tree().paused = true
	_show_who("by P%d" % (place + 1) if place >= 0 else "", place)
	%PauseGoals.heist = owner
	owner.hud.put_goals_away()
	show()
	_keep.grab_focus()


func wait_for_controller(place: int) -> void:
	open(place)
	if Online.is_guest():
		return
	_missing = place
	_show_who("P%d's controller is off. Turn it on or connect another." % (place + 1), place)


func close() -> void:
	if not visible or SceneChanger.busy:
		return
	if _missing != -1 and Players.device_at(_missing) == Players.NOBODY:
		return
	if Online.is_guest():
		Online.wish("resume")
		return
	Online.set_paused(Online.NOT_PAUSED)
	_missing = -1
	hide()
	get_tree().paused = false


func _show_who(words: String, place: int) -> void:
	_by.text = words
	_by.visible = words != ""
	var box := StyleBoxFlat.new()
	box.bg_color = Thieves.COLORS[place] if place >= 0 else Palette.INK_PALE
	box.border_color = Color.WHITE
	box.set_border_width_all(4)
	box.set_corner_radius_all(26)
	box.content_margin_left = 30
	box.content_margin_right = 30
	_by.add_theme_stylebox_override("normal", box)
	_by.add_theme_color_override("font_color", Thieves.TEXT_COLORS[place] if place >= 0 else Color.WHITE)


func _look_for_controller() -> void:
	if visible and _missing != -1 and Players.device_at(_missing) != Players.NOBODY:
		_show_who("P%d is back" % (_missing + 1), _missing)
		_missing = -1


func _input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	# B, Menu and Esc all go back to the game.
	if event.is_action("ui_cancel") or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START):
		get_viewport().set_input_as_handled()
		close()


func _go(path: String) -> void:
	if SceneChanger.busy:
		return
	%SelectSound.play()
	await SceneChanger.go_to(path)
