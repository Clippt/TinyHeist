class_name HeistResult
extends CanvasLayer
## What the team stole, shown in the den behind the mouse hole.

const NAMES := {"coin": "Coins", "cookie": "Cookies", "soap": "Soap", "sock": "Socks", "berry": "Berries",
	"trophy": "Trophy", "cupcake": "Cupcake", "perfume": "Perfume", "ring": "Ring", "apple": "Apple",
	 "watch": "Watches", "phone": "Phone", "spoon": "Spoons", "cheese": "Cheese",
	"brush": "Brushes", "duck": "Duck", "key": "Keys", "jewels": "Jewels", "carrot": "Carrots", "can": "Can"}
const DEN_LAMPS: Array[Vector4] = [Vector4(-5, 4, 1, 14), Vector4(5, 5, 0, 14), Vector4(0, 6.5, -3.5, 9)]
const DEN_COLORS: Array[Vector3] = [Vector3(2.4, 1.4, 0.5), Vector3(2.2, 1.2, 0.45), Vector3(1.6, 1.0, 0.5)]

var _figures: Array[HeistFigure] = []
## Kept, because a picture is only drawn after its turn.
var _pictures := {}

var _happy := true
var _heist: Heist
var _count := 0.0

@onready var _panel: Control = %Panel


func _ready() -> void:
	hide()
	set_process(false)
	_panel.draw.connect(_draw_panel)
	%Again.pressed.connect(_go.bind("res://scenes/heist/heist.tscn"))
	%NextRoom.pressed.connect(_go_to_next_room)
	%Maps.pressed.connect(_go.bind("res://scenes/maps/map_screen.tscn"))


func open(heist: Heist, reason: Heist.End) -> void:
	_heist = heist
	# The first goal is what the heist is about. The others are extra.
	_happy = heist.map.goals[0].state(heist) == HeistGoal.State.DONE
	%Title.text = heist.map.title + " done" if _happy else "Not enough loot" if heist.score > 0 else "Nothing stolen"
	%Goals.heist = heist
	%Outcome.text = _outcome(reason)
	%NextRoom.text = "Next: %s" % heist.map.next().title.to_lower()
	_build_den()
	# The room is covered now. Only the den is drawn, and only now it gets a picture to draw on.
	get_tree().root.disable_3d = true
	(%Den.get_parent() as SubViewportContainer).stretch = true
	%Den.msaa_3d = Viewport.MSAA_2X if OS.has_feature("web") else Viewport.MSAA_4X
	%Den.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	show()
	set_process(true)
	# Someone may still be holding the grab button.
	%Menu.hide()
	get_tree().create_timer(0.7).timeout.connect(func() -> void:
		%Menu.show()
		(%NextRoom if _happy else %Again).grab_focus())
	(%WinSound if _happy else %LoseSound).play()


func _outcome(reason: Heist.End) -> String:
	match reason:
		Heist.End.ALL_STOLEN:
			return "You stole everything!"
		Heist.End.ALL_CAUGHT:
			return "The giant caught everyone" if _heist.thieves.size() > 1 else "You stay locked up"
		Heist.End.TIME_UP:
			return "Time ran out"
	var left := _heist.thieves.filter(func(thief: HeistThief) -> bool: return thief.state != HeistThief.State.FREE)
	if left.is_empty():
		return "You all got out" if _heist.thieves.size() > 1 else "You got out"
	return "%s stayed behind" % " and ".join(left.map(func(thief: HeistThief) -> String: return "P%d" % (thief.place + 1)))


## The players' own thieves cheer in front of the picture of the den.
func _build_den() -> void:
	var camera: Camera3D = %DenCamera
	camera.look_at_from_position(Vector3(0, 2.2, 13.2), Vector3(0, 1.35, -2))
	var count := _heist.thieves.size()
	for i in count:
		var thief := _heist.thieves[i]
		var figure := HeistFigure.new()
		figure.setup("t%d" % thief.thief)
		figure.dress(thief.thief, thief.place)
		var look: ShaderMaterial = figure.material_override
		look.set_shader_parameter("lamps", DEN_LAMPS)
		look.set_shader_parameter("lamp_colors", DEN_COLORS)
		look.set_shader_parameter("sun", Vector3(0.55, 0.45, 0.45))
		look.set_shader_parameter("shade_high", Vector3(0.34, 0.24, 0.22))
		%Den.add_child(figure)
		figure.position = Vector3(-2.9 + (i - (count - 1) / 2.0) * 1.75, 0.05, 2.7 - 0.3 * (i % 2))
		figure.rotation.y = -PI / 2 + 0.28 - 0.1 * i
		figure.phase = i * 0.27
		figure.play("cheer" if _happy and thief.state == HeistThief.State.FREE else "sad")
		_figures.append(figure)
		var shadow := MeshInstance3D.new()
		shadow.mesh = PlaneMesh.new()
		shadow.material_override = ShaderMaterial.new()
		shadow.material_override.shader = preload("res://shaders/heist_spot.gdshader")
		%Den.add_child(shadow)
		shadow.position = figure.position + Vector3(0.12, -0.03, 0)


