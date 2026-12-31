class_name Thieves
## The thieves to choose from, and the colours of the four players.
##
## Any player can pick any thief. The clothes take the player's colour, so two
## players with the same thief are still easy to tell apart.

const NAMES: Array[String] = ["Pip", "Bolt", "Mochi", "Tad", "Monty", "Juno", "Dot"]
## The player whose colour each thief wears in the pictures and models.
const DRAWN_FOR: Array[int] = [0, 1, 2, 3, 0, 2, 1]
## Each player's colour as clothes show it in the pictures, measured with their light and shade.
const DRAWN_COLORS: Array[Color] = [Color("e5433e"), Color("207cd3"), Color("e7ca26"), Color("3bce88")]

## The colour of each player, by place.
const COLORS: Array[Color] = [Color("ff5a4e"), Color("3fa9f5"), Color("ffc93c"), Color("57cc78")]
## Readable on white.
const DARK_COLORS: Array[Color] = [Color("8e2419"), Color("174f86"), Color("7a5200"), Color("1b6a3c")]
## Readable on the player's own colour.
const TEXT_COLORS: Array[Color] = [Color.WHITE, Color.WHITE, Palette.INK, Palette.INK]
const PORTRAITS: Array[Texture2D] = [
	preload("res://assets/lobby/pip.webp"),
	preload("res://assets/lobby/bolt.webp"),
	preload("res://assets/lobby/mochi.webp"),
	preload("res://assets/lobby/tad.webp"),
	preload("res://assets/lobby/monty.webp"),
	preload("res://assets/lobby/juno.webp"),
	preload("res://assets/lobby/dot.webp"),
]


## What portrait.gdshader needs to dress a thief in a player's colour:
## the hue it has, the hue it gets, and how much to scale saturation and brightness.
static func recolor(thief: int, place: int) -> Vector4:
	var from := DRAWN_COLORS[DRAWN_FOR[thief]]
	var to := DRAWN_COLORS[place]
	return Vector4(from.h, to.h, to.s / from.s, to.v / from.v)
