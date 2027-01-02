class_name HeistHud
extends Control
## Everything drawn over the room: loot, noise, time, names and warnings.

const TOP := 40.0
const BAR := Rect2(610, 40, 700, 92)
const BLOCKS := 14
const TROUGH := Rect2(800, 68, 390, 36)
const HUNT_BACK := Color("7e1620", 0.94)
const HUNT_EDGE := Color("ff6a5c")
const DARK := Color("0d1030")
const FACES := {asleep = "gs", stirring = "gw", awake = "gh"}

## From back to front.
enum Layer { RINGS, ROOM, NAMES, HELP, BAR, FACE }

## The goals show this long at the start, and this long again when one of them changes.
const GOALS_FIRST := 14.0
const GOALS_AGAIN := 5.0
const GOALS_SIZE := 30

var heist: Heist
var score_shown := 0.0

var _score_pop := 0.0
## The giant dressed for this room.
var _faces := {}
## Things that rise and fade: words, where, color, age.
var _pops: Array[Dictionary] = []
## Rings on the floor that show noise: where, size, age.
var _rings: Array[Dictionary] = []
var _layers: Array[Node2D] = []
var _parts := {}
var _goals_left := GOALS_FIRST
var _goals_seen := 0.0
var _goal_states: Array = []
var _goal_counts: Array = []


func pop(words: String, at: Vector3, color: Color) -> void:
	_pops.append({words = words, at = at, color = color, age = 0.0})


func ring(at: Vector2, size: float, height := 0.0) -> void:
	_rings.append({at = HeistFloor.spot(at, height + 0.1), size = size, age = 0.0})


func pop_score() -> void:
	_score_pop = 1.0


func _ready() -> void:
	for face: String in FACES:
		_faces[face] = load("res://assets/heist/%s_%s.webp" % [HeistFloor.map.giant, FACES[face]])
	for layer in Layer.values():
		var holder := Node2D.new()
		add_child(holder)
		_layers.append(holder)
	_layers[Layer.RINGS].draw.connect(_draw_rings)


func _process(delta: float) -> void:
	score_shown = move_toward(score_shown, heist.score, maxf(200.0, absf(heist.score - score_shown) * 6.0) * delta)
	_watch_goals(delta)
	_score_pop = move_toward(_score_pop, 0.0, delta * 3.5)
	var had_rings := not _rings.is_empty()
	for list: Array[Dictionary] in [_pops, _rings]:
		for thing in list:
			thing.age += delta
	_pops = _pops.filter(func(thing: Dictionary) -> bool: return thing.age < 1.3)
	_rings = _rings.filter(func(thing: Dictionary) -> bool: return thing.age < 0.5)
	if had_rings or _rings:
		_layers[Layer.RINGS].queue_redraw()
	for part: HudPart in _parts.values():
		part.used = false
	_show_everything()
	for part: HudPart in _parts.values():
		part.visible = part.used


## Where a place in the room is on the screen.
func on_screen(place: Vector3) -> Vector2:
	return heist.camera.unproject_position(place) * (size / Vector2(heist.camera.get_viewport().get_visible_rect().size))


## The part with this name, made the first time it is needed.
func _part(layer: Layer, id: String) -> HudPart:
	if not _parts.has(id):
		_parts[id] = HudPart.new()
		_layers[layer].add_child(_parts[id])
	return _parts[id]


func _show_everything() -> void:
	_show_hole_sign()
	for i in heist.loot.size():
		var loot := heist.loot[i]
		if loot.is_big() and not loot.stolen:
			_show_needs(loot, i)
		elif loot.kind == heist.map.treasure_kind and loot.hands() == 0 and not loot.stolen:
			_show_worth(loot, i)
	_show_giant_signs()
	for thief in heist.thieves:
		if thief.gone:
			continue
		_show_name(thief)
		if heist.is_mine(thief):
			_show_help(thief)
	_show_climb()
	_show_cage()
	_show_pops()
	_show_score()
	_show_goals()
	if heist.giant.is_hunting():
		_show_hunt()
	else:
		_show_noise()
	_show_clock()


