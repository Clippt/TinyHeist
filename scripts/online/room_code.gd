class_name RoomCode
## The five letters friends type to get into the same room, and the lock on what is posted there.
##
## The meeting servers are public, so everything that goes over them is locked with a key made
## from the letters. Only someone who has the letters can read it.

const LENGTH := 5
## Without vowels, so no words come out by accident.
const LETTERS := "BCDFGHJKLMNPQRSTVWXZ"
## Makes trying every code slow.
const ROUNDS := 3000
const TAG := 16

var letters := ""
## Where this room's messages are posted. Says nothing about the letters.
var address := ""

var _lock: PackedByteArray
var _seal: PackedByteArray


static func make() -> RoomCode:
	var words := ""
	for number in OS.get_entropy(LENGTH * 2):
		# Numbers past the last full round would make some letters more common.
		if number < 240 and words.length() < LENGTH:
			words += LETTERS[number % LETTERS.length()]
	while words.length() < LENGTH:
		words += LETTERS[randi() % LETTERS.length()]
	return of(words)


static func of(words: String) -> RoomCode:
	var code := RoomCode.new()
	code.letters = clean(words)
	var key := ("tiny heist " + code.letters).to_utf8_buffer()
	for i in ROUNDS:
		key = _hash(key)
	code.address = _hash(key + "address".to_utf8_buffer()).hex_encode().left(24)
	code._lock = _hash(key + "lock".to_utf8_buffer())
	code._seal = _hash(key + "seal".to_utf8_buffer())
	return code


## Only the letters that can be in a code, in capitals.
static func clean(words: String) -> String:
	var result := ""
	for letter in words.to_upper():
		if letter in LETTERS and result.length() < LENGTH:
			result += letter
	return result


func lock(message: Dictionary) -> PackedByteArray:
	var plain := JSON.stringify(message).to_utf8_buffer()
	var fill := 16 - plain.size() % 16
	for i in fill:
		plain.append(fill)
	var start := OS.get_entropy(16)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, _lock, start)
	var locked := start + aes.update(plain)
	aes.finish()
	return locked + _hash(_seal + locked).slice(0, TAG)


## What was locked with the same letters, or an empty dictionary.
func unlock(locked: PackedByteArray) -> Dictionary:
	var end := locked.size() - TAG
	if end < 32 or end % 16 != 0 or _hash(_seal + locked.slice(0, end)).slice(0, TAG) != locked.slice(end):
		return {}
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, _lock, locked.slice(0, 16))
	var plain := aes.update(locked.slice(16, end))
	aes.finish()
	var message: Variant = JSON.parse_string(plain.slice(0, plain.size() - plain[-1]).get_string_from_utf8())
	return message if message is Dictionary else {}


static func _hash(data: PackedByteArray) -> PackedByteArray:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(data)
	return hashing.finish()
