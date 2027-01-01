class_name HeistDifficulty
extends RefCounted
## How hard a room is. Each room has its own, and they get harder from one room to the next.
## These numbers change the ones in HeistRules, which are right for Normal.

const LEVELS := 5

static var _all: Array[HeistDifficulty] = []

## From 1 to LEVELS.
var level := 1
var title := ""
var color := Color.WHITE
## What to expect, in one line on the map screen.
var words := ""
var round_time := HeistRules.ROUND_TIME
## Every noise counts this many times.
var noise := 1.0
## How fast the giant searches and hunts, and how long.
var speed := 1.0
var search_time := HeistRules.SEARCH_TIME
var hunt_time := HeistRules.HUNT_TIME
## How long it has to see you before it is sure.
var notice := 1.0
## How long friends have to open the cage.
var cage_time := HeistRules.CAGE_TIME


static func of(wanted: int) -> HeistDifficulty:
	if _all.is_empty():
		_all = [
			_make(1, "Easy", Color("57cc78"), "The giant sleeps deeply and is slow on its feet.", 200, 0.8, 0.85, 13, 14, 1.8, 50),
			_make(2, "Normal", Color("4fb8e8"), "Keep quiet, and hide when the giant wakes up.", HeistRules.ROUND_TIME,
					1.0, 1.0, HeistRules.SEARCH_TIME, HeistRules.HUNT_TIME, 1.0, HeistRules.CAGE_TIME),
			_make(3, "Tricky", Color("ffc93c"), "The giant hears more and gets to you sooner.", 180, 1.1, 1.06, 18, 21, 0.9, 38),
			_make(4, "Hard", Color("ff8a3c"), "A light sleeper that searches for longer.", 170, 1.2, 1.12, 20, 23, 0.8, 34),
			_make(5, "Expert", Color("f0443a"), "It hears everything and is almost as fast as you.", 160, 1.3, 1.19, 22, 26, 0.7, 30),
		]
	return _all[wanted - 1]


static func _make(level_now: int, name: String, paint: Color, line: String, time: float, loud: float, fast: float,
		search: float, hunt: float, sure: float, cage: float) -> HeistDifficulty:
	var made := HeistDifficulty.new()
	made.level = level_now
	made.title = name
	made.color = paint
	made.words = line
	made.round_time = time
	made.noise = loud
	made.speed = fast
	made.search_time = search
	made.hunt_time = hunt
	made.notice = sure
	made.cage_time = cage
	return made


## What is different here, as pairs of a word and a value.
func facts() -> Array[Array]:
	return [
		["Time", clock(round_time)],
		["Noise", "Normal" if noise == 1.0 else "%+d%%" % roundi((noise - 1.0) * 100)],
		["Giant speed", "Normal" if speed == 1.0 else "%+d%%" % roundi((speed - 1.0) * 100)],
		["Cage", "%d s" % roundi(cage_time)],
	]


static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]