func _draw_rings() -> void:
	var canvas := _layers[Layer.RINGS]
	for thing in _rings:
		var part: float = thing.age / 0.5
		canvas.draw_set_transform(on_screen(thing.at), 0.0, Vector2(1.0, 0.52))
		canvas.draw_arc(Vector2.ZERO, lerpf(20.0, thing.size, part), 0, TAU, 40, Color(1, 1, 1, 0.55 * (1.0 - part)), 5.0, true)


## An arrow over the mouse hole while someone carries loot, and the way out when all are home.
func _show_hole_sign() -> void:
	var over := on_screen(HeistFloor.spot(HeistFloor.map.hole, 3.5))
	if heist.can_leave():
		_show_hold("leave", over - Vector2(-40, 40), heist.leaving, "Hold to leave", heist.shown_device())
		return
	if not heist.thieves.any(func(thief: HeistThief) -> bool: return thief.loot != null and thief.loot.is_lifted()):
		return
	_part(Layer.ROOM, "arrow").show_as(true, over + Vector2(0, -8 + 9 * sin(Time.get_ticks_msec() * 0.007)), _paint_arrow)


func _paint_arrow(canvas: CanvasItem) -> void:
	for shape: Array in [[Palette.INK, 7.0], [Palette.GOLD, 0.0]]:
		var grow: float = shape[1]
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(0, grow * 1.5), Vector2(-32 - grow * 1.6, -34 - grow * 0.6), Vector2(-13 - grow, -34 - grow * 0.6),
			Vector2(-13 - grow, -66 - grow), Vector2(13 + grow, -66 - grow), Vector2(13 + grow, -34 - grow * 0.6),
			Vector2(32 + grow * 1.6, -34 - grow * 0.6)]), shape[0])


## One dot for each thief it needs, in the colour of whoever holds on, and what it is worth.
func _show_needs(loot: HeistLoot, index: int) -> void:
	var needs := loot.needs()
	var width := 26.0 + needs * 40 + 90
	var center := on_screen(loot.position + Vector3(0, 0.3, 0)) + Vector2(0, -92 if loot.carriers.size() == 2 else -104)
	if loot.hands() > 0:
		center.y -= 66
	center.x = clampf(center.x, width / 2 + 10, size.x - width / 2 - 10)
	var places := []
	for thief in loot.carriers:
		if thief != null:
			places.append(thief.place)
	_part(Layer.ROOM, "needs%d" % index).show_as([needs, places], center, _paint_needs.bind(needs, places, width, loot.rules().value))


func _paint_needs(canvas: CanvasItem, needs: int, places: Array, width: float, value: int) -> void:
	var shapes := Shapes.new().pill(Rect2(-width / 2, -28, width, 56), Color(Palette.INK, 0.9))
	for i in needs:
		var dot := Vector2(-width / 2 + 33 + i * 40, 0)
		shapes.circle(dot, 15.75, Color.WHITE)
		shapes.circle(dot, 12.25, Thieves.COLORS[places[i]] if i < places.size() else Palette.INK_PALE)
	shapes.draw(canvas)
	Paint.text(canvas, Rect2(-200, -28, width / 2 + 180, 56), str(value), 40, Palette.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)


func _show_worth(loot: HeistLoot, index: int) -> void:
	var value: int = loot.rules().value
	_part(Layer.ROOM, "worth%d" % index).show_as(value, on_screen(loot.position + Vector3(0, 0.4, 0)) + Vector2(0, -52),
			func(canvas: CanvasItem) -> void:
				Paint.pill(canvas, Rect2(-48, -24, 96, 48), Color(Palette.INK, 0.9))
				Paint.text(canvas, Rect2(-48, -24, 96, 48), str(value), 36, Palette.GOLD))


