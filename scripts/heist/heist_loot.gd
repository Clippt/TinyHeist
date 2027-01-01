class_name HeistLoot
extends Node3D
## Something to steal. A coin goes in one thief's hands, bigger loot needs several thieves around it.

## Where the carriers stand around it.
const PLACES := {
	"coin": [Vector2.ZERO],
	"ring": [Vector2.ZERO],
	"cookie": [Vector2.ZERO],
	"soap": [Vector2.ZERO],
	"sock": [Vector2.ZERO],
	"berry": [Vector2.ZERO],
	"trophy": [Vector2.ZERO],
	"cupcake": [Vector2.ZERO],
	"perfume": [Vector2.ZERO],
	"apple": [Vector2.ZERO],
	"watch": [Vector2(-1.3, 0), Vector2(1.3, 0)],
	"spoon": [Vector2(-1.3, 0), Vector2(1.3, 0)],
	"brush": [Vector2(-1.3, 0), Vector2(1.3, 0)],
	"key": [Vector2(-1.3, 0), Vector2(1.3, 0)],
	"carrot": [Vector2(-1.3, 0), Vector2(1.3, 0)],
	"phone": [Vector2(-1.15, -1.32), Vector2(1.15, -1.32), Vector2(-1.15, 1.32), Vector2(1.15, 1.32)],
	"cheese": [Vector2(-1.15, -1.32), Vector2(1.15, -1.32), Vector2(-1.15, 1.32), Vector2(1.15, 1.32)],
	"duck": [Vector2(-1.15, -1.32), Vector2(1.15, -1.32), Vector2(-1.15, 1.32), Vector2(1.15, 1.32)],
	"jewels": [Vector2(-1.15, -1.32), Vector2(1.15, -1.32), Vector2(-1.15, 1.32), Vector2(1.15, 1.32)],
	"can": [Vector2(-1.15, -1.32), Vector2(1.15, -1.32), Vector2(-1.15, 1.32), Vector2(1.15, 1.32)],
}
const REST_HEIGHT := {"coin": 0.12, "cookie": 0.12, "soap": 0.2, "sock": 0.2, "berry": 0.36,
	"trophy": 0.48, "cupcake": 0.44, "perfume": 0.42, "apple": 0.42,
	"ring": 0.38, "watch": 0.22, "spoon": 0.24, "brush": 0.2, "key": 0.2, "carrot": 0.32,
	"phone": 0.18, "cheese": 0.24, "duck": 0.28, "jewels": 0.24, "can": 0.26}
const HELD_HEIGHT := {"coin": 0.74, "cookie": 0.76, "soap": 0.76, "sock": 0.76, "berry": 0.76,
	"trophy": 0.9, "cupcake": 0.9, "perfume": 0.9, "apple": 0.9,
	"ring": 0.86, "watch": 0.70, "spoon": 0.72, "brush": 0.72, "key": 0.72, "carrot": 0.72,
	"phone": 0.72, "cheese": 0.62, "duck": 0.62, "jewels": 0.62, "can": 0.62}

var kind := "coin"
var at := Vector2.ZERO
## True while it lies on the table.
var up := false
var velocity := Vector2.ZERO
## One entry for each place, null when nobody stands there.
var carriers: Array = []
var players := 1
var stolen := false
var bumped := false
var turn := 0.0

var _height := 0.0
var _fall := 0.0
var _model := MeshInstance3D.new()


func _ready() -> void:
	carriers.resize(PLACES[kind].size())
	_model.mesh = load(HeistFigure.MODELS + kind + ".res")
	_model.lod_bias = HeistFigure.SMALL
	_model.material_override = HeistFigure.make_material()
	add_child(_model)
	_height = _rest()
	show_place(0.0)


func rules() -> Dictionary:
	return HeistRules.LOOT[kind]


func is_big() -> bool:
	return rules().needs > 1


func hands() -> int:
	return carriers.size() - carriers.count(null)


## How many thieves it takes with this many players.
func needs() -> int:
	return mini(rules().needs, players)


func is_lifted() -> bool:
	return hands() >= needs()


## The nearest free place in reach of this thief, or -1.
func place_for(thief: HeistThief) -> int:
	if thief.up != up:
		return -1
	var best := -1
	var distance: float = HeistRules.REACH + (0.35 if not is_big() else 0.25)
	for i in carriers.size():
		var away := thief.at.distance_to(at + PLACES[kind][i])
		if carriers[i] == null and away < distance:
			distance = away
			best = i
	# Anywhere close to big loot is good enough, the thief walks around it.
	if best == -1 and is_big() and thief.at.distance_to(at) < rules().radius + HeistRules.REACH:
		best = carriers.find(null)
	return best


