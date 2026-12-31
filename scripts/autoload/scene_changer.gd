extends CanvasLayer
## Fades to dark and back when the game moves to another screen.

const FADE_TIME := 0.22

var busy := false

var _cover := ColorRect.new()


func _ready() -> void:
	layer = 100
	# Also works from the pause menu.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cover.color = Color(Palette.INK, 0.0)
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cover)
	if DisplayServer.get_name() != "headless":
		_open_game()


## Prepares the heist behind a dark screen, then shows the game.
func _open_game() -> void:
	busy = true
	_cover.color.a = 1.0
	get_tree().root.gui_disable_input = true
	# One picture first, so the window doesn't stay empty meanwhile.
	await get_tree().process_frame
	await get_tree().process_frame
	var warm_up := WarmUp.new()
	add_child(warm_up)
	await warm_up.done
	if OS.has_feature("web"):
		# The page waits for this to offer its Start button.
		JavaScriptBridge.eval("window.gameReady && window.gameReady()", true)
	get_tree().root.gui_disable_input = false
	busy = false
	await _fade_to(0.0)


func go_to(path: String) -> void:
	if busy:
		return
	busy = true
	# Ignore buttons until the new screen shows, so one press can't act twice.
	get_tree().root.gui_disable_input = true
	await _fade_to(1.0)
	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		push_error("Could not open %s: %s" % [path, error_string(error)])
	else:
		await get_tree().scene_changed
		# The first pictures of a new screen take longest, so keep those dark.
		for i in 2:
			await get_tree().process_frame
		get_tree().paused = false
	get_tree().root.gui_disable_input = false
	busy = false
	await _fade_to(0.0)


func _fade_to(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_cover, "color:a", alpha, FADE_TIME)
	await tween.finished
