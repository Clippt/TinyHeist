class_name OnlineLink
## The direct connection (WebRTC) between the host and one guest. One lane never loses anything,
## the other is for what is old a moment later, such as where everyone stands.

## Helps both computers find out how they can be reached from outside.
const HELPERS: Array[String] = ["stun:stun.l.google.com:19302", "stun:stun.cloudflare.com:3478"]
## A connection that drops out often comes back within this time.
const LOST_TIME := 7.0
const TOO_MUCH := 30000

## What it needs to tell the other side to get connected: kind and a dictionary.
var post: Callable
## Called with the bytes that came in, and whether they came over the sure lane.
var heard: Callable
## The secret name of the guest.
var guest := ""
## The guest's number in the room. The host is 1.
var machine := 0
## Tells this try to connect from an earlier one.
var number := 0
var age := 0.0
## The last round this guest has loaded.
var round_here := -1

var _peer: WebRTCPeerConnection
var _sure: WebRTCDataChannel
var _fast: WebRTCDataChannel
var _off_for := 0.0


## The host offers, the guest answers.
func open(as_host: bool) -> bool:
	_peer = WebRTCPeerConnection.new()
	_peer.session_description_created.connect(_on_description)
	_peer.ice_candidate_created.connect(func(media: String, index: int, name: String) -> void:
		post.call("way", {media = media, index = index, name = name}))
	if _peer.initialize({iceServers = [{urls = HELPERS}]}) != OK:
		return false
	_sure = _peer.create_data_channel("sure", {negotiated = true, id = 1})
	_fast = _peer.create_data_channel("fast", {negotiated = true, id = 2, ordered = false, maxRetransmits = 0})
	if not _sure or not _fast:
		return false
	if as_host:
		return _peer.create_offer() == OK
	return true


func _on_description(type: String, words: String) -> void:
	_peer.set_local_description(type, words)
	post.call("words", {type = type, words = words})


## Something the other side posted.
func take(kind: String, message: Dictionary) -> void:
	if kind == "words":
		_peer.set_remote_description(str(message.get("type")), str(message.get("words")))
	elif kind == "way":
		_peer.add_ice_candidate(str(message.get("media")), int(message.get("index", 0)), str(message.get("name")))


func is_open() -> bool:
	return _sure != null and _sure.get_ready_state() == WebRTCDataChannel.STATE_OPEN \
			and _fast.get_ready_state() == WebRTCDataChannel.STATE_OPEN


func is_lost() -> bool:
	return _off_for > LOST_TIME


func poll(delta: float) -> void:
	age += delta
	_peer.poll()
	var state := _peer.get_connection_state()
	if state in [WebRTCPeerConnection.STATE_FAILED, WebRTCPeerConnection.STATE_CLOSED]:
		_off_for = LOST_TIME + 1.0
	elif state == WebRTCPeerConnection.STATE_DISCONNECTED or _sure.get_ready_state() == WebRTCDataChannel.STATE_CLOSED:
		_off_for += delta
	else:
		_off_for = 0.0
	for lane: WebRTCDataChannel in [_sure, _fast]:
		lane.poll()
		while lane.get_available_packet_count() > 0:
			heard.call(lane.get_packet(), lane == _sure)


func send(bytes: PackedByteArray, sure: bool) -> void:
	if not is_open():
		return
	if sure:
		_sure.put_packet(bytes)
	elif _fast.get_buffered_amount() < TOO_MUCH:
		_fast.put_packet(bytes)


func close() -> void:
	if _peer:
		_peer.close()
