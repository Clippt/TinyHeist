extends SceneTree
## Turns the drawn 3D models and movements into files the game can load.
## Run: godot --headless --path . -s tools/build_heist_models.gd -- <folder with .bin and .clips files>

const OUT := "res://assets/heist/models/"
const FIGURES: Array[String] = ["t0", "t1", "t2", "t3", "t4", "t5", "t6",
	"giant", "giant_lounge", "giant_chef", "giant_bath", "giant_garden"]
const ROOMS: Array[String] = ["room", "kitchen", "bathroom", "bedroom", "garden"]
const NUMBERS := 14
## Numbers are rounded to this, far too little to see, because round numbers make smaller files.
const STEP := 1.0 / 2048
## The pictures on the eyes lie so close on them that figures need finer steps.
const FINE_STEP := 1.0 / 32768


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".bin"):
			_build_mesh(folder.path_join(file), file.get_basename())
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("clips.json")))
	for figure: String in info:
		var clips := HeistClips.new()
		clips.bones = int(info[figure].bones)
		for clip: String in info[figure].clips:
			var place: Array = info[figure].clips[clip]
			clips.clips[clip] = Vector2i(int(place[0]), int(place[1]))
		var numbers := FileAccess.get_file_as_bytes(folder.path_join(figure + ".clips")).to_float32_array()
		for i in numbers.size():
			numbers[i] = snappedf(numbers[i], STEP)
		clips.numbers = numbers
		ResourceSaver.save(clips, OUT + figure + "_clips.res", ResourceSaver.FLAG_COMPRESS)
	quit()


func _build_mesh(path: String, model: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	var count := file.get_32()
	var triangles := file.get_32()
	var n := file.get_buffer(count * NUMBERS * 4).to_float32_array()
	var index := file.get_buffer(triangles * 12).to_int32_array()
	var moves := model in FIGURES
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var masks := PackedVector2Array()
	var rest := PackedByteArray()
	rest.resize(count * 8)
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in count:
		var k := i * NUMBERS
		var point := Vector3(n[k], n[k + 1], n[k + 2]).snappedf(FINE_STEP if moves else STEP)
		var normal := Vector3(n[k + 3], n[k + 4], n[k + 5])
		for axis in 3:
			rest.encode_half(i * 8 + axis * 2, point[axis])
		# The drawings have z up. For figures the bones turn them, the rest is turned here.
		points.append(point if moves else Vector3(point.x, point.z, -point.y))
		normals.append(normal if moves else Vector3(normal.x, normal.z, -normal.y))
		# Colours can be a little brighter than white, and dark ones need the finer steps.
		colors.append(Color(sqrt(clampf(n[k + 6] / 2, 0, 1)), sqrt(clampf(n[k + 7] / 2, 0, 1)), sqrt(clampf(n[k + 8] / 2, 0, 1)), roundf(n[k + 9]) / 255.0))
		masks.append(Vector2(n[k + 13], 0))
		bones.append_array([int(n[k + 10]), int(n[k + 11]), 0, 0])
		var share := snappedf(n[k + 12], 1.0 / 256)
		weights.append_array([1.0 - share, share, 0.0, 0.0])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = index
	var flags := 0
	if model not in ROOMS:
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = masks
		arrays[Mesh.ARRAY_CUSTOM0] = rest
		flags = Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	if moves:
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh: ArrayMesh
	if model in ROOMS or model.begins_with("giant"):
		mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	else:
		# Simpler shapes for when it is small on the screen, which is most of the time.
		var maker := ImporterMesh.new()
		maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "", flags)
		maker.generate_lods(60.0, 25.0, [])
		mesh = maker.get_mesh()
	ResourceSaver.save(mesh, OUT + model + ".res", ResourceSaver.FLAG_COMPRESS)
	print(model, " ", count, " points, ", triangles, " triangles")
