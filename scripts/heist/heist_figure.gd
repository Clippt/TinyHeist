class_name HeistFigure
extends MeshInstance3D
## A thief or the giant: plays movements and blends smoothly from one to the next.

const MODELS := "res://assets/heist/models/"
## Small things change to a simpler shape early: nobody sees it at their size.
const SMALL := 0.4
## The size of the random spots, the same as in the shader.
const GRAIN := 32
## The colour of each player's clothes.
const CLOTHES: Array[Vector3] = [
	Vector3(0.875, 0.062, 0.045), Vector3(0.024, 0.28, 0.80), Vector3(1.0, 0.523, 0.023), Vector3(0.046, 0.53, 0.148),
]

static var _grain: ImageTexture3D

var clip := ""
## Where the movement is, from 0 to 1.
var phase := 0.0

var _clips: HeistClips
var _skeleton: RID
var _shown: Array[Transform3D] = []
var _before: Array[Transform3D] = []
var _blend := 1.0
var _blend_time := 0.15


## Soft random spots for cloth, hair and wood, the same for everything.
static func _spots() -> ImageTexture3D:
	if not _grain:
		var random := RandomNumberGenerator.new()
		random.seed = 7
		var layers: Array[Image] = []
		for z in GRAIN:
			var spots := PackedByteArray()
			spots.resize(GRAIN * GRAIN)
			for i in range(0, spots.size(), 4):
				spots.encode_u32(i, random.randi())
			layers.append(Image.create_from_data(GRAIN, GRAIN, false, Image.FORMAT_R8, spots))
		_grain = ImageTexture3D.new()
		_grain.create(Image.FORMAT_R8, GRAIN, GRAIN, GRAIN, false, layers)
	return _grain


static func make_material(shader: Shader = preload("res://shaders/heist_figure.gdshader")) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("grain", _spots())
	material.set_shader_parameter("lamps", HeistFloor.map.lamps)
	material.set_shader_parameter("lamp_colors", HeistFloor.map.lamp_colors)
	return material


## [param model] is "t0" to "t6" for a thief or the giant in one of its outfits, which all
## move like "giant".
func setup(model: String, moves := model) -> void:
	mesh = load(MODELS + model + ".res")
	_clips = load(MODELS + moves + "_clips.res")
	material_override = make_material()
	custom_aabb = AABB(Vector3(-9, -1, -9), Vector3(18, 14, 18))
	_shown.resize(_clips.bones)
	_skeleton = RenderingServer.skeleton_create()
	RenderingServer.skeleton_allocate_data(_skeleton, _clips.bones)


func dress(thief: int, place: int) -> void:
	material_override.set_shader_parameter("cloth_drawn", CLOTHES[Thieves.DRAWN_FOR[thief]])
	material_override.set_shader_parameter("cloth", CLOTHES[place])


func _ready() -> void:
	RenderingServer.instance_attach_skeleton(get_instance(), _skeleton)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _skeleton.is_valid():
		RenderingServer.free_rid(_skeleton)


func play(new_clip: String, blend_time := 0.15) -> void:
	if new_clip == clip:
		return
	if clip != "":
		_before = _shown.duplicate()
		_blend = 0.0
		_blend_time = blend_time
	clip = new_clip


## Every movement it knows, always in the same order.
func clip_names() -> Array:
	var names := _clips.clips.keys()
	names.sort()
	return names


## Shows the movement at its phase. Loops go round, others stop at the end.
func pose(delta: float, loops := true) -> void:
	var place: Vector2i = _clips.clips[clip]
	var at := (fposmod(phase, 1.0) * place.y) if loops else clampf(phase, 0.0, 1.0) * (place.y - 1)
	var first := int(at)
	var part := at - first
	var a := _clips.frame(place.x + first % place.y)
	var b := _clips.frame(place.x + ((first + 1) % place.y if loops else mini(first + 1, place.y - 1)))
	_blend = minf(1.0, _blend + delta / _blend_time)
	var old := 1.0 - smoothstep(0.0, 1.0, _blend)
	for i in _clips.bones:
		var bone := _between(a[i], b[i], part)
		if old > 0.0:
			bone = _between(bone, _before[i], old)
		_shown[i] = bone
		RenderingServer.skeleton_bone_set_transform(_skeleton, i, bone)


## Where a point that belongs to a bone is now, in the room.
func point_on(bone: int, point: Vector3) -> Vector3:
	return get_parent_node_3d().transform * (_shown[bone] * point)


static func _between(a: Transform3D, b: Transform3D, t: float) -> Transform3D:
	return Transform3D(a.basis.x.lerp(b.basis.x, t), a.basis.y.lerp(b.basis.y, t), a.basis.z.lerp(b.basis.z, t), a.origin.lerp(b.origin, t))
