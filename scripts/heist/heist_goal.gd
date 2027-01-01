class_name HeistGoal
extends RefCounted
## One thing to do in a room. Every room has three, and each one is worth a star.
## The first is always an amount of loot. Goals about being careful only count once that is reached,
## because doing nothing at all would be careful too.

enum Kind { SCORE, STEAL, KEEP_WHOLE, KEEP_ASLEEP, KEEP_FREE, EARLY }
enum State { OPEN, DONE, LOST }

var kind := Kind.SCORE
var words := ""
## Loot worth this much, this many things, or this many seconds left.
var amount := 0
## What to steal, for STEAL.
var loot := ""


static func make(what: Kind, line: String, many := 0, thing := "") -> HeistGoal:
	var goal := HeistGoal.new()
	goal.kind = what
	goal.words = line
	goal.amount = many
	goal.loot = thing
	return goal


## [param heist] is a Heist. Naming it here would make every script that knows a room load the whole heist.
func state(heist: Node) -> State:
	match kind:
		Kind.SCORE:
			return State.DONE if heist.score >= amount else State.LOST if heist.over else State.OPEN
		Kind.STEAL:
			return State.DONE if heist.stolen.get(loot, 0) >= amount else State.LOST if heist.over else State.OPEN
	if _is_spoiled(heist):
		return State.LOST
	if not heist.over:
		return State.OPEN
	return State.DONE if heist.score >= heist.map.goals[0].amount else State.LOST


func _is_spoiled(heist: Node) -> bool:
	match kind:
		Kind.KEEP_WHOLE:
			return not heist.room.has_vase
		Kind.KEEP_ASLEEP:
			return heist.woken
		Kind.KEEP_FREE:
			return heist.caught
		Kind.EARLY:
			return heist.time_left < amount
	return false


## How far along it is, such as "3/6", or nothing when there is nothing to count.
func progress(heist: Node) -> String:
	if kind != Kind.STEAL or amount < 2 or state(heist) != State.OPEN:
		return ""
	return "%d/%d" % [heist.stolen.get(loot, 0), amount]
