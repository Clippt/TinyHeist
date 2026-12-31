class_name HeistFloor
extends RefCounted
## The living room seen from above: where things stand, what hides you, and how to walk around it.
## x goes right and y goes away from the camera.

const HOLE := Vector2(-13, 14)
## Half the width of the way through the mouse hole.
const HOLE_WIDTH := 1.3
const WALL := 13.5
const FRONT := -6.6
const CHAIR := Vector2(8, 7.7)
## Where the giant stands when it has got up.
const CHAIR_FRONT := Vector2(8, 3.7)
const TABLE := Rect2(-7.7, 5.1, 6.6, 4.2)
const TABLE_LEG := 0.36
const TABLE_TOP := 3.15
## What stands on the table. The books reach its back corner, so nobody gets stuck behind them.
const TABLE_BOOKS := Rect2(-12, 6.7, 7.55, 8)
const TABLE_MUG := Vector3(-2.4, 8.35, 0.55)
## The ropes: where a climber hangs, and which way the table is from there.
const ROPES: Array[Vector2] = [Vector2(-5.0, 4.62), Vector2(-0.62, 6.3)]
const ROPE_WAYS: Array[Vector2] = [Vector2(0, 1), Vector2(-1, 0)]
const CELL := 0.75

## Things that stand on the floor. The blocks and the books go on past the edge of the screen,
## so nobody gets stuck there. These are all tall enough to hide a thief.
var boxes: Array[Rect2] = [Rect2(3.3, 5.3, 9.4, 7.4), Rect2(10.8, -3.6, 20, 2.8), Rect2(-37, 8.0, 20.1, 3.0)]
## x, y and radius.
var rounds: Array[Vector3] = [Vector3(-10.4, -2.6, 1.25), Vector3(15.2, 10.8, 1.5)]
var vase := Vector3(1.2, 3.2, 1.0)
var has_vase := true

## Loose boards that creak. Walk around them.
const BOARDS: Array[Vector2] = [Vector2(-14.6, 6.4), Vector2(-10.2, 8.4), Vector2(1.4, 8.2), Vector2(14.2, 5.4), Vector2(6.0, -5.9)]
const BOARD_SIZE := Vector2(2.5, 0.84)

var _grid := AStarGrid2D.new()


func _init() -> void:
	_grid.region = Rect2i(-28, -10, 57, 28)
	_grid.cell_size = Vector2.ONE * CELL
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for x in range(_grid.region.position.x, _grid.region.end.x):
		for y in range(_grid.region.position.y, _grid.region.end.y):
			var at := Vector2(x, y) * CELL
			_grid.set_point_solid(Vector2i(x, y), not at.is_equal_approx(push_out(at, 1.0, true)))


static func spot(at: Vector2, height := 0.0) -> Vector3:
	return Vector3(at.x, height, -at.y)


## Half the width of the floor the camera sees at this depth.
static func half_width(y: float) -> float:
	return 15.0 + 0.588 * y


static func in_hole(at: Vector2) -> bool:
	return at.y > HOLE.y - 0.3 and absf(at.x - HOLE.x) < HOLE_WIDTH


static func under_table(at: Vector2) -> bool:
	return TABLE.grow(-0.1).has_point(at)


## The nearest place on top of the table where a thief fits.
static func push_on_table(at: Vector2, radius: float) -> Vector2:
	at = _out_of_box(at, radius, TABLE_BOOKS)
	at = _out_of_round(at, radius, Vector2(TABLE_MUG.x, TABLE_MUG.y), TABLE_MUG.z)
	return at.clamp(TABLE.position + Vector2.ONE * 0.3, TABLE.end - Vector2.ONE * 0.3)


## Which way leads off the table from here, or zero when no edge is close.
static func table_edge(at: Vector2) -> Vector2:
	var near := 0.36
	if at.y - TABLE.position.y < near:
		return Vector2(0, -1)
	if TABLE.end.x - at.x < near:
		return Vector2(1, 0)
	if at.x - TABLE.position.x < near:
		return Vector2(-1, 0)
	return Vector2(0, 1) if TABLE.end.y - at.y < near else Vector2.ZERO


## The rope in reach, or -1. From the table top, its upper end counts.
static func rope_at(at: Vector2, up: bool) -> int:
	for i in ROPES.size():
		if at.distance_to(rope_end(i) if up else ROPES[i]) < HeistRules.CLIMB_REACH:
			return i
	return -1


## Where a thief stands on the table after climbing this rope.
static func rope_end(rope: int) -> Vector2:
	return ROPES[rope] + ROPE_WAYS[rope] * 0.95


