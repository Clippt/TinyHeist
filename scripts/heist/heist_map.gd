class_name HeistMap
extends RefCounted
## One room to rob: its furniture, its loot, and where the giant and its cage are.
## x goes right and y goes away from the camera.

static var _all: Array[HeistMap] = []

var title := ""
var picture := ""
var small_picture := ""
var mesh := ""
## Above 1 the giant sleeps lighter: every noise counts for more.
var noise := 1.0

var hole := Vector2.ZERO
## Where the thieves start, in front of the mouse hole.
var starts: Array[Vector2] = []

var chair := Vector2.ZERO
## Where the giant stands when it has got up.
var chair_front := Vector2.ZERO
## Where it goes to search: the place it stands, then what it looks at.
var stops: Array[Array] = []
## From here it bends down and looks under the table.
var peek: Array = []
var cage := Vector2.ZERO
## Where the giant stands to drop someone into the cage.
var cage_stand := Vector2.ZERO

## Things on the floor, all tall enough to hide a thief. Those at the side go on past the edge
## of the screen, so nobody gets stuck there.
var boxes: Array[Rect2] = []
## x, y and radius.
var rounds: Array[Vector3] = []
## The thing that breaks when someone runs into it, and its model.
var vase := Vector3.ZERO
var vase_model := ""
## Loose parts of the floor. Walk around them.
var boards: Array[Vector2] = []
var board_size := Vector2.ZERO
var board_model := ""
var board_word := ""

## The table to climb, and from its corner to its legs.
var table := Rect2()
var table_leg := Vector2.ZERO
## What stands on the table. It reaches the edge, so nobody gets stuck behind it.
var table_box := Rect2()
var table_round := Vector3.ZERO
## The ropes: where a climber hangs, and which way the table is from there.
var ropes: Array[Vector2] = []
var rope_ways: Array[Vector2] = []

## Loot for two, and loot for four.
var pair_kind := ""
var team_kind := ""
var coins: Array[Vector2] = []
var pairs: Array[Vector2] = []
var team := Vector2.ZERO
## On the table, only for those who climb up.
var ring := Vector2.ZERO
var table_coins: Array[Vector2] = []

## Lamps: position and reach, then colour. They light the figures like the picture.
var lamps: Array[Vector4] = []
var lamp_colors: Array[Vector3] = []


static func all() -> Array[HeistMap]:
	if _all.is_empty():
		_all = [_living_room(), _kitchen()]
	return _all


## The room after this one.
func next() -> HeistMap:
	return all()[(all().find(self) + 1) % all().size()]


## What can be stolen here, in the order the result shows it.
func kinds() -> Array[String]:
	return ["coin", "ring", pair_kind, team_kind]


static func _living_room() -> HeistMap:
	var map := HeistMap.new()
	map.title = "Living room"
	map.picture = "res://assets/heist/room.webp"
	map.small_picture = "res://assets/heist/room_small.webp"
	map.mesh = "res://assets/heist/models/room.res"
	map.hole = Vector2(-13, 14)
	map.starts = [Vector2(-14.2, 11.6), Vector2(-11.8, 11.6), Vector2(-14.6, 9.9), Vector2(-11.4, 9.9)]
	map.chair = Vector2(8, 7.7)
	map.chair_front = Vector2(8, 3.7)
	map.stops = [
		[Vector2(-8.6, 1.4), Vector2(-11.6, -4.4)],
		[Vector2(8.6, -5.6), Vector2(14.0, -5.2)],
		[Vector2(-10.4, 9.4), Vector2(-14.8, 12.4)],
		[Vector2(0.6, -3.6), Vector2(-4.0, -6.0)],
		[Vector2(14.4, 4.6), Vector2(15.0, 8.6)],
	]
	map.peek = [Vector2(-11.2, 7.0), Vector2(-4.4, 7.2)]
	map.cage = Vector2(13.4, 0.9)
	map.cage_stand = Vector2(9.6, 1.6)
	map.boxes = [Rect2(3.3, 5.3, 9.4, 7.4), Rect2(10.8, -3.6, 20, 2.8), Rect2(-37, 8.0, 20.1, 3.0),
		# Closes the gap between the cage and the toy blocks.
		Rect2(11.6, -3.5, 20, 4.2)]
	map.rounds = [Vector3(-10.4, -2.6, 1.25), Vector3(15.2, 10.8, 1.5)]
	map.vase = Vector3(1.2, 3.2, 1.0)
	map.vase_model = "vase"
	map.boards = [Vector2(-14.6, 6.4), Vector2(-10.2, 8.4), Vector2(1.4, 8.2), Vector2(14.2, 5.4), Vector2(6.0, -5.9)]
	map.board_size = Vector2(2.5, 0.84)
	map.board_model = "board"
	map.board_word = "Creak!"
	map.table = Rect2(-7.7, 5.1, 6.6, 4.2)
	map.table_leg = Vector2(0.45, 0.45)
	map.table_box = Rect2(-12, 6.7, 7.55, 8)
	map.table_round = Vector3(-2.4, 8.35, 0.55)
	map.ropes = [Vector2(-5.0, 4.62), Vector2(-0.62, 6.3)]
	map.rope_ways = [Vector2(0, 1), Vector2(-1, 0)]
	map.pair_kind = "watch"
	map.team_kind = "phone"
	map.coins = [
		Vector2(-9.4, 2.0), Vector2(-4.6, 7.4), Vector2(-6.2, -4.6), Vector2(-0.6, -2.6), Vector2(1.6, 10.6), Vector2(4.6, -5.0),
		Vector2(5.6, 2.0), Vector2(12.8, 3.9), Vector2(9.2, -3.2), Vector2(14.9, 7.6),
		Vector2(-11.8, -4.4), Vector2(1.8, -6.0), Vector2(-7.6, 11.6), Vector2(11.4, -5.2), Vector2(-15.2, 4.2), Vector2(2.4, -0.4),
	]
	map.pairs = [Vector2(-3.4, 0.6), Vector2(9.0, 0.4), Vector2(-2.6, -5.0)]
	map.team = Vector2(5.4, -1.9)
	map.ring = Vector2(-3.3, 7.3)
	map.table_coins = [Vector2(-6.7, 5.7), Vector2(-1.8, 7.0)]
	map.lamps = [Vector4(15.2, 10, -8.5, 26), Vector4(-13, 1.8, -15.5, 12), Vector4(-3, 13, -10, 30)]
	map.lamp_colors = [Vector3(2.6, 1.5, 0.65), Vector3(3.2, 1.6, 0.5), Vector3(0.35, 0.5, 1.2)]
	return map