## The button to climb with, for a thief beside a free rope.
func _show_climb() -> void:
	for thief in heist.thieves:
		var rope := heist.rope_for(thief)
		if rope != -1 and heist.is_mine(thief):
			_show_hold("climb%d" % thief.place, on_screen(HeistFloor.spot(HeistFloor.map.ropes[rope], 0.0)) + Vector2(0, 74), 0.0, "Climb", thief.device)


func _show_name(thief: HeistThief) -> void:
	var over := on_screen(HeistFloor.spot(thief.at, 0.05 + thief.height + HeistThief.HEIGHTS[thief.thief])) + Vector2(0, -22)
	if thief.state in [HeistThief.State.CAGED, HeistThief.State.OUT]:
		over = _over_cage() + Vector2((heist.cage.prisoners.find(thief) - (heist.cage.prisoners.size() - 1) / 2.0) * 84, -24)
	var out := thief.state == HeistThief.State.OUT
	_part(Layer.NAMES, "name%d" % thief.place).show_as(out, over, _paint_name.bind(thief.place, out))
	if thief.hunted:
		var beat := 1.0 + 0.12 * absf(sin(Time.get_ticks_msec() * 0.008))
		_show_sign("hunted%d" % thief.place, over + Vector2(0, -80), beat, "!", Palette.RED)


func _paint_name(canvas: CanvasItem, place: int, out: bool) -> void:
	canvas.draw_colored_polygon([Vector2(-11, 14), Vector2(11, 14), Vector2(0, 31)], Color.WHITE)
	Shapes.new().pill(Rect2(-37, -24, 74, 44), Color.WHITE).pill(Rect2(-33, -20, 66, 36), Color("6a6f94") if out else Thieves.COLORS[place]).draw(canvas)
	Paint.text(canvas, Rect2(-40, -21, 80, 36), "P%d" % (place + 1), 28, Color.WHITE if out else Thieves.TEXT_COLORS[place])


## What a thief can do with a friend, until it has done it, and how to get out of a friend's arms.
func _show_help(thief: HeistThief) -> void:
	var over := on_screen(HeistFloor.spot(thief.at, thief.height)) + Vector2(0, 74)
	if thief.held_by and thief.held_by.hold_time > HeistRules.TAP_TIME * 2:
		_show_hold("held%d" % thief.place, over, thief.freedom, "Shake free", thief.device, true)
	elif thief.holds < 2 and _can_learn_push(thief) and not heist.can_open_cage(thief) and heist.rope_for(thief) == -1 and not heist.giant.is_awake():
		_show_hold("push%d" % thief.place, over, 0.0, "Tap: push   Hold: drag", thief.device)


## Two thieves side by side share one sign.
func _can_learn_push(thief: HeistThief) -> bool:
	var friend := heist.friend_for(thief)
	return friend != null and not (friend.place < thief.place and friend.holds < 2 and heist.friend_for(friend) == thief)


func _over_cage() -> Vector2:
	return on_screen(HeistFloor.spot(heist.cage.at, 4.4))


## How to open the cage, and how long there still is to do it.
func _show_cage() -> void:
	var waiting := heist.cage.waiting()
	if waiting.is_empty():
		return
	var over := _over_cage()
	var left := heist.cage.time_left()
	if heist.thieves.size() == 1:
		_show_hold("cage", over + Vector2(0, -98), heist.cage.freedom, "Shake left and right!", waiting[0].device, true)
	else:
		var friend := heist.thieves.filter(func(other: HeistThief) -> bool: return other.freeing)
		if friend.is_empty():
			friend = heist.thieves.filter(heist.can_open_cage)
		_show_hold("cage", over + Vector2(0, -98), heist.cage.freedom, "Hold to free", friend[0].device if friend else heist.shown_device())
	var seconds := ceili(left)
	var hurry := left < 10.0
	var part := _part(Layer.HELP, "cage_time")
	part.scale = Vector2.ONE * (1.0 + (0.12 * absf(sin(Time.get_ticks_msec() * 0.008)) if hurry else 0.0))
	# Under the cage, as a bar that runs out.
	part.show_as([seconds, hurry, roundi(left * 4)], on_screen(HeistFloor.spot(heist.cage.at - Vector2(0, HeistCage.SIZE), 0.0)) + Vector2(0, 40),
			_paint_cage_time.bind(seconds, left / heist.map.difficulty.cage_time, hurry))


