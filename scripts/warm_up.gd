class_name WarmUp
extends SubViewport
## Draws a small heist once, out of sight, while the game starts. The first time a
## PC draws something it has to prepare it, and that would stutter when the heist begins.

const HEIST := "res://scenes/heist/heist.tscn"
const FRAMES := 3

signal done

## Kept, so the heist opens without loading again.
static var _kept: Array[Resource] = []


func _ready() -> void:
	size = Vector2i(64, 36)
	own_world_3d = true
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
	giant.setup("giant")
	giant.play(giant._clips.clips.keys()[0])
	giant.pose(0.0)
	_kept.append(giant.mesh)
	_kept.append(giant._clips)
	room.add_child(giant)
	for shader: Shader in [preload("res://shaders/heist_glass.gdshader"), preload("res://shaders/heist_sight.gdshader"),
			preload("res://shaders/heist_hand_shadow.gdshader"), preload("res://shaders/heist_figure.gdshader")]:
		var plate := MeshInstance3D.new()
		plate.mesh = PlaneMesh.new()
		plate.material_override = HeistFigure.make_material(shader)
		plate.position.y = 1.0
		room.add_child(plate)
	for i in FRAMES:
		await get_tree().process_frame
	done.emit()
	queue_free()
