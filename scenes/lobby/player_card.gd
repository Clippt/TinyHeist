class_name PlayerCard
extends Control
## One of the four places in the lobby: the thief, who holds it, and if they are ready.

const BREATH_FRAMES := 8
const BREATH_TIME := 3.2
const HOP_START := 8
const HOP_FRAMES := 48
const HOP_TIME := 0.8
## Rest between hops while waiting for the others.
const HOP_PAUSE := 1.3
const CHANGE_TIME := 0.14

@export_range(0, 3) var place := 0

var _joined := false
var _is_ready := false
var _breath := 0.0
var _hop := 0.0
## 0 while standing, 1 with the arms up.
var _arms_up := 0.0
var _pop: Tween
var _light: Tween

@onready var _portrait: Sprite2D = $Portrait
@onready var _front: Control = $Front


func _ready() -> void:
	pivot_offset = size / 2
	_portrait.texture = Thieves.PORTRAITS[place]
	_breath = place * 0.23
	_front.draw.connect(_draw_front)
	_joined = Players.has_joined(place)
	_is_ready = Players.is_ready_at(place)
	_set_empty(0.0 if _joined else 1.0)
	InputDevice.changed.connect(_front.queue_redraw)


func refresh() -> void:
	var joined_now := Players.has_joined(place)
	var ready_now := Players.is_ready_at(place)
	if joined_now != _joined:
		_joined = joined_now
		if _light:
			_light.kill()
		_light = create_tween()
		_light.tween_method(_set_empty, 1.0 if _joined else 0.0, 0.0 if _joined else 1.0, 0.2)
		if _joined:
			_bounce()
	if ready_now != _is_ready:
		_is_ready = ready_now
		_hop = 0.0
	queue_redraw()
	_front.queue_redraw()


func _process(delta: float) -> void:
	_breath = fmod(_breath + delta / BREATH_TIME, 1.0)
	_arms_up = move_toward(_arms_up, 1.0 if _is_ready else 0.0, delta / CHANGE_TIME)
	var breathing := (1.0 - absf(_breath * 2.0 - 1.0)) * (BREATH_FRAMES - 1)
	if _arms_up == 0.0:
		var frame := mini(int(breathing), BREATH_FRAMES - 2)
		_show(frame, frame + 1, breathing - frame)
	elif _arms_up < 1.0:
		_show(roundi(breathing), HOP_START, smoothstep(0.0, 1.0, _arms_up))
	else:
		_hop = fmod(_hop + delta, HOP_TIME + HOP_PAUSE)
		var at := minf(_hop / HOP_TIME, 1.0) * HOP_FRAMES
		var frame := int(at)
		_show(HOP_START + frame % HOP_FRAMES, HOP_START + (frame + 1) % HOP_FRAMES, at - frame)


func _show(frame_a: int, frame_b: int, blend: float) -> void:
	_portrait.set_instance_shader_parameter("frame_a", float(frame_a))
	_portrait.set_instance_shader_parameter("frame_b", float(frame_b))
	_portrait.set_instance_shader_parameter("blend", blend)


func _set_empty(amount: float) -> void:
	_portrait.set_instance_shader_parameter("empty", amount)


func _bounce() -> void:
	if _pop:
		_pop.kill()
	scale = Vector2(0.94, 0.94)
	_pop = create_tween()
	_pop.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Thieves.COLORS[place] if _joined else Palette.INK_LIGHT
	box.set_corner_radius_all(44)
	box.corner_detail = 16
	box.shadow_color = Color(0.04, 0.05, 0.13, 0.4)
	box.shadow_size = 12
	box.shadow_offset = Vector2(0, 8)
	draw_style_box(box, Rect2(Vector2.ZERO, size))


func _draw_front() -> void:
	if not _joined:
		_draw_invitation()
		return
	var dark := Thieves.DARK_COLORS[place]
	var on_card := Thieves.TEXT_COLORS[place]
	Paint.pill(_front, Rect2(26, 26, 96, 56), Color.WHITE)
	Paint.text(_front, Rect2(26, 26, 96, 56), "P%d" % (place + 1), 40, dark)
	Paint.text(_front, Rect2(0, 514, size.x, 90), Thieves.NAMES[place], 68, on_card)
	if _is_ready:
		var pill := Rect2(size.x / 2 - 120, 606, 240, 66)
		Paint.pill(_front, pill, Color.WHITE)
		Paint.text(_front, pill, "Ready!", 44, dark)
	else:
		_draw_button_line(639, _join_button(Players.device_at(place)), "Ready up", 42, 26, on_card)


func _draw_invitation() -> void:
	var button := _free_button()
	if not button:
		Paint.text(_front, Rect2(0, 545, size.x, 110), "Free place", 52, Palette.CREAM)
		return
	var width := Paint.text_width("Press", 56) + 18 + Paint.button_width(button, 32)
	var left := (size.x - width) / 2
	Paint.text(_front, Rect2(left, 540, width, 80), "Press", 56, Palette.CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	Paint.button(_front, Vector2(left + width - Paint.button_width(button, 32), 582), button, 32)
	Paint.text(_front, Rect2(0, 606, size.x, 70), "to join", 52, Palette.CREAM)


func _draw_button_line(y: float, button: String, words: String, font_size: int, radius: float, color: Color) -> void:
	var words_width := Paint.text_width(words, font_size)
	var button_width := Paint.button_width(button, radius)
	var left := (size.x - words_width - button_width - 14) / 2
	Paint.button(_front, Vector2(left, y), button, radius)
	Paint.text(_front, Rect2(left + button_width + 14, y - 40, words_width + 8, 80), words, font_size, color, HORIZONTAL_ALIGNMENT_LEFT)


static func _join_button(device: int) -> String:
	match device:
		Players.KEYBOARD_SPACE:
			return "Space"
		Players.KEYBOARD_ENTER:
			return "Enter"
	return "A"


## The button a new player can press here, or nothing when the keyboard is full.
static func _free_button() -> String:
	if InputDevice.shows_controller():
		return "A"
	if Players.place_of(Players.KEYBOARD_SPACE) == -1:
		return "Space"
	if Players.place_of(Players.KEYBOARD_ENTER) == -1:
		return "Enter"
	return ""
