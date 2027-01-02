extends Control
## The home screen: Play, Settings and Quit, in front of the sleeping giant.

signal play_requested
signal quit_requested

## The link that opened the page only counts once.
static var _link_used := false

@onready var _menu: Control = %Menu
@onready var _play: Button = %Play
@onready var _online: Button = %Online
@onready var _settings_button: Button = %Settings
@onready var _quit: Button = %Quit
@onready var _settings_panel: Control = %SettingsPanel
@onready var _online_panel: Control = %OnlinePanel
@onready var _giant: Node = %Giant
@onready var _thieves: Node = %Thieves


func _ready() -> void:
	_play.pressed.connect(_on_play_pressed)
	_online.pressed.connect(_on_online_pressed)
	_online_panel.closed.connect(_on_online_closed)
	_online_panel.chosen.connect(%SelectSound.play)
	_settings_button.pressed.connect(_on_settings_pressed)
	_quit.pressed.connect(_on_quit_pressed)
	_settings_panel.closed.connect(_on_settings_closed)
	_settings_panel.guide_opened.connect(%SelectSound.play)
	_settings_panel.guide_closed.connect(%BackSound.play)
	play_requested.connect(SceneChanger.go_to.bind("res://scenes/lobby/lobby.tscn"))
	quit_requested.connect(get_tree().quit)
	_giant.stirred.connect(_thieves.freeze)
	_giant.settled.connect(_thieves.carry_on)
	# A web page can't close itself, so there is nothing to quit in the browser.
	_quit.visible = not OS.has_feature("web")
	_settings_panel.hide()
	_online_panel.hide()
	Players.clear()
	_play.grab_focus()
	# Connected after the first focus, so the game doesn't start with a click.
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	_open_link()


func _on_play_pressed() -> void:
	%SelectSound.play()
	play_requested.emit()


func _on_online_pressed() -> void:
	%SelectSound.play()
	if not Online.can_play_online():
		# The website has what this needs, and the same game.
		OS.shell_open(Online.WEBSITE)
		return
	_menu.hide()
	_online_panel.open()


func _on_online_closed() -> void:
	%BackSound.play()
	_menu.show()
	_online.grab_focus()


## Someone who got a link to a room goes straight there.
func _open_link() -> void:
	if _link_used or not OS.has_feature("web"):
		return
	_link_used = true
	var letters := RoomCode.clean(str(JavaScriptBridge.eval("location.hash.slice(1, 20)", true)))
	if letters.length() == RoomCode.LENGTH:
		JavaScriptBridge.eval("history.replaceState(null, '', location.pathname + location.search)", true)
		_menu.hide()
		_online_panel.join(letters)


func _on_settings_pressed() -> void:
	%SelectSound.play()
	_menu.hide()
	_settings_panel.open()


func _on_settings_closed() -> void:
	%BackSound.play()
	_menu.show()
	_settings_button.grab_focus()


func _on_quit_pressed() -> void:
	quit_requested.emit()


func _on_focus_changed(_control: Control) -> void:
	%MoveSound.play()
