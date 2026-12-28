class_name Thieves
## The four thieves. Players.thief_at() says which one a player has.

const NAMES: Array[String] = ["Pip", "Bolt", "Mochi", "Fern"]
const COLORS: Array[Color] = [Color("ff5a4e"), Color("3fa9f5"), Color("ffc93c"), Color("57cc78")]
## Readable on white.
const DARK_COLORS: Array[Color] = [Color("8e2419"), Color("174f86"), Color("7a5200"), Color("1b6a3c")]
## Readable on the thief's own colour.
const TEXT_COLORS: Array[Color] = [Color.WHITE, Color.WHITE, Palette.INK, Palette.INK]
const PORTRAITS: Array[Texture2D] = [
	preload("res://assets/lobby/pip.webp"),
	preload("res://assets/lobby/bolt.webp"),
	preload("res://assets/lobby/mochi.webp"),
	preload("res://assets/lobby/fern.webp"),
]