static func _kitchen() -> HeistMap:
	var map := HeistMap.new()
	map.title = "Kitchen"
	map.picture = "res://assets/heist/kitchen.webp"
	map.small_picture = "res://assets/heist/kitchen_small.webp"
	map.mesh = "res://assets/heist/models/kitchen.res"
	map.noise = 1.2
	map.hole = Vector2(12.5, 14)
	map.starts = [Vector2(11.3, 11.6), Vector2(13.7, 11.6), Vector2(11.2, 9.9), Vector2(14.2, 9.9)]
	map.chair = Vector2(-7.5, 7.7)
	map.chair_front = Vector2(-7.5, 3.7)
	map.stops = [
		[Vector2(6.6, -4.8), Vector2(11.0, -5.6)],
		[Vector2(-7.4, -5.4), Vector2(-12.0, -5.8)],
		[Vector2(13.2, 8.2), Vector2(18.5, 8.8)],
		[Vector2(-2.4, 1.8), Vector2(-2.4, -4.6)],
		[Vector2(8.6, 9.4), Vector2(3.0, 9.4)],
	]
	map.peek = [Vector2(4.0, 0.0), Vector2(4.0, 5.6)]
	map.cage = Vector2(-14.5, 5.6)
	map.cage_stand = Vector2(-12.4, 2.2)
	# The rocking chair, the stove, the cupboard, the fridge and the crate of apples.
	map.boxes = [Rect2(-11.2, 4.9, 7.4, 12), Rect2(-34, 10.2, 20.2, 6), Rect2(-2.9, 11.1, 9.3, 5), Rect2(15.2, 2.2, 20, 4.7), Rect2(-34, -4.5, 24.7, 3.2)]
	# The melon and the flour.
	map.rounds = [Vector3(-2.4, -1.4, 1.4), Vector3(10.4, -3.0, 1.45)]
	map.vase = Vector3(10.9, 6.0, 0.95)
	map.vase_model = "jar"
	map.boards = [Vector2(9.1, 9.1), Vector2(-1.3, 9.1), Vector2(-14.3, 1.3), Vector2(6.5, -1.3), Vector2(-6.5, -3.9)]
	map.board_size = Vector2(2.3, 2.3)
	map.board_model = "tile"
	map.board_word = "Clack!"
	map.table = Rect2(0.2, 3.6, 7.6, 4.0)
	map.table_leg = Vector2(0.55, 0.55)
	map.table_box = Rect2(-3, 5.75, 6.75, 8)
	map.table_round = Vector3(6.9, 6.75, 0.45)
	map.ropes = [Vector2(2.2, 3.12), Vector2(8.28, 5.3)]
	map.rope_ways = [Vector2(0, 1), Vector2(-1, 0)]
	map.pair_kind = "spoon"
	map.team_kind = "cheese"
	map.coins = [
		Vector2(8.6, 12.2), Vector2(-1.7, 6.2), Vector2(2.0, 9.4), Vector2(3.4, 5.4), Vector2(10.6, 3.2), Vector2(11.3, -5.2),
		Vector2(1.4, -3.4), Vector2(-7.4, -1.4), Vector2(-12.6, 8.2), Vector2(13.2, 1.8),
		Vector2(5.6, 9.6), Vector2(6.6, -5.4), Vector2(-4.4, -5.6), Vector2(-12.0, 3.0), Vector2(17.4, 9.6), Vector2(0.6, 1.4),
	]
	map.pairs = [Vector2(-5.0, 1.4), Vector2(9.4, 1.2), Vector2(2.4, -5.6)]
	map.team = Vector2(-9.8, 0.9)
	map.ring = Vector2(5.6, 6.5)
	map.table_coins = [Vector2(1.0, 4.6), Vector2(4.4, 6.8)]
	map.lamps = [Vector4(4, 13.5, -8, 24), Vector4(-17.6, 3.2, -8.6, 13), Vector4(12.5, 1.8, -15.5, 12)]
	map.lamp_colors = [Vector3(2.3, 1.45, 0.7), Vector3(3.4, 1.3, 0.35), Vector3(3.2, 1.6, 0.5)]
	return map
