class_name HeistRules
## Every number that decides how a heist feels, in one place. Change them here after playing.
## They fit a Normal room. HeistDifficulty makes the other rooms easier or harder.
## Distances are in thief steps on the floor: a thief is about 1.7 tall and the room about 30 wide.

const ROUND_TIME := 180.0

# --- Moving
const SNEAK_SPEED := 2.6
const RUN_SPEED := 6.2
## Up to here on the stick a thief sneaks. From RUN_STICK on it runs at full speed.
const SNEAK_STICK := 0.62
const RUN_STICK := 0.92
const DEAD_ZONE := 0.18
const COIN_RUN_SPEED := 5.6
## How far a thief can reach.
const REACH := 1.0

# --- Loot: how many thieves it needs, what it is worth, and how fast that many carry it
const LOOT := {
	"coin": {needs = 1, value = 10, speed = 0.0, radius = 0.35},
	"cookie": {needs = 1, value = 10, speed = 0.0, radius = 0.35},
	"soap": {needs = 1, value = 10, speed = 0.0, radius = 0.35},
	"sock": {needs = 1, value = 10, speed = 0.0, radius = 0.35},
	"berry": {needs = 1, value = 10, speed = 0.0, radius = 0.35},
	"ring": {needs = 1, value = 150, speed = 0.0, radius = 0.4},
	"trophy": {needs = 1, value = 150, speed = 0.0, radius = 0.4},
	"cupcake": {needs = 1, value = 150, speed = 0.0, radius = 0.4},
	"perfume": {needs = 1, value = 150, speed = 0.0, radius = 0.4},
	"apple": {needs = 1, value = 150, speed = 0.0, radius = 0.4},
	"watch": {needs = 2, value = 200, speed = 2.8, radius = 0.95},
	"spoon": {needs = 2, value = 200, speed = 2.8, radius = 0.95},
	"brush": {needs = 2, value = 200, speed = 2.8, radius = 0.95},
	"key": {needs = 2, value = 200, speed = 2.8, radius = 0.95},
	"carrot": {needs = 2, value = 200, speed = 2.8, radius = 0.95},
	"phone": {needs = 4, value = 500, speed = 2.4, radius = 1.45},
	"cheese": {needs = 4, value = 500, speed = 2.4, radius = 1.45},
	"duck": {needs = 4, value = 500, speed = 2.4, radius = 1.45},
	"jewels": {needs = 4, value = 500, speed = 2.4, radius = 1.45},
	"can": {needs = 4, value = 500, speed = 2.4, radius = 1.45},
}
## Coins in the room: some for everyone, and more for each player. A bigger team also finds a third watch.
const COINS := 8
const COINS_EACH := 2
## With fewer players than the loot needs, the whole team is enough, but slower.
const SHORT_HANDED_SPEED := 0.72

# --- Climbing: up the ropes to the table top
## Height for each second.
const CLIMB_SPEED := 2.5
## How close to a rope you can start.
const CLIMB_REACH := 0.95
## Pushing against the edge of the table this long makes you jump off.
const JUMP_WAIT := 0.28
const JUMP_TIME := 0.5

# --- Noise, from 0 to 1. At 1 the giant wakes.
const NOISE_RUN := 0.085
const NOISE_BUMP := 0.07
const NOISE_DROP := 0.24
const NOISE_DROP_COIN := 0.03
## Rushing with big loot, instead of carrying it carefully.
const NOISE_RUSH := 0.05
## A loose board, each time someone steps on it.
const NOISE_BOARD := 0.16
const NOISE_VASE := 0.75
## Jumping off the table instead of climbing down.
const NOISE_JUMP := 0.16
## How fast it gets quiet again, after a moment without noise.
const NOISE_FADE := 0.05
const NOISE_FADE_WAIT := 0.7
## From here on the giant stirs in its sleep, as a warning.
const NOISE_STIR := 0.55

# --- The giant
const WAKE_TIME := 1.6
## First it looks around from where it slept, then it gets up and searches the room.
const LOOK_TIME := 2.8
const SEARCH_TIME := 17.0
const SEARCH_SPEED := 3.7
const SEARCH_WIDTH := deg_to_rad(42)
## How far it sees while it searches.
const SEARCH_SIGHT := 14.0
## Whoever is right in front of it when it opens its eyes is chased at once.
const WAKE_WIDTH := deg_to_rad(52)
const WAKE_SIGHT := 12.0
## This close it notices everyone in front and beside it, wherever it looks.
const NEAR_WIDTH := deg_to_rad(120)
const NEAR_SIGHT := 4.5
## Places it goes to, and how long it looks around at each.
const SEARCH_STOPS := 3
const STOP_TIME := 1.7
## Bending down to look under the table. It sees nothing until it is all the way down.
const PEEK_TIME := 2.6
const PEEK_DOWN := 0.9
const LOOK_ANGLE := deg_to_rad(74)
const LOOK_WIDTH := deg_to_rad(32)
const LOOK_SIGHT := 34.0
const HUNT_WIDTH := deg_to_rad(62)
## Seconds in sight before it is sure.
const NOTICE_TIME := 0.18
const NOTICE_NEAR_TIME := 0.1
const RISE_TIME := 1.1
## Only where it sleeps in a bed.
const LIE_DOWN_TIME := 1.7
const HUNT_TIME := 20.0
const HUNT_SPEED := 4.5
## Out of sight this long and it gives up.
const LOSE_TIME := 3.0
const GRAB_TIME := 1.7
## The moment in the grab when the hand reaches the floor.
const GRAB_HIT := 0.42
## The hand follows its target until this moment, then the target can still jump away.
const GRAB_AIM := 0.27
const GRAB_FOLLOW_SPEED := 5.4
const GRAB_RADIUS := 1.15
const CALM_SPEED := 3.4
## A runner this close can draw the giant away from someone else.
const DISTRACT_DISTANCE := 7.0

# --- Being caught: the giant lifts you up, carries you to the cage and drops you in
const LIFT_TIME := 0.8
const CARRY_SPEED := 4.4
const PUT_TIME := 1.4
## The moment in it when the hand lets go.
const PUT_DROP := 0.53
## Your friends have this long to open the cage. After that you are locked up until the end of the round.
const CAGE_TIME := 40.0
const CAGE_REACH := 1.1
## How long the lock takes one friend. Two are twice as fast.
const FREE_TIME := 2.0
## How fast the lock springs back when they let go.
const FREE_FADE := 0.15
## Alone, nobody can help: pushing the stick left and right shakes the lock open.
const WIGGLE_STEP := 0.08
## Just freed, the giant can't catch you for a moment.
const SAFE_TIME := 1.5
const LEAVE_TIME := 0.9

# --- Pushing and holding another thief
const HOLD_REACH := 1.4
## Letting go of the button this fast is a push. Longer is holding on.
const TAP_TIME := 0.22
const PUSH_SPEED := 10.5
const PUSH_SLOWS := 21.0
const PUSH_TIME := 0.42
const NOISE_PUSH := 0.03
## Walking with someone in your arms.
const HOLD_SPEED := 2.8
const HOLD_DISTANCE := 0.95
## Every shake of the stick gets you this much closer to breaking away.
const BREAK_STEP := 0.2
const BREAK_FADE := 0.25
## After that they can't take you again for a moment.
const BREAK_WAIT := 1.5


## More players make more noise together, so each one counts for less.
static func noise_share(players: int) -> float:
	return 1.0 / sqrt(maxi(1, players))