func _process(delta: float) -> void:
	_count = minf(1.0, _count + delta / 1.1)
	for figure in _figures:
		figure.phase += delta * (1.1 if figure.clip == "cheer" else 0.4)
		figure.pose(delta)
	_panel.queue_redraw()


func _draw_panel() -> void:
	if not _heist:
		return
	var top := 200.0
	for kind: String in _heist.map.kinds():
		var row := Rect2(44, top, _panel.size.x - 88, 74)
		Paint.pill(_panel, row, Color("2f3670"), 26)
		_draw_icon(kind, row.position + Vector2(58, 37))
		var many: int = _heist.stolen[kind]
		Paint.text(_panel, Rect2(row.position.x + 114, top, 260, 74), NAMES[kind], 46, Palette.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
		Paint.text(_panel, Rect2(row.position.x + 320, top, 120, 74), "x %d" % many, 42, Color("aab2f0"), HORIZONTAL_ALIGNMENT_LEFT)
		Paint.text(_panel, Rect2(row.position.x, top, row.size.x - 30, 74), str(many * HeistRules.LOOT[kind].value), 48, Palette.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		top += 81
	Paint.text(_panel, Rect2(60, top + 24, 300, 110), "Total", 66, Palette.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	var total := str(roundi(_heist.score * _count))
	Paint.text(_panel, Rect2(60, top + 24, _panel.size.x - 134, 110), total, 84, Palette.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	HeistHud.draw_coin(_panel, Vector2(_panel.size.x - 124 - Paint.text_width(total, 84), top + 80), 34)


func _draw_icon(kind: String, center: Vector2) -> void:
	var picture := "res://assets/heist/loot_%s.webp" % kind
	if ResourceLoader.exists(picture):
		if not _pictures.has(kind):
			_pictures[kind] = load(picture)
		_panel.draw_texture_rect(_pictures[kind], Rect2(center - Vector2(32, 32), Vector2(64, 64)), false)
		return
	match kind:
		"coin":
			HeistHud.draw_coin(_panel, center, 29)
		"ring":
			_panel.draw_circle(center + Vector2(0, 8), 18, Palette.GOLD, false, 7, true)
			_panel.draw_colored_polygon([center + Vector2(-15, -22), center + Vector2(15, -22), center + Vector2(20, -15), center + Vector2(0, 2), center + Vector2(-20, -15)], Color("8fe6ff"))
		"watch":
			_panel.draw_circle(center - Vector2(0, 28), 6, Color("e89a1e"), false, 4, true)
			_panel.draw_circle(center + Vector2(0, 3), 25, Palette.GOLD, true, -1, true)
			_panel.draw_circle(center + Vector2(0, 3), 18.5, Palette.CREAM, true, -1, true)
			_panel.draw_polyline([center + Vector2(0, -9), center + Vector2(0, 3), center + Vector2(9, 7)], Palette.INK, 4, true)
		"spoon":
			_panel.draw_line(center + Vector2(4, 0), center + Vector2(27, 0), Color("b9c2d8"), 8, true)
			_panel.draw_circle(center + Vector2(28, 0), 6, Palette.RED, true, -1, true)
			_panel.draw_set_transform(center + Vector2(-12, 0), 0.0, Vector2(1.0, 0.72))
			_panel.draw_circle(Vector2.ZERO, 20, Color("dfe5f2"), true, -1, true)
			_panel.draw_circle(Vector2.ZERO, 14, Color("b9c2d8"), true, -1, true)
			_panel.draw_set_transform(Vector2.ZERO)
		"cheese":
			_panel.draw_colored_polygon([center + Vector2(-28, 4), center + Vector2(20, -22), center + Vector2(28, 4)], Color("ffd95a"))
			_panel.draw_rect(Rect2(center + Vector2(-28, 4), Vector2(56, 20)), Palette.GOLD)
			for hole: Vector3 in [Vector3(-14, 14, 5), Vector3(6, 11, 4), Vector3(18, 17, 3.5), Vector3(12, -7, 4)]:
				_panel.draw_circle(center + Vector2(hole.x, hole.y), hole.z, Color("e08a1e"), true, -1, true)
		"brush":
			_panel.draw_line(center + Vector2(-8, 6), center + Vector2(28, 6), Color("3fb3c8"), 8, true)
			Paint.pill(_panel, Rect2(center + Vector2(-30, 1), Vector2(26, 10)), Color("3fb3c8"), 5)
			for i in 4:
				_panel.draw_line(center + Vector2(-26 + i * 6, 1), center + Vector2(-26 + i * 6, -11), Palette.CREAM, 4.5, true)
		"key":
			_panel.draw_circle(center + Vector2(-15, 0), 11, Palette.GOLD, false, 7, true)
			_panel.draw_line(center + Vector2(-3, 0), center + Vector2(28, 0), Palette.GOLD, 7, true)
			_panel.draw_line(center + Vector2(15, 0), center + Vector2(15, 12), Palette.GOLD, 6, true)
			_panel.draw_line(center + Vector2(25, 0), center + Vector2(25, 12), Palette.GOLD, 6, true)
		"carrot":
			for end: Vector2 in [Vector2(28, -16), Vector2(31, -5), Vector2(20, -21)]:
				_panel.draw_line(center + Vector2(11, -6), center + end, Color("57b34e"), 6, true)
			_panel.draw_circle(center + Vector2(9, -4), 9.5, Color("f0782a"), true, -1, true)
			_panel.draw_colored_polygon([center + Vector2(5, -13), center + Vector2(13, 5), center + Vector2(-28, 16)], Color("f0782a"))
		"duck":
			_panel.draw_colored_polygon([center + Vector2(-28, -6), center + Vector2(0, 4), center + Vector2(-18, 16)], Color("ffc928"))
			_panel.draw_set_transform(center + Vector2(-2, 11), 0.0, Vector2(1.0, 0.6))
			_panel.draw_circle(Vector2.ZERO, 23, Color("ffc928"), true, -1, true)
			_panel.draw_set_transform(Vector2.ZERO)
			_panel.draw_circle(center + Vector2(10, -11), 13, Color("ffc928"), true, -1, true)
			Paint.pill(_panel, Rect2(center + Vector2(20, -12), Vector2(12, 7)), Color("f0782a"), 3)
			_panel.draw_circle(center + Vector2(14, -14), 2.6, Palette.INK, true, -1, true)
		"jewels":
			Paint.pill(_panel, Rect2(center + Vector2(-24, -24), Vector2(48, 24)), Color("5d2f80"), 8)
			for gem: Vector3 in [Vector3(-14, 0, 0), Vector3(-1, -4, 1), Vector3(12, 0, 2)]:
				_panel.draw_circle(center + Vector2(gem.x, gem.y), 8, [Palette.RED, Palette.GOLD, Color("8fe6ff")][int(gem.z)], true, -1, true)
			Paint.pill(_panel, Rect2(center + Vector2(-26, 2), Vector2(52, 23)), Color("8a4ab3"), 5)
			_panel.draw_circle(center + Vector2(0, 12), 5, Palette.GOLD, true, -1, true)
		"can":
			_panel.draw_circle(center + Vector2(-18, 4), 10, Palette.GOLD, false, 5, true)
			_panel.draw_line(center + Vector2(8, 14), center + Vector2(26, -10), Color("3f9fc8"), 7, true)
			_panel.draw_line(center + Vector2(20, -15), center + Vector2(31, -6), Palette.GOLD, 6, true)
			Paint.pill(_panel, Rect2(center + Vector2(-17, -12), Vector2(30, 34)), Color("3f9fc8"), 5)
		"phone":
			Paint.pill(_panel, Rect2(center - Vector2(16, 28), Vector2(32, 56)), Color("5a6299"), 7)
			Paint.pill(_panel, Rect2(center - Vector2(12, 23), Vector2(24, 46)), Color("4e8bff"), 3)


func _go_to_next_room() -> void:
	if not SceneChanger.busy:
		Online.choose_map(_heist.map.next())
		_go("res://scenes/heist/heist.tscn")


func _go(path: String) -> void:
	if SceneChanger.busy:
		return
	%PickSound2.play()
	await SceneChanger.go_to(path)