func take(thief: HeistThief, place: int) -> void:
	carriers[place] = thief
	thief.loot = self


## Lets go. Returns true when big loot falls because too few hands are left.
func drop(thief: HeistThief) -> bool:
	var was_lifted := is_lifted()
	carriers[carriers.find(thief)] = null
	thief.loot = null
	if is_lifted() and hands() > 0:
		return false
	velocity = Vector2.ZERO
	_fall = 0.0
	return was_lifted


func best_speed() -> float:
	return rules().speed * (HeistRules.SHORT_HANDED_SPEED if needs() < rules().needs else 1.0)


## One of its carriers.
func anyone() -> HeistThief:
	for thief: HeistThief in carriers:
		if thief:
			return thief
	return null


## Big loot goes where its carriers push together.
func carry(delta: float, room: HeistFloor) -> void:
	bumped = false
	var push := Vector2.ZERO
	for thief: HeistThief in carriers:
		if thief:
			push += thief.stick
	push /= maxi(1, hands())
	velocity = velocity.move_toward(push * best_speed() if is_lifted() else Vector2.ZERO, 14.0 * delta)
	var next := at + velocity * delta
	var open := room.push_out(next, rules().radius, true)
	# The carriers need room as well.
	for i in carriers.size():
		if carriers[i]:
			var foot: Vector2 = open + PLACES[kind][i]
			open += room.push_out(foot, HeistThief.RADIUS * 0.8) - foot
	bumped = next.distance_to(open) > velocity.length() * delta * 0.7 and velocity.length() > 1.6
	var moved := (open - at) / delta if delta > 0 else Vector2.ZERO
	at = open
	for i in carriers.size():
		var thief: HeistThief = carriers[i]
		if thief:
			var spot: Vector2 = at + PLACES[kind][i]
			thief.at = thief.at.lerp(spot, 1.0 - exp(-16.0 * delta))
			thief.velocity = Vector2.ZERO
			thief.speed = moved.length()
			var side: Vector2 = Vector2(0, -PLACES[kind][i].y) if carriers.size() == 4 else -PLACES[kind][i]
			thief.turn_to(side.angle(), delta)


## A coin is wherever the hands are that hold it.
func follow_hands() -> void:
	if not is_big() and carriers[0]:
		at = carriers[0].at + Vector2.from_angle(carriers[0].facing) * 0.5
		turn = carriers[0].facing
		up = carriers[0].up


## How high it lies when nobody holds it.
func _rest() -> float:
	return REST_HEIGHT[kind] + (HeistFloor.TABLE_TOP if up else 0.0)


func show_place(delta: float) -> void:
	if stolen:
		return
	var goal := _rest()
	if not is_big() and carriers[0]:
		goal = HELD_HEIGHT[kind] + carriers[0].height
		_height = lerpf(_height, goal, 1.0 - exp(-18.0 * delta))
		_model.rotation.x = 0.0
	elif is_big() and hands() > 0:
		# One pair of hands only lifts a side of it.
		goal = lerpf(REST_HEIGHT[kind], HELD_HEIGHT[kind], clampf(float(hands()) / carriers.size() + 0.15, 0.35, 1.0)) if is_lifted() else REST_HEIGHT[kind] + 0.06 * hands()
		_height = lerpf(_height, goal, 1.0 - exp(-12.0 * delta))
	else:
		_fall += 30.0 * delta
		_height = maxf(goal, _height - _fall * delta)
	var lean := Vector2.ZERO
	if is_big() and hands() > 0:
		for i in carriers.size():
			if carriers[i]:
				lean += PLACES[kind][i].normalized()
		lean *= 0.10 / hands()
	_model.rotation = _model.rotation.lerp(Vector3(lean.y, 0, lean.x), 1.0 - exp(-10.0 * delta))
	position = HeistFloor.spot(at, _height)
	rotation.y = turn


## Slides through the mouse hole and is gone.
func go_through_hole() -> void:
	stolen = true
	for i in carriers.size():
		if carriers[i]:
			carriers[i].loot = null
			carriers[i].grab_is_new = false
		carriers[i] = null
	var tween := create_tween()
	var end := HeistFloor.spot(HeistFloor.map.hole + Vector2(0, 4.5), 0.5)
	if is_big():
		# Turn the long side to the hole, and tilt it to fit.
		tween.tween_property(self, "position", HeistFloor.spot(HeistFloor.map.hole - Vector2(0, 1.6), 0.9), 0.22)
		tween.parallel().tween_property(self, "rotation:y", PI / 2, 0.22)
	tween.tween_property(self, "position", end, 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(hide)
