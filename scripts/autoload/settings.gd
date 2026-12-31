extends Node
## Player settings. Saved on this PC and applied when the game starts.

signal changed

const MAX_VOLUME := 10
const SECTION := "settings"

var path := "user://settings.cfg"

var volume := 8:
	set(value):
		volume = clampi(value, 0, MAX_VOLUME)
		_apply_volume()
		_changed()

var fullscreen := false:
	set(value):
		fullscreen = value
		_apply_fullscreen()
		_changed()

## How much simpler the heist is drawn, from 0 to Heist.SIMPLEST. The heist finds this out by itself.
var simpler := 0:
	set(value):
		simpler = value
		if not _loading:
			save_to_disk()

var _loading := false


func _ready() -> void:
	load_from_disk()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.keycode == KEY_F11:
		fullscreen = not fullscreen
		get_viewport().set_input_as_handled()


func load_from_disk() -> void:
	var file := ConfigFile.new()
	_loading = true
	# A missing or damaged file simply leaves the defaults in place.
	if file.load(path) == OK:
		# One step back up each time, in case the PC was only busy the last time.
		simpler = maxi(0, int(file.get_value(SECTION, "simpler", 0)) - 1)
		volume = int(file.get_value(SECTION, "volume", volume))
		# Browsers only allow full screen right after a click or button press.
		if not OS.has_feature("web"):
			fullscreen = bool(file.get_value(SECTION, "fullscreen", fullscreen))
	else:
		_apply_volume()
	_loading = false


func save_to_disk() -> void:
	var file := ConfigFile.new()
	file.set_value(SECTION, "volume", volume)
	file.set_value(SECTION, "fullscreen", fullscreen)
	file.set_value(SECTION, "simpler", simpler)
	var error := file.save(path)
	if error != OK:
		push_warning("Could not save settings: %s" % error_string(error))


func _changed() -> void:
	if _loading:
		return
	save_to_disk()
	changed.emit()


func _apply_volume() -> void:
	var master := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(master, volume == 0)
	AudioServer.set_bus_volume_db(master, linear_to_db(float(volume) / MAX_VOLUME))


func _apply_fullscreen() -> void:
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