func _paint_cage_time(canvas: CanvasItem, seconds: int, part: float, hurry: bool) -> void:
	var color := Palette.RED if hurry else Palette.GOLD
	Shapes.new().pill(Rect2(-104, -28, 208, 56), Color.WHITE).pill(Rect2(-100, -24, 200, 48), Palette.INK) \
			.pill(Rect2(-88, -9, 104, 18), DARK).pill(Rect2(-88, -9, maxf(18.0, 104 * part), 18), color).draw(canvas)
	Paint.text(canvas, Rect2(14, -24, 78, 48), "%d s" % seconds, 34, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)


## A button to hold, with a gold ring that fills up.
func _show_hold(id: String, center: Vector2, done: float, words: String, device: int, shake := false) -> void:
	# Never behind the message at the top.
	center.y = maxf(center.y, 302)
	# Everyone sees their own button.
	var button := "Arrows" if shake else button_for(device if device != Players.NOBODY and Online.is_local(device) else heist.shown_device())
	var part := _part(Layer.HELP, id)
	var key := [button, words, ceili(done * 60)]
	if not part.has_meta("words") or part.get_meta("words") != button + words:
		part.set_meta("words", button + words)
		part.set_meta("width", Paint.text_width(words, 38) + Paint.button_width(button, 25) + 74)
	var width: float = part.get_meta("width")
	center.x = clampf(center.x, width / 2 + 10, size.x - width / 2 - 10)
	center.y = maxf(center.y, 190)
	part.show_as(key, center, _paint_hold.bind(width, done, words, button, shake))


func _paint_hold(canvas: CanvasItem, width: float, done: float, words: String, button: String, shake: bool) -> void:
	var button_width := Paint.button_width(button, 25)
	var rect := Rect2(-width / 2, -40, width, 80)
	Paint.pill(canvas, rect.grow(4), Color.WHITE)
	Paint.pill(canvas, rect, Palette.INK)
	var middle := Vector2(rect.position.x + 26 + button_width / 2, 0)
	Paint.button(canvas, middle - Vector2(button_width / 2, 0), button, 25)
	if shake:
		canvas.draw_rect(Rect2(rect.position.x + 40, rect.end.y - 13, (width - 80) * done, 6), Palette.GOLD)
	elif done > 0.0:
		canvas.draw_arc(middle, 33, -PI / 2, -PI / 2 + TAU * minf(done, 1.0), 40, Palette.GOLD, 8, true)
	Paint.text(canvas, Rect2(rect.position.x + button_width + 48, rect.position.y, width, 80), words, 38, Palette.CREAM, HORIZONTAL_ALIGNMENT_LEFT)


static func button_for(device: int) -> String:
	if device >= 0:
		return InputDevice.button_name("A", device)
	return "Space" if device == Players.KEYBOARD_SPACE else "Enter"


