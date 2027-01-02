class_name HeistFloor
extends RefCounted
## The room seen from above: where things stand, what hides you, and how to walk around it.
## x goes right and y goes away from the camera.

## The room everyone is in. The map screen and the result screen change it before a heist starts.
static var map: HeistMap:
	get:
		# Only asked for once the game runs, because the scripts load each other.
		if map == null:
			map = HeistMap.all()[0]
		return map

## Half the width of the way through the mouse hole.
const HOLE_WIDTH := 1.3
const WALL := 13.5
const FRONT := -6.6
const TABLE_LEG := 0.36
const TABLE_TOP := 3.15
const CELL := 0.75

var boxes := map.boxes
## The cage stands in the way too, but the giant sees through its bars.
var rounds: Array[Vector3] = map.rounds + ([Vector3(map.cage.x, map.cage.y, HeistCage.SIZE)] as Array[Vector3])
var vase := map.vase
var has_vase := true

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
	return at.y > map.hole.y - 0.3 and absf(at.x - map.hole.x) < HOLE_WIDTH


static func under_table(at: Vector2) -> bool:
	return map.table.grow(-0.1).has_point(at)


## The nearest place on top of the table where a thief fits.
static func push_on_table(at: Vector2, radius: float) -> Vector2:
	at = _out_of_box(at, radius, map.table_box)
	at = _out_of_round(at, radius, Vector2(map.table_round.x, map.table_round.y), map.table_round.z)
	return at.clamp(map.table.position + Vector2.ONE * 0.3, map.table.end - Vector2.ONE * 0.3)


## Which way leads off the table from here, or zero when no edge is close.
static func table_edge(at: Vector2) -> Vector2:
	var near := 0.36
	if at.y - map.table.position.y < near:
		return Vector2(0, -1)
	if map.table.end.x - at.x < near:
		return Vector2(1, 0)
	if at.x - map.table.position.x < near:
		return Vector2(-1, 0)
	return Vector2(0, 1) if map.table.end.y - at.y < near else Vector2.ZERO


## The rope in reach, or -1. From the table top, its upper end counts.
static func rope_at(at: Vector2, up: bool) -> int:
	for i in map.ropes.size():
		if at.distance_to(rope_end(i) if up else map.ropes[i]) < HeistRules.CLIMB_REACH:
			return i
	return -1


## Where a thief stands on the table after climbing this rope.
static func rope_end(rope: int) -> Vector2:
	return map.ropes[rope] + map.rope_ways[rope] * 0.95


## The nearest place where something this wide fits. Big things don't fit under the table.
func push_out(at: Vector2, radius: float, big := false) -> Vector2:
	for box in boxes:
		at = _out_of_box(at, radius, box)
	if big:
		at = _out_of_box(at, radius, map.table)
	else:
		var legs := map.table.grow_individual(-map.table_leg.x, -map.table_leg.y, -map.table_leg.x, -map.table_leg.y)
		for corner: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2.ONE]:
			at = _out_of_round(at, radius, legs.position + legs.size * corner, TABLE_LEG)
	for thing in rounds:
		at = _out_of_round(at, radius, Vector2(thing.x, thing.y), thing.z)
	if has_vase:
		at = _out_of_round(at, radius, Vector2(vase.x, vase.y), vase.z)
	return _inside_room(at, radius, big)


## The loose board under these feet, or -1.
static func board_at(at: Vector2) -> int:
	for i in map.boards.size():
		if Rect2(map.boards[i] - map.board_size / 2, map.board_size).grow(0.12).has_point(at):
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
	return ray_past(walls(from, under), from, to)


## The furniture that can be in the way of someone who looks from here.
func walls(from: Vector2, under := false) -> Array[Rect2]:
	var list := boxes.duplicate()
	if not under:
		list.append(map.table)
	# The giant looks out over the chair it sits in.
	return list.filter(func(box: Rect2) -> bool: return not box.grow(0.3).has_point(from))


## The same as ray(), for many looks from one place.
func ray_past(furniture: Array[Rect2], from: Vector2, to: Vector2) -> float:
	var best := 1.0
	for box in furniture:
		best = minf(best, _hit_box(from, to, box))
	for thing in map.rounds:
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
	if not big and at.y > WALL - radius and absf(at.x - map.hole.x) < HOLE_WIDTH and side > 0:
		return Vector2(clampf(at.x, map.hole.x - side, map.hole.x + side), minf(at.y, map.hole.y + 3.0))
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
