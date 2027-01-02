class_name WarmUp
extends SubViewport
## Draws a small heist once, out of sight, while the game starts. The first time a
## PC draws something it has to prepare it, and that would stutter when the heist begins.

const HEIST := "res://scenes/heist/heist.tscn"
const FRAMES := 3
## The browser always draws the heist a little smaller than the window, because full size is drawn
## in a different way that would have to be prepared as well.
const WEB_SCALE := 0.99

signal done

## Kept, so the heist opens without loading again.
static var _kept: Array[Resource] = []
## What the next heist needs, loaded in the lobby: path to resource.
static var _ready_for_heist := {}


## Loads one more thing for the heist in this room with these thieves, so that the heist opens
## quickly and the lobby never stops for long. Returns false when everything is ready.
static func prepare_one(map: HeistMap, thieves: Array[int]) -> bool:
	var paths := _paths(map, thieves)
	for path: String in _ready_for_heist.keys():
		if path not in paths:
			_ready_for_heist.erase(path)
	for path in paths:
		if not _ready_for_heist.has(path):
			_ready_for_heist[path] = load(path)
			return true
	return false


static func _paths(map: HeistMap, thieves: Array[int]) -> Array[String]:
	var models: Array[String] = [map.giant, "giant_clips", map.vase_model, map.board_model, "rope", "cage", "cage_top"]
	models.append_array(map.kinds())
	if map.bed:
		models.append("blanket")
	for thief in thieves:
		models.append_array(["t%d" % thief, "t%d_clips" % thief])
	var paths: Array[String] = [map.picture, map.mesh]
	for model in models:
		paths.append(HeistFigure.MODELS + model + ".res")
	for face: String in HeistHud.FACES.values():
		paths.append("res://assets/heist/%s_%s.webp" % [map.giant, face])
	return paths


func _ready() -> void:
	size = Vector2i(64, 36)
	own_world_3d = true
	if OS.has_feature("web"):
		scaling_3d_scale = WEB_SCALE
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var scene: PackedScene = load(HEIST)
	_kept.append(scene)
	var room := scene.instantiate()
	# Only what is drawn in 3D: without its script nobody plays.
	room.set_script(null)
	for child in room.get_children():
		if not child is Node3D:
			room.remove_child(child)
			child.free()
	add_child(room)
	(room.get_node("Camera") as Camera3D).look_at_from_position(Heist.CAMERA_AT, Heist.CAMERA_TO)
	(room.get_node("Sun") as Node3D).look_at_from_position(Vector3.ZERO, -Vector3(-0.3933, 0.7429, 0.5419))
	var giant := HeistFigure.new()
	# In the browser only this one comes with the first file.
	giant.setup("giant_lounge", "giant")
	giant.play("sleep")
	giant.pose(0.0)
	_kept.append(giant.mesh)
	_kept.append(giant._clips)
	room.add_child(giant)
	for shader: Shader in [preload("res://shaders/heist_sight.gdshader"),
			preload("res://shaders/heist_hand_shadow.gdshader"), preload("res://shaders/heist_figure.gdshader")]:
		var plate := MeshInstance3D.new()
		plate.mesh = PlaneMesh.new()
		plate.material_override = HeistFigure.make_material(shader)
		plate.position.y = 1.0
		room.add_child(plate)
	# The pictures in the lobby show only once someone joins.
	var portrait := ColorRect.new()
	portrait.material = ShaderMaterial.new()
	portrait.material.shader = preload("res://shaders/portrait.gdshader")
	portrait.size = Vector2(8, 8)
	add_child(portrait)
	for i in FRAMES:
		await get_tree().process_frame
	done.emit()
	queue_free()
