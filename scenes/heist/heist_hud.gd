class_name HeistHud
extends Control
## Everything drawn over the room: loot, noise, time, names and warnings.

const TOP := 40.0
const BAR := Rect2(610, 40, 700, 92)
const BLOCKS := 14
const HUNT_BACK := Color("7e1620", 0.94)
const HUNT_EDGE := Color("ff6a5c")
const DARK := Color("0d1030")
const FACES := {
	asleep = preload("res://assets/heist/giant_gs.webp"),
	stirring = preload("res://assets/heist/giant_gw.webp"),
	awake = preload("res://assets/heist/giant_gh.webp"),
}

var heist: Heist
var score_shown := 0.0

var _score_pop := 0.0
## Things that rise and fade: words, where, color, age.
var _pops: Array[Dictionary] = []
## Rings on the floor that show noise: where, size, age.
var _rings: Array[Dictionary] = []
var _face_material: ShaderMaterial


func pop(words: String, at: Vector3, color: Color) -> void:
	_pops.append({words = words, at = at, color = color, age = 0.0})


func ring(at: Vector2, size: float, height := 0.0) -> void:
	_rings.append({at = HeistFloor.spot(at, height + 0.1), size = size, age = 0.0})


func pop_score() -> void:
	_score_pop = 1.0


func _process(delta: float) -> void:
	score_shown = move_toward(score_shown, heist.score, maxf(200.0, absf(heist.score - score_shown) * 6.0) * delta)
	_score_pop = move_toward(_score_pop, 0.0, delta * 3.5)
	for list: Array[Dictionary] in [_pops, _rings]:
		for thing in list:
			thing.age += delta
	_pops = _pops.filter(func(thing: Dictionary) -> bool: return thing.age < 1.3)
	_rings = _rings.filter(func(thing: Dictionary) -> bool: return thing.age < 0.5)
	queue_redraw()


## Where a place in the room is on the screen.
func on_screen(place: Vector3) -> Vector2:
	return heist.camera.unproject_position(place) * (size / Vector2(heist.camera.get_viewport().get_visible_rect().size))


func _draw() -> void:
	_draw_rings()
	_draw_hole_sign()
	for loot in heist.loot:
		if loot.is_big() and not loot.stolen:
			_draw_needs(loot)
		elif loot.kind == "ring" and loot.hands() == 0 and not loot.stolen:
			_draw_worth(loot)
	_draw_giant_signs()
	for thief in heist.thieves:
		_draw_name(thief)
	for thief in heist.thieves:
		_draw_help(thief)
	_draw_climb()
	_draw_pops()
	_draw_score()
	if heist.giant.is_hunting():
		_draw_hunt()
	else:
		_draw_noise()
	_draw_clock()


func _draw_rings() -> void:
	for thing in _rings:
		var part: float = thing.age / 0.5
		var center := on_screen(thing.at)
		draw_set_transform(center, 0.0, Vector2(1.0, 0.52))
		draw_arc(Vector2.ZERO, lerpf(20.0, thing.size, part), 0, TAU, 40, Color(1, 1, 1, 0.55 * (1.0 - part)), 5.0, true)
	draw_set_transform(Vector2.ZERO)


## An arrow over the mouse hole while someone carries loot, and the way out when all are home.
func _draw_hole_sign() -> void:
	var over := on_screen(HeistFloor.spot(HeistFloor.HOLE, 3.5))
	if heist.can_leave():
		_draw_hold(over - Vector2(-40, 40), heist.leaving, "Hold to leave", heist.thieves[0].device)
		return
	if not heist.thieves.any(func(thief: HeistThief) -> bool: return thief.loot != null and thief.loot.is_lifted()):
		return
	var tip := over + Vector2(0, -8 + 9 * sin(Time.get_ticks_msec() * 0.007))
	for shape: Array in [[Palette.INK, 7.0], [Palette.GOLD, 0.0]]:
		var grow: float = shape[1]
		var points := PackedVector2Array([
			tip + Vector2(0, grow * 1.5), tip + Vector2(-32 - grow * 1.6, -34 - grow * 0.6), tip + Vector2(-13 - grow, -34 - grow * 0.6),
			tip + Vector2(-13 - grow, -66 - grow), tip + Vector2(13 + grow, -66 - grow), tip + Vector2(13 + grow, -34 - grow * 0.6),
			tip + Vector2(32 + grow * 1.6, -34 - grow * 0.6)])
		draw_colored_polygon(points, shape[0])


