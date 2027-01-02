class_name HeistCage
extends Node3D
## The old birdcage where the giant locks up everyone it catches. Friends can open it for a while.

signal opened(prisoners: Array[HeistThief])
signal locked_for_good(thief: HeistThief)

const SIZE := 1.75
const FLOOR := 0.34
const RIM := 2.55
## Where the prisoners stand in it.
const PLACES: Array[Vector2] = [Vector2(-0.62, 0.3), Vector2(0.62, 0.3), Vector2(0, -0.72), Vector2(0, 1.0)]

var at := Vector2.ZERO
## In the order they came in.
var prisoners: Array[HeistThief] = []
## How far the lock is open, from 0 to 1.
var freedom := 0.0
## True while someone works on the lock.
var helped := false

var _lid := MeshInstance3D.new()
var _lid_open := 0.0
var _open_for := 0.0
var _rattle := 0.0


func _ready() -> void:
	position = HeistFloor.spot(at)
	var base := MeshInstance3D.new()
	base.mesh = load(HeistFigure.MODELS + "cage.res")
	_lid.mesh = load(HeistFigure.MODELS + "cage_top.res")
	# The hinge is at the back.
	_lid.position = Vector3(0, RIM, -1.62)
	for part: MeshInstance3D in [base, _lid]:
		part.material_override = HeistFigure.make_material()
		add_child(part)


## Those who can still be freed.
func waiting() -> Array[HeistThief]:
	return prisoners.filter(func(thief: HeistThief) -> bool: return thief.state == HeistThief.State.CAGED)


## Seconds until the first of them is locked up for good.
func time_left() -> float:
	return waiting().reduce(func(least: float, thief: HeistThief) -> float: return minf(least, thief.cage_left), INF)


func put_in(thief: HeistThief) -> void:
	thief.lock_up(at + PLACES[prisoners.size()])
	prisoners.append(thief)
	open_lid(0.5)


func open_lid(seconds: float) -> void:
	_open_for = seconds


func is_lid_open() -> bool:
	return _open_for > 0.0


func in_reach(from: Vector2) -> bool:
	return from.distance_to(at) < SIZE + HeistRules.CAGE_REACH


func help(delta: float) -> void:
	helped = true
	freedom += delta / HeistRules.FREE_TIME


func tick(delta: float) -> void:
	for thief in prisoners:
		thief.stay_in_cage(delta)
	var locked := waiting()
	if locked.is_empty():
		freedom = 0.0
	if freedom >= 1.0:
		freedom = 0.0
		prisoners = prisoners.filter(func(thief: HeistThief) -> bool: return thief not in locked)
		open_lid(1.0)
		opened.emit(locked)
	elif not helped:
		freedom = maxf(0.0, freedom - HeistRules.FREE_FADE * delta)
		for thief in locked:
			thief.cage_left -= delta
			if thief.cage_left <= 0.0:
				thief.stay_locked_up()
				locked_for_good.emit(thief)
	helped = false


func show_place(delta: float) -> void:
	_open_for -= delta
	_lid_open = move_toward(_lid_open, 1.0 if _open_for > 0.0 else 0.0, delta * 5.0)
	_lid.rotation.x = -1.75 * smoothstep(0.0, 1.0, _lid_open)
	_rattle = move_toward(_rattle, 1.0 if freedom > 0.0 else 0.0, delta * 6.0)
	rotation.z = 0.02 * _rattle * sin(Time.get_ticks_msec() * 0.035)
