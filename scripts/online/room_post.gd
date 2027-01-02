class_name RoomPost
## Where two computers find each other before they can talk directly. It posts short messages on
## free public meeting servers (MQTT). Nothing of the game itself goes this way.

signal heard(message: Dictionary)

## Two, in case one is down. Every message goes to both.
const SERVERS: Array[String] = ["wss://broker.emqx.io:8084/mqtt", "wss://broker.hivemq.com:8884/mqtt"]
const PING_TIME := 25.0
const AGAIN_TIME := 3.0

var _code: RoomCode
var _name := ""
var _lines: Array[Line] = []
var _seen := {}
var _count := 0


## [param name] is who gets the messages: "host", or the secret name of a guest.
func open(code: RoomCode, name: String, servers := SERVERS) -> void:
	_code = code
	_name = name
	for server in servers:
		var line := Line.new()
		line.server = server
		line.topic = _topic(name)
		line.heard = _on_heard
		_lines.append(line)


func is_open() -> bool:
	return _lines.any(func(line: Line) -> bool: return line.ready)


func send(to: String, message: Dictionary) -> void:
	_count += 1
	message.id = "%s %d" % [_name, _count]
	message.from = _name
	var locked := _code.lock(message)
	for line in _lines:
		line.publish(_topic(to), locked)


func poll(delta: float) -> void:
	for line in _lines:
		line.poll(delta)


func close() -> void:
	for line in _lines:
		line.close()
	_lines.clear()


func _topic(name: String) -> String:
	return "tinyheist/1/%s/%s" % [_code.address, name]


func _on_heard(locked: PackedByteArray) -> void:
	var message := _code.unlock(locked)
	if message.is_empty() or _seen.has(message.get("id")):
		return
	_seen[message.get("id")] = true
	heard.emit(message)


## The connection to one server.
class Line:
	var server := ""
	var topic := ""
	var heard: Callable
	var ready := false

	var _socket: WebSocketPeer
	var _greeted := false
	var _wait := 0.0
	var _ping := 0.0
	var _age := 0.0
	var _got := PackedByteArray()

	func poll(delta: float) -> void:
		if not _socket:
			_wait -= delta
			if _wait <= 0.0:
				_connect()
			return
		_socket.poll()
		_age += delta
		match _socket.get_ready_state():
			WebSocketPeer.STATE_OPEN:
				if not _greeted:
					_greeted = true
					var hello := _text("MQTT") + PackedByteArray([4, 2, 0, 60]) + _text("th" + OS.get_entropy(8).hex_encode())
					_send(0x10, hello)
				while _socket and _socket.get_available_packet_count() > 0:
					_got.append_array(_socket.get_packet())
				_read()
				_ping -= delta
				if ready and _ping <= 0.0:
					_ping = PING_TIME
					_send(0xC0, PackedByteArray())
				if not ready and _age > 12.0:
					_lose()
			WebSocketPeer.STATE_CLOSED:
				_lose()
			_:
				if _age > 12.0:
					_lose()

	func publish(to: String, what: PackedByteArray) -> void:
		if ready:
			_send(0x30, _text(to) + what)

	func close() -> void:
		if _socket:
			_socket.close()
		_socket = null
		ready = false

	func _connect() -> void:
		_socket = WebSocketPeer.new()
		_socket.supported_protocols = PackedStringArray(["mqtt"])
		_socket.inbound_buffer_size = 1 << 17
		_greeted = false
		_age = 0.0
		_got.clear()
		if _socket.connect_to_url(server) != OK:
			_lose()

	func _lose() -> void:
		close()
		_wait = AGAIN_TIME

	func _send(kind: int, body: PackedByteArray) -> void:
		var packet := PackedByteArray([kind])
		var left := body.size()
		while true:
			packet.append((left & 127) | (128 if left > 127 else 0))
			left >>= 7
			if left == 0:
				break
		_socket.send(packet + body)

	func _read() -> void:
		while _got.size() >= 2:
			var length := 0
			var at := 1
			while true:
				if at >= _got.size():
					return
				length |= (_got[at] & 127) << (7 * (at - 1))
				at += 1
				if _got[at - 1] < 128:
					break
				if at > 4:
					_lose()
					return
			if _got.size() < at + length:
				return
			var kind := _got[0]
			var body := _got.slice(at, at + length)
			_got = _got.slice(at + length)
			match kind >> 4:
				2:
					if body.size() < 2 or body[1] != 0:
						_lose()
						return
					_send(0x82, PackedByteArray([0, 1]) + _text(topic) + PackedByteArray([0]))
				9:
					ready = true
					_ping = PING_TIME
				3:
					if body.size() >= 2:
						var skip := 2 + (body[0] << 8 | body[1]) + (2 if kind & 6 else 0)
						heard.call(body.slice(skip))

	static func _text(words: String) -> PackedByteArray:
		var bytes := words.to_utf8_buffer()
		return PackedByteArray([bytes.size() >> 8, bytes.size() & 255]) + bytes