## One dot for each thief it needs, in the colour of whoever holds on, and what it is worth.
func _draw_needs(loot: HeistLoot) -> void:
	var needs := loot.needs()
	var width := 26.0 + needs * 40 + 90
	var center := on_screen(loot.position + Vector3(0, 0.3, 0)) + Vector2(0, -92 if loot.kind == "watch" else -104)
	if loot.hands() > 0:
		center.y -= 66
	center.x = clampf(center.x, width / 2 + 10, size.x - width / 2 - 10)
	Paint.pill(self, Rect2(center.x - width / 2, center.y - 28, width, 56), Color(Palette.INK, 0.9))
	var hands := loot.carriers.filter(func(thief: HeistThief) -> bool: return thief != null)
	for i in needs:
		var dot := Vector2(center.x - width / 2 + 33 + i * 40, center.y)
		draw_circle(dot, 14, Thieves.COLORS[hands[i].place] if i < hands.size() else Palette.INK_PALE, true, -1, true)
		draw_circle(dot, 14, Color.WHITE, false, 3.5, true)
	Paint.text(self, Rect2(center.x - 200, center.y - 28, width / 2 + 180, 56), str(loot.rules().value), 40, Palette.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_worth(loot: HeistLoot) -> void:
	var center := on_screen(loot.position + Vector3(0, 0.4, 0)) + Vector2(0, -52)
	Paint.pill(self, Rect2(center.x - 48, center.y - 24, 96, 48), Color(Palette.INK, 0.9))
	Paint.text(self, Rect2(center.x - 48, center.y - 24, 96, 48), str(loot.rules().value), 36, Palette.GOLD)


## The button to climb with, for a thief beside a free rope.
func _draw_climb() -> void:
	for thief in heist.thieves:
		var rope := heist.rope_for(thief)
		if rope != -1:
			_draw_hold(on_screen(HeistFloor.spot(HeistFloor.ROPES[rope], 0.0)) + Vector2(0, 74), 0.0, "Climb", thief.device)


func _draw_name(thief: HeistThief) -> void:
	var over := on_screen(HeistFloor.spot(thief.at, 0.05 + thief.height + HeistThief.HEIGHTS[thief.thief])) + Vector2(0, -22)
	if thief.state == HeistThief.State.TRAPPED:
		over = on_screen(HeistFloor.spot(thief.at, thief.height + 3.2)) + Vector2(0, -24)
	var color := Thieves.COLORS[thief.place]
	draw_colored_polygon([over + Vector2(-11, 14), over + Vector2(11, 14), over + Vector2(0, 31)], Color.WHITE)
	Paint.pill(self, Rect2(over.x - 37, over.y - 24, 74, 44), Color.WHITE)
	Paint.pill(self, Rect2(over.x - 33, over.y - 20, 66, 36), color)
	Paint.text(self, Rect2(over.x - 40, over.y - 21, 80, 36), "P%d" % (thief.place + 1), 28, Thieves.TEXT_COLORS[thief.place])
	if thief.hunted:
		var beat := 1.0 + 0.12 * absf(sin(Time.get_ticks_msec() * 0.008))
		_draw_sign(over + Vector2(0, -80), beat, "!", Palette.RED)


func _draw_help(thief: HeistThief) -> void:
	if thief.state != HeistThief.State.TRAPPED:
		return
	var over := on_screen(HeistFloor.spot(thief.at, thief.height + 3.2)) + Vector2(0, -98)
	if heist.thieves.size() == 1:
		_draw_hold(over, thief.freedom, "Shake left and right!", thief.device, true)
	else:
		var friend := heist.thieves.filter(func(other: HeistThief) -> bool: return other.freeing == thief)
		_draw_hold(over, thief.freedom, "Hold to free", friend[0].device if friend else heist.shown_device())


## A button to hold, with a gold ring that fills up.
func _draw_hold(center: Vector2, done: float, words: String, device: int, shake := false) -> void:
	var button := "Arrows" if shake else button_for(device)
	var button_width := Paint.button_width(button, 25)
	var width := Paint.text_width(words, 38) + button_width + 74
	center.x = clampf(center.x, width / 2 + 10, size.x - width / 2 - 10)
	center.y = maxf(center.y, 190)
	var rect := Rect2(center.x - width / 2, center.y - 40, width, 80)
	Paint.pill(self, rect.grow(4), Color.WHITE)
	Paint.pill(self, rect, Palette.INK)
	var middle := Vector2(rect.position.x + 26 + button_width / 2, center.y)
	Paint.button(self, middle - Vector2(button_width / 2, 0), button, 25)
	if shake:
		draw_rect(Rect2(rect.position.x + 40, rect.end.y - 13, (width - 80) * done, 6), Palette.GOLD)
	elif done > 0.0:
		draw_arc(middle, 33, -PI / 2, -PI / 2 + TAU * minf(done, 1.0), 40, Palette.GOLD, 8, true)
	Paint.text(self, Rect2(rect.position.x + button_width + 48, rect.position.y, width, 80), words, 38, Palette.CREAM, HORIZONTAL_ALIGNMENT_LEFT)


static func button_for(device: int) -> String:
	if device >= 0:
		return InputDevice.button_name("A", device)
	return "Space" if device == Players.KEYBOARD_SPACE else "Enter"


## Zzz while it sleeps, and a question mark while it looks around.
func _draw_giant_signs() -> void:
	var giant := heist.giant
	var head := on_screen(giant.position + Vector3(0, 9.2, 0)) + Vector2(110, 60)
	if giant.state == HeistGiant.State.ASLEEP:
		var now := Time.get_ticks_msec() / 1000.0
		for i in 3:
			var part := fposmod(now / 2.6 + i / 3.0, 1.0)
			var at := head + Vector2(24 + part * 90 + 10 * sin(part * 7), -part * 100)
			var font_size := int(34 + 30 * part)
			draw_string_outline(Paint.default_font(), at, "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 12, Color(Palette.INK, 0.8 * sin(part * PI)))
			draw_string(Paint.default_font(), at, "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(Palette.CREAM, sin(part * PI)))
	elif giant.state in [HeistGiant.State.WAKING, HeistGiant.State.LOOKING, HeistGiant.State.SEARCHING] or (giant.state == HeistGiant.State.RISING and not giant.is_hunting()):
		# Below the messages, where it stays in sight.
		_draw_sign(Vector2(head.x + 30, maxf(head.y + 40, 330.0)), 1.25, "?", Color("e08a1e"))


func _draw_sign(center: Vector2, grow: float, mark: String, color: Color) -> void:
	draw_colored_polygon([center + Vector2(-11, 36) * grow, center + Vector2(11, 36) * grow, center + Vector2(0, 56) * grow], Color.WHITE)
	draw_circle(center, 40 * grow, Color.WHITE, true, -1, true)
	draw_circle(center, 34 * grow, color, true, -1, true)
	Paint.text(self, Rect2(center - Vector2(40, 40) * grow, Vector2(80, 80) * grow), mark, int(56 * grow), Color.WHITE)


func _draw_pops() -> void:
	for thing in _pops:
		var part: float = thing.age / 1.3
		var at := on_screen(thing.at) - Vector2(0, 90 * part)
		var grow := minf(1.0, thing.age / 0.12)
		var font_size := int(74 * grow) + 1
		var width := Paint.text_width(thing.words, font_size)
		at.x = clampf(at.x - width / 2, 20, size.x - width - 20)
		var alpha := 1.0 - smoothstep(0.65, 1.0, part)
		draw_string_outline(Paint.default_font(), at, thing.words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 20, Color(Palette.INK, alpha))
		draw_string(Paint.default_font(), at, thing.words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(thing.color, alpha))


func _draw_score() -> void:
	var words := str(roundi(score_shown))
	var width := Paint.text_width(words, 62) + 142
	Paint.pill(self, Rect2(48, TOP, width, 92), Color(Palette.INK, 0.88))
	draw_coin(self, Vector2(100, TOP + 45), 31 * (1.0 + 0.25 * _score_pop))
	Paint.text(self, Rect2(146, TOP, width, 92), words, 62, Palette.CREAM, HORIZONTAL_ALIGNMENT_LEFT)


static func draw_coin(canvas: CanvasItem, center: Vector2, radius: float) -> void:
	canvas.draw_circle(center + Vector2(0, radius * 0.1), radius, Color("a8650e"), true, -1, true)
	canvas.draw_circle(center, radius, Palette.GOLD, true, -1, true)
	canvas.draw_circle(center, radius * 0.74, Color("e89a1e"), false, radius * 0.13, true)
	var star := PackedVector2Array()
	for i in 10:
		star.append(center + Vector2.from_angle(-PI / 2 + i * PI / 5) * radius * (0.46 if i % 2 == 0 else 0.2))
	canvas.draw_colored_polygon(star, Color("e89a1e"))


func _draw_clock() -> void:
	var left := ceili(heist.time_left)
	var hurry := left <= 30
	var beat := hurry and fmod(heist.time_left, 1.0) > 0.7
	Paint.pill(self, Rect2(1636, TOP, 236, 92).grow(4 if beat else 0), Palette.RED if hurry else Color(Palette.INK, 0.88))
	var center := Vector2(1688, TOP + 46)
	draw_circle(center, 27, Palette.CREAM, false, 7, true)
	draw_polyline([center + Vector2(0, -15), center, center + Vector2(11, 6)], Palette.CREAM, 6, true)
	Paint.text(self, Rect2(1700, TOP, 146, 92), "%d:%02d" % [left / 60, left % 60], 58, Palette.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_noise() -> void:
	var noise := heist.noise
	var awake := heist.giant.is_awake()
	var shake := sin(Time.get_ticks_msec() * 0.05) * 5.0 * smoothstep(0.75, 1.0, noise) if not awake else 0.0
	draw_set_transform(Vector2(shake, 0))
	Paint.pill(self, BAR, Color(Palette.INK, 0.88))
	Paint.text(self, Rect2(BAR.position.x + 34, TOP, 200, 92), "Noise", 46, Palette.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	var trough := Rect2(BAR.position.x + 190, TOP + 28, BAR.size.x - 310, 36)
	Paint.pill(self, trough, DARK)
	var step := (trough.size.x - 12) / BLOCKS
	for i in BLOCKS:
		var block := Rect2(trough.position.x + 8 + i * step, trough.position.y + 6, step - 5, 24)
		Paint.pill(self, block, Palette.INK_LIGHT, 7)
		var fill := clampf(noise * BLOCKS - i, 0.0, 1.0)
		if fill > 0.0:
			var color := Palette.GREEN if i < 7 else Palette.GOLD if i < 11 else Palette.RED
			Paint.pill(self, block, Color(color, 0.35 + 0.65 * fill), 7)
	var face := "awake" if awake and heist.giant.state != HeistGiant.State.GOING_BACK else "stirring" if noise >= HeistRules.NOISE_STIR else "asleep"
	_draw_face(face, Palette.GREEN if noise < 0.5 else Palette.GOLD if noise < 0.8 else Palette.RED)
	draw_set_transform(Vector2.ZERO)


func _draw_hunt() -> void:
	Paint.pill(self, BAR.grow(5), HUNT_EDGE)
	Paint.pill(self, BAR, HUNT_BACK.darkened(0.1))
	Paint.text(self, Rect2(BAR.position.x + 36, TOP, 200, 92), "Hide!", 50, Palette.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	var trough := Rect2(BAR.position.x + 190, TOP + 28, BAR.size.x - 310, 36)
	Paint.pill(self, trough, Color("3a0a12"))
	var left := heist.giant.hunt_left
	Paint.pill(self, Rect2(trough.position + Vector2(5, 5), Vector2(maxf(26, (trough.size.x - 10) * left / HeistRules.HUNT_TIME), 26)), HUNT_EDGE)
	Paint.text(self, trough, "%d s" % ceili(left), 34, Color.WHITE)
	_draw_face("awake", HUNT_EDGE, 5.0 * absf(sin(Time.get_ticks_msec() * 0.006)))


func _draw_face(face: String, edge: Color, grow := 0.0) -> void:
	var center := Vector2(BAR.end.x - 56, TOP + 46)
	var radius := 54.0 + grow
	var points := PackedVector2Array()
	var places := PackedVector2Array()
	for i in 48:
		var way := Vector2.from_angle(TAU * i / 48)
		points.append(center + way * radius)
		places.append(Vector2(0.5, 0.5) + way * 0.5)
	draw_colored_polygon(points, Color.WHITE, places, FACES[face])
	draw_circle(center, radius, edge, false, 7, true)