## Zzz while it sleeps, and a question mark while it looks around.
func _show_giant_signs() -> void:
	var giant := heist.giant
	var head := on_screen(giant.head()) + (Vector2(40, -20) if giant.state == HeistGiant.State.ASLEEP and HeistFloor.map.bed else Vector2(110, 60))
	if giant.state == HeistGiant.State.ASLEEP:
		var now := Time.get_ticks_msec() / 1000.0
		for i in 3:
			var along := fposmod(now / 2.6 + i / 3.0, 1.0)
			var part := _part(Layer.ROOM, "z%d" % i)
			part.scale = Vector2.ONE * (34 + 30 * along) / 64
			part.modulate.a = sin(along * PI)
			part.show_as(true, head + Vector2(24 + along * 90 + 10 * sin(along * 7), -along * 100), _paint_words.bind("Z", Palette.CREAM, 64, 16, 0.8))
	elif giant.state in [HeistGiant.State.WAKING, HeistGiant.State.LOOKING, HeistGiant.State.SEARCHING] or (giant.state == HeistGiant.State.RISING and not giant.is_hunting()):
		# Below the messages, where it stays in sight.
		_show_sign("look", Vector2(head.x + (130 if HeistFloor.map.bed and giant.state != HeistGiant.State.SEARCHING else 30), maxf(head.y + 40, 330.0)), 1.25, "?", Color("e08a1e"))


