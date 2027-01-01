extends Node
## On the website, the lobby's hops and most of the heist are in a second file that comes while
## the home screen already shows. Everywhere else it is all there from the start.

signal arrived

const FILE := "/tmp/extra.pck"

var here := true

var _wait := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	here = not OS.has_feature("web")
	set_process(not here)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.2
	if JavaScriptBridge.eval("window.extraReady === true", true):
		set_process(false)
		if ProjectSettings.load_resource_pack(FILE, false):
			here = true
			arrived.emit()
		else:
			push_error("Could not open %s" % FILE)