## The nearest place where something this wide fits. Big things don't fit under the table.
func push_out(at: Vector2, radius: float, big := false) -> Vector2:
	for box in boxes:
		at = _out_of_box(at, radius, box)
	if big:
		at = _out_of_box(at, radius, TABLE)
	else:
		for corner: Vector2 in [Vector2(0.45, 0.45), Vector2(6.15, 0.45), Vector2(0.45, 3.75), Vector2(6.15, 3.75)]:
			at = _out_of_round(at, radius, TABLE.position + corner, TABLE_LEG)
	for thing in rounds:
		at = _out_of_round(at, radius, Vector2(thing.x, thing.y), thing.z)
	if has_vase:
		at = _out_of_round(at, radius, Vector2(vase.x, vase.y), vase.z)
	return _inside_room(at, radius, big)


## The loose board under these feet, or -1.
static func board_at(at: Vector2) -> int:
	for i in BOARDS.size():
		if Rect2(BOARDS[i] - BOARD_SIZE / 2, BOARD_SIZE).grow(0.12).has_point(at):
			return i
	return -1


func touches_vase(at: Vector2, radius: float) -> bool:
	return has_vase and at.distance_to(Vector2(vase.x, vase.y)) < radius + vase.z + 0.05


## False when furniture is in the way, or when the thief is under the table or in the hole.
## The giant is tall, so it sees everyone on top of the table. Bent down, it also sees under it.
func can_see(from: Vector2, to: Vector2, up := false, bent := false) -> bool:
	if up:
		return true
	if in_hole(to) or (under_table(to) and not bent):
		return false
	return ray(from, to, bent) >= 1.0


## How far the look gets from one place to another, from 0 to 1.
func ray(from: Vector2, to: Vector2, under := false) -> float:
	var best := 1.0
	for box: Rect2 in boxes if under else boxes + [TABLE]:
		# The giant looks out over the chair it sits in.
		if not box.grow(0.3).has_point(from):
			best = minf(best, _hit_box(from, to, box))
	for thing in rounds:
		best = minf(best, _hit_round(from, to, Vector2(thing.x, thing.y), thing.z))
	return best


## A way for the giant around the furniture.
func path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := _open_cell(from)
	var b := _open_cell(to)
	return _grid.get_point_path(a, b, true)


func _open_cell(at: Vector2) -> Vector2i:
	var cell := Vector2i((at / CELL).round()).clamp(_grid.region.position, _grid.region.end - Vector2i.ONE)
	if not _grid.is_point_solid(cell):
		return cell
	var best := cell
	var distance := INF
	for x in range(-6, 7):
		for y in range(-6, 7):
			var other := cell + Vector2i(x, y)
			if _grid.region.has_point(other) and not _grid.is_point_solid(other) and at.distance_to(Vector2(other) * CELL) < distance:
				distance = at.distance_to(Vector2(other) * CELL)
				best = other
	return best


func _inside_room(at: Vector2, radius: float, big: bool) -> Vector2:
	var side := HOLE_WIDTH - radius
	# Through the hole, for thieves only.
	if not big and at.y > WALL - radius and absf(at.x - HOLE.x) < HOLE_WIDTH and side > 0:
		return Vector2(clampf(at.x, HOLE.x - side, HOLE.x + side), minf(at.y, HOLE.y + 3.0))
	at.y = clampf(at.y, FRONT, WALL - radius)
	var half := half_width(at.y)
	at.x = clampf(at.x, -half, half)
	return at


static func _out_of_box(at: Vector2, radius: float, box: Rect2) -> Vector2:
	var near := at.clamp(box.position, box.end)
	if near != at:
		var away := at - near
		return at if away.length() >= radius else near + away.normalized() * radius
	# Inside: leave by the nearest side.
	var sides := [at.x - box.position.x, box.end.x - at.x, at.y - box.position.y, box.end.y - at.y]
	match sides.find(sides.min()):
		0: return Vector2(box.position.x - radius, at.y)
		1: return Vector2(box.end.x + radius, at.y)
		2: return Vector2(at.x, box.position.y - radius)
	return Vector2(at.x, box.end.y + radius)


static func _out_of_round(at: Vector2, radius: float, center: Vector2, size: float) -> Vector2:
	var away := at - center
	if away.length() >= radius + size:
		return at
	return center + (away.normalized() if away.length() > 0.01 else Vector2.DOWN) * (radius + size)


static func _hit_box(from: Vector2, to: Vector2, box: Rect2) -> float:
	var way := to - from
	var enter := 0.0
	var leave := 1.0
	for axis in 2:
		if absf(way[axis]) < 0.0001:
			if from[axis] < box.position[axis] or from[axis] > box.end[axis]:
				return 1.0
			continue
		var a: float = (box.position[axis] - from[axis]) / way[axis]
		var b: float = (box.end[axis] - from[axis]) / way[axis]
		enter = maxf(enter, minf(a, b))
		leave = minf(leave, maxf(a, b))
	return enter if enter < leave else 1.0


static func _hit_round(from: Vector2, to: Vector2, center: Vector2, radius: float) -> float:
	var hit := Geometry2D.segment_intersects_circle(from, to, center, radius)
	return hit if hit >= 0.0 else 1.0