func _paint_words(canvas: CanvasItem, words: String, color: Color, font_size: int, outline: int, outline_alpha: float) -> void:
	canvas.draw_string_outline(Paint.default_font(), Vector2.ZERO, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, Color(Palette.INK, outline_alpha))
	canvas.draw_string(Paint.default_font(), Vector2.ZERO, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _show_sign(id: String, center: Vector2, grow: float, mark: String, color: Color) -> void:
	var part := _part(Layer.NAMES, id)
	part.scale = Vector2.ONE * grow
	part.show_as(mark, center, func(canvas: CanvasItem) -> void:
		canvas.draw_colored_polygon([Vector2(-11, 36), Vector2(11, 36), Vector2(0, 56)], Color.WHITE)
		canvas.draw_circle(Vector2.ZERO, 40, Color.WHITE, true, -1, true)
		canvas.draw_circle(Vector2.ZERO, 34, color, true, -1, true)
		Paint.text(canvas, Rect2(-40, -40, 80, 80), mark, 56, Color.WHITE))


func _show_pops() -> void:
	for i in _pops.size():
		var thing := _pops[i]
		var along: float = thing.age / 1.3
		var grow := clampf(thing.age / 0.12, 0.02, 1.0)
		var width := Paint.text_width(thing.words, 74) * grow
		var at := on_screen(thing.at) - Vector2(0, 90 * along)
		at.x = clampf(at.x - width / 2, 20, size.x - width - 20)
		var part := _part(Layer.HELP, "pop%d" % i)
		part.scale = Vector2.ONE * grow
		part.modulate.a = 1.0 - smoothstep(0.65, 1.0, along)
		part.show_as([thing.words, thing.color], at, _paint_words.bind(thing.words, thing.color, 74, 20, 1.0))


func _show_score() -> void:
	var words := str(roundi(score_shown))
	# How much it takes, until that is reached.
	var wanted := " / %d" % heist.map.goals[0].amount if heist.score < heist.map.goals[0].amount else ""
	_part(Layer.BAR, "score").show_as(words + wanted, Vector2.ZERO, func(canvas: CanvasItem) -> void:
		var width := Paint.text_width(words, 62)
		Paint.pill(canvas, Rect2(48, TOP, width + Paint.text_width(wanted, 42) + 142, 92), Color(Palette.INK, 0.88))
		Paint.text(canvas, Rect2(146, TOP, 600, 92), words, 62, Palette.CREAM if wanted else Palette.GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		Paint.text(canvas, Rect2(146 + width, TOP + 6, 300, 92), wanted, 42, Color("aab2f0"), HORIZONTAL_ALIGNMENT_LEFT))
	var coin := _part(Layer.BAR, "coin")
	coin.scale = Vector2.ONE * (1.0 + 0.25 * _score_pop)
	coin.show_as(true, Vector2(100, TOP + 45), func(canvas: CanvasItem) -> void: draw_coin(canvas, Vector2.ZERO, 31))


## Says when a goal is reached, and brings the list back when something in it changes.
func _watch_goals(delta: float) -> void:
	# A long message needs the same place, so the list waits for it.
	if not _message_in_the_way():
		_goals_left -= delta
	var states := GoalList.states_of(heist)
	var counts := GoalList.progress_of(heist)
	if states == _goal_states and counts == _goal_counts:
		return
	if not _goal_states.is_empty() and not heist.over:
		_goals_left = maxf(_goals_left, GOALS_AGAIN)
		for i in states.size():
			if states[i] == HeistGoal.State.DONE and _goal_states[i] != HeistGoal.State.DONE:
				heist.goal_reached(i)
	_goal_states = states
	_goal_counts = counts


func _message_in_the_way() -> bool:
	return heist.notice.modulate.a > 0.0 and heist.notice.position.x < 68.0 + GoalList.width_of(heist.map, GOALS_SIZE) + 44.0


## The pause menu shows the goals itself.
func put_goals_away() -> void:
	_goals_left = 0.0
	_goals_seen = 0.0
	if _parts.has("goals"):
		_parts.goals.hide()


func _show_goals() -> void:
	var wanted := _goals_left > 0.0 and not heist.over and not _message_in_the_way()
	_goals_seen = move_toward(_goals_seen, 1.0 if wanted else 0.0, get_process_delta_time() * 4.0)
	if _goals_seen <= 0.0:
		return
	var part := _part(Layer.BAR, "goals")
	part.modulate.a = _goals_seen
	part.show_as([_goal_states, _goal_counts], Vector2(48, TOP + 104), _paint_goals)


func _paint_goals(canvas: CanvasItem) -> void:
	var width := GoalList.width_of(heist.map, GOALS_SIZE)
	Paint.pill(canvas, Rect2(0, 0, width + 44, GOALS_SIZE * GoalList.ROW * _goal_states.size() + 24), Color(Palette.INK, 0.88), 30)
	canvas.draw_set_transform(Vector2(20, 12))
	GoalList.paint(canvas, heist.map, _goal_states, _goal_counts, width, GOALS_SIZE)
	canvas.draw_set_transform(Vector2.ZERO)


static func draw_coin(canvas: CanvasItem, center: Vector2, radius: float) -> void:
	Shapes.new().circle(center + Vector2(0, radius * 0.1), radius, Color("a8650e")).circle(center, radius, Palette.GOLD) \
			.circle(center, radius * 0.805, Color("e89a1e")).circle(center, radius * 0.675, Palette.GOLD).draw(canvas)
	var star := PackedVector2Array()
	for i in 10:
		star.append(center + Vector2.from_angle(-PI / 2 + i * PI / 5) * radius * (0.46 if i % 2 == 0 else 0.2))
	canvas.draw_colored_polygon(star, Color("e89a1e"))


func _show_clock() -> void:
	var left := ceili(heist.time_left)
	var hurry := left <= 30
	var beat := hurry and fmod(heist.time_left, 1.0) > 0.7
	_part(Layer.BAR, "clock").show_as([left, beat], Vector2.ZERO, func(canvas: CanvasItem) -> void:
		Paint.pill(canvas, Rect2(1636, TOP, 236, 92).grow(4 if beat else 0), Palette.RED if hurry else Color(Palette.INK, 0.88))
		var center := Vector2(1688, TOP + 46)
		canvas.draw_circle(center, 27, Palette.CREAM, false, 7, true)
		canvas.draw_polyline([center + Vector2(0, -15), center, center + Vector2(11, 6)], Palette.CREAM, 6, true)
		Paint.text(canvas, Rect2(1700, TOP, 146, 92), "%d:%02d" % [left / 60, left % 60], 58, Palette.CREAM, HORIZONTAL_ALIGNMENT_RIGHT))


func _show_noise() -> void:
	var noise := heist.noise
	var awake := heist.giant.is_awake()
	var shake := Vector2(sin(Time.get_ticks_msec() * 0.05) * 5.0 * smoothstep(0.75, 1.0, noise) if not awake else 0.0, 0)
	_part(Layer.BAR, "noise").show_as(true, shake, _paint_noise)
	# Each block of the bar fills in five steps.
	var steps := roundi(noise * BLOCKS * 5)
	_part(Layer.BAR, "blocks").show_as(steps, shake, _paint_blocks.bind(steps / 5.0))
	var face := "awake" if awake and heist.giant.state != HeistGiant.State.GOING_BACK else "stirring" if noise >= HeistRules.NOISE_STIR else "asleep"
	_show_face(face, Palette.GREEN if noise < 0.5 else Palette.GOLD if noise < 0.8 else Palette.RED, shake)


func _paint_noise(canvas: CanvasItem) -> void:
	var shapes := Shapes.new().pill(BAR, Color(Palette.INK, 0.88)).pill(TROUGH, DARK)
	for i in BLOCKS:
		shapes.pill(_block(i), Palette.INK_LIGHT, 7)
	shapes.draw(canvas)
	Paint.text(canvas, Rect2(BAR.position.x + 34, TOP, 200, 92), "Noise", 46, Palette.CREAM, HORIZONTAL_ALIGNMENT_LEFT)


func _paint_blocks(canvas: CanvasItem, filled: float) -> void:
	var shapes := Shapes.new()
	for i in ceili(filled):
		var color := Palette.GREEN if i < 7 else Palette.GOLD if i < 11 else Palette.RED
		shapes.pill(_block(i), Color(color, 0.35 + 0.65 * minf(filled - i, 1.0)), 7)
	shapes.draw(canvas)


static func _block(i: int) -> Rect2:
	var step := (TROUGH.size.x - 12) / BLOCKS
	return Rect2(TROUGH.position.x + 8 + i * step, TROUGH.position.y + 6, step - 5, 24)


func _show_hunt() -> void:
	var left := heist.giant.hunt_left
	var long := roundi(maxf(26, (TROUGH.size.x - 10) * left / heist.map.difficulty.hunt_time))
	_part(Layer.BAR, "hunt").show_as(true, Vector2.ZERO, func(canvas: CanvasItem) -> void:
		Shapes.new().pill(BAR.grow(5), HUNT_EDGE).pill(BAR, HUNT_BACK.darkened(0.1)).pill(TROUGH, Color("3a0a12")).draw(canvas)
		Paint.text(canvas, Rect2(BAR.position.x + 36, TOP, 200, 92), "Hide!", 50, Palette.CREAM, HORIZONTAL_ALIGNMENT_LEFT))
	_part(Layer.BAR, "hunt_left").show_as(long, Vector2.ZERO, func(canvas: CanvasItem) -> void:
		Paint.pill(canvas, Rect2(TROUGH.position + Vector2(5, 5), Vector2(long, 26)), HUNT_EDGE)
		Paint.text(canvas, TROUGH, "%d s" % ceili(left), 34, Color.WHITE))
	_show_face("awake", HUNT_EDGE, Vector2.ZERO, 5.0 * absf(sin(Time.get_ticks_msec() * 0.006)))


func _show_face(face: String, edge: Color, shake: Vector2, grow := 0.0) -> void:
	var part := _part(Layer.FACE, "face")
	part.scale = Vector2.ONE * (54.0 + grow) / 54.0
	part.show_as([face, edge], Vector2(BAR.end.x - 56, TOP + 46) + shake, _paint_face.bind(face, edge))


func _paint_face(canvas: CanvasItem, face: String, edge: Color) -> void:
	var points := PackedVector2Array()
	var places := PackedVector2Array()
	for i in 48:
		var way := Vector2.from_angle(TAU * i / 48)
		points.append(way * 54.0)
		places.append(Vector2(0.5, 0.5) + way * 0.5)
	canvas.draw_colored_polygon(points, Color.WHITE, places, _faces[face])
	canvas.draw_circle(Vector2.ZERO, 54.0, edge, false, 7, true)
