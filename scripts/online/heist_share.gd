class_name HeistShare
## Writes down how a heist looks at one moment, in a few hundred bytes, and reads it again.

const KIND := 2
const FAR := 1000.0
const TURN := 10000.0

static var _clip_names: Array = []


static func _clips(giant: HeistGiant) -> Array:
	if _clip_names.is_empty():
		_clip_names = giant.figure.clip_names()
	return _clip_names


static func pack(heist: Heist, round_now: int, clock: int) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	out.put_u8(KIND)
	out.put_u16(round_now & 0xffff)
	out.put_u32(clock & 0xffffffff)
	out.put_half(heist.noise)
	out.put_u16(heist.score)
	out.put_float(heist.time_left)
	out.put_half(heist.leaving)
	out.put_u8(_bits([heist.room.has_vase, heist.woken, heist.caught, heist.over, heist.cage.is_lid_open()]))
	out.put_half(heist.cage.freedom)
	out.put_u8(heist.cage.prisoners.size())
	for thief in heist.cage.prisoners:
		out.put_u8(heist.thieves.find(thief))
	_put_giant(out, heist)
	out.put_u8(heist.thieves.size())
	for thief in heist.thieves:
		_put_thief(out, heist, thief)
	out.put_u8(heist.loot.size())
	for thing in heist.loot:
		_put_spot(out, thing.at)
		_put_turn(out, thing.turn)
		out.put_u8(_bits([thing.stolen, thing.up]))
		out.put_u8(thing.carriers.size())
		for carrier: HeistThief in thing.carriers:
			out.put_8(heist.thieves.find(carrier))
	return out.data_array


static func _put_giant(out: StreamPeerBuffer, heist: Heist) -> void:
	var giant := heist.giant
	out.put_u8(giant.state)
	_put_spot(out, giant.at)
	_put_turn(out, giant.facing)
	_put_turn(out, giant.look)
	out.put_half(giant._time)
	out.put_half(giant._stop_time)
	out.put_half(giant.hunt_left)
	_put_spot(out, giant.hand)
	out.put_u8(_bits([giant.bent, giant.hand_up, giant.is_peeking(), giant.pose_loops]))
	out.put_8(heist.thieves.find(giant.target))
	out.put_u8(_clips(giant).find(giant.figure.clip))
	out.put_float(giant.figure.phase)


static func _put_thief(out: StreamPeerBuffer, heist: Heist, thief: HeistThief) -> void:
	out.put_u8(thief.state)
	_put_spot(out, thief.at)
	out.put_16(roundi(thief.height * FAR))
	_put_turn(out, thief.facing)
	out.put_half(thief.speed)
	out.put_u8(_bits([thief.up, thief.jumping, thief.freeing, thief.hunted, thief._shoved > 0.0, thief.gone]))
	out.put_8(thief.rope)
	out.put_8(heist.thieves.find(thief.holding))
	out.put_8(heist.thieves.find(thief.held_by))
	out.put_8(heist.loot.find(thief.loot))
	out.put_half(thief._pushing)
	out.put_half(thief.freedom)
	out.put_half(thief.cage_left)
	out.put_half(thief.hold_time)
	out.put_u8(mini(thief.holds, 255))
	out.put_u32(Online.heard_from(thief.device))


## Everything from pack(), by name. Empty when the bytes are something else.
static func read(bytes: PackedByteArray) -> Dictionary:
	var from := StreamPeerBuffer.new()
	from.data_array = bytes
	if bytes.size() < 60 or from.get_u8() != KIND:
		return {}
	var picture := {round = from.get_u16(), clock = from.get_u32(), noise = from.get_half(), score = from.get_u16(),
		time_left = from.get_float(), leaving = from.get_half()}
	var flags := from.get_u8()
	picture.has_vase = _bit(flags, 0)
	picture.woken = _bit(flags, 1)
	picture.caught = _bit(flags, 2)
	picture.over = _bit(flags, 3)
	picture.lid = _bit(flags, 4)
	picture.freedom = from.get_half()
	picture.prisoners = range(from.get_u8()).map(func(_i: int) -> int: return from.get_u8())
	picture.giant = _read_giant(from)
	picture.thieves = range(from.get_u8()).map(func(_i: int) -> Dictionary: return _read_thief(from))
	picture.loot = range(from.get_u8()).map(func(_i: int) -> Dictionary: return _read_loot(from))
	return picture


static func _read_giant(from: StreamPeerBuffer) -> Dictionary:
	var giant := {state = from.get_u8(), at = _spot(from), facing = _turn(from), look = _turn(from), time = from.get_half(),
		stop_time = from.get_half(), hunt_left = from.get_half(), hand = _spot(from)}
	var flags := from.get_u8()
	giant.bent = _bit(flags, 0)
	giant.hand_up = _bit(flags, 1)
	giant.peeking = _bit(flags, 2)
	giant.loops = _bit(flags, 3)
	giant.target = from.get_8()
	giant.clip = from.get_u8()
	giant.phase = from.get_float()
	return giant


static func _read_thief(from: StreamPeerBuffer) -> Dictionary:
	var thief := {state = from.get_u8(), at = _spot(from), height = from.get_16() / FAR, facing = _turn(from), speed = from.get_half()}
	var flags := from.get_u8()
	thief.up = _bit(flags, 0)
	thief.jumping = _bit(flags, 1)
	thief.freeing = _bit(flags, 2)
	thief.hunted = _bit(flags, 3)
	thief.shoved = _bit(flags, 4)
	thief.gone = _bit(flags, 5)
	thief.merge({rope = from.get_8(), holding = from.get_8(), held_by = from.get_8(), loot = from.get_8(), pushing = from.get_half(),
		freedom = from.get_half(), cage_left = from.get_half(), hold_time = from.get_half(), holds = from.get_u8(), heard = from.get_u32()})
	return thief


static func _read_loot(from: StreamPeerBuffer) -> Dictionary:
	var thing := {at = _spot(from), turn = _turn(from)}
	var flags := from.get_u8()
	thing.stolen = _bit(flags, 0)
	thing.up = _bit(flags, 1)
	thing.carriers = range(from.get_u8()).map(func(_i: int) -> int: return from.get_8())
	return thing


static func clip_name(giant: HeistGiant, number: int) -> String:
	return _clips(giant)[number]


static func _bits(answers: Array) -> int:
	var bits := 0
	for i in answers.size():
		if answers[i]:
			bits |= 1 << i
	return bits


static func _bit(bits: int, i: int) -> bool:
	return bits & (1 << i) != 0


static func _put_spot(out: StreamPeerBuffer, at: Vector2) -> void:
	out.put_16(clampi(roundi(at.x * FAR), -32768, 32767))
	out.put_16(clampi(roundi(at.y * FAR), -32768, 32767))


static func _spot(from: StreamPeerBuffer) -> Vector2:
	return Vector2(from.get_16(), from.get_16()) / FAR


static func _put_turn(out: StreamPeerBuffer, angle: float) -> void:
	out.put_16(roundi(wrapf(angle, -PI, PI) * TURN))


static func _turn(from: StreamPeerBuffer) -> float:
	return from.get_16() / TURN
