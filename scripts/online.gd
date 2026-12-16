class_name Online
extends Node
## Browser multiplayer. The host's browser runs the game, and friends connect
## straight to it over WebRTC. A matchmaking server only introduces them:
## it speaks the PeerServer protocol (github.com/peers/peerjs-server), so you
## can run your own and change Tuning.MATCHMAKER.

signal opened(peer: WebRTCMultiplayerPeer)
signal failed(text: String)

const LETTERS := "BCDFGHJKLMNPQRSTVWXZ" ## No vowels, so codes can't spell anything.
const PREFIX := "act-natural-v1-"
const ICE := { "iceServers": [{ "urls": ["stun:stun.l.google.com:19302"] }] }
const GIVE_UP := 20.0

var code := ""
var hosting := false
var peer: WebRTCMultiplayerPeer
var socket: WebSocketPeer
var my_name := ""
var token := ""
var links := {} ## Matchmaker name -> { conn, id, age }
var beat := 0.0
var retry := 0.0
var waiting := 0.0
var is_open := false


func host() -> void:
	close()
	hosting = true
	_new_code()
	_dial()


func join(room: String) -> void:
	close()
	code = clean_code(room)
	if code.length() != 5:
		failed.emit("Room codes are 5 letters.")
		return
	my_name = PREFIX + _random(16)
	_dial()


func close() -> void:
	if socket: socket.close()
	socket = null
	peer = null
	links.clear()
	hosting = false
	is_open = false
	code = ""


static func clean_code(text: String) -> String:
	var out := ""
	for c in text.to_upper():
		if c in LETTERS: out += c
	return out.left(5)


func _random(n: int) -> String:
	var out := ""
	for i in n: out += LETTERS[randi() % LETTERS.length()]
	return out


func _new_code() -> void:
	code = _random(5)
	my_name = PREFIX + code


func _dial() -> void:
	if token == "": token = _random(12)
	waiting = GIVE_UP
	socket = WebSocketPeer.new()
	if socket.connect_to_url("%s?key=peerjs&id=%s&token=%s&version=1.5.4" % [Tuning.MATCHMAKER, my_name, token]) != OK:
		_fail("Couldn't reach the matchmaker.")


func _fail(text: String) -> void:
	close()
	failed.emit(text)


func _process(dt: float) -> void:
	if socket == null:
		return
	if peer == null or (not hosting and peer.get_peers().is_empty()):
		waiting -= dt
		if waiting <= 0:
			_fail("Couldn't connect. Check the code. Some work, school and phone networks block this kind of connection.")
			return
	elif not hosting and peer.get_peer(1).get("connected", false):
		socket.close() # Introduced. The matchmaker's job is done.
		socket = null
		return
	elif not hosting:
		waiting -= dt
		if waiting <= 0:
			_fail("Found the room, but couldn't connect to it. Try another network, such as Wi-Fi instead of mobile data.")
			return
	for who in links.keys(): # Forget introductions that never worked out.
		links[who].age += dt
		if hosting and links[who].age > GIVE_UP:
			var id: int = links[who].id
			if peer.has_peer(id) and not peer.get_peer(id).connected:
				peer.remove_peer(id)
			links.erase(who)
	socket.poll()
	match socket.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			beat -= dt
			if beat <= 0:
				beat = 5.0
				socket.send_text('{"type":"HEARTBEAT"}')
			while socket and socket.get_available_packet_count() > 0:
				var m = JSON.parse_string(socket.get_packet().get_string_from_utf8())
				if m is Dictionary: _heard(m)
		WebSocketPeer.STATE_CLOSED:
			if not is_open:
				_fail("Couldn't reach the matchmaker. Check your internet connection.")
			elif hosting: # Players already in are fine. Redial so more can join.
				retry -= dt
				if retry <= 0:
					retry = 4.0
					_dial()
			elif peer == null:
				_fail("Lost the matchmaker. Try again.")


func _send(type: String, to: String, payload: Dictionary) -> void:
	if socket and socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		socket.send_text(JSON.stringify({ type = type, dst = to, payload = payload }))


## Messages come from strangers on the internet, so check every field.
func _heard(m: Dictionary) -> void:
	var from := str(m.get("src", ""))
	var p: Dictionary = m.payload if m.get("payload") is Dictionary else {}
	match m.get("type"):
		"OPEN":
			if is_open: return
			is_open = true
			peer = WebRTCMultiplayerPeer.new()
			if hosting:
				peer.create_server()
			else:
				var id := randi_range(2, 2147483646)
				peer.create_client(id)
				var conn := _link(PREFIX + code, 1, id)
				if conn == null: return
				conn.create_offer()
			opened.emit(peer)
		"ID-TAKEN":
			if hosting and not is_open:
				_new_code()
				_dial()
		"OFFER":
			if not hosting or peer == null or links.has(from): return
			var id := int(p.get("id", 0))
			if id < 2 or id > 2147483646 or peer.has_peer(id) or not p.get("sdp") is String: return
			if peer.get_peers().size() >= Tuning.MAX_PLAYERS - 1:
				_send("ANSWER", from, { full = true })
				return
			var conn := _link(from, id, id)
			if conn: conn.set_remote_description("offer", p.sdp)
		"ANSWER":
			if hosting or not links.has(from): return
			if p.get("full", false):
				_fail("That store is full.")
			elif p.get("sdp") is String:
				links[from].conn.set_remote_description("answer", p.sdp)
		"CANDIDATE":
			if links.has(from) and p.get("mid") is String and p.get("sdp") is String:
				links[from].conn.add_ice_candidate(p.mid, int(p.get("index", 0)), p.sdp)
		"EXPIRE":
			if not hosting:
				_fail("No store with the code %s. Is the host still there?" % code)


func _link(who: String, id: int, joiner_id: int) -> WebRTCPeerConnection:
	var conn := WebRTCPeerConnection.new()
	if conn.initialize(ICE) != OK or peer.add_peer(conn, id) != OK:
		_fail("This browser can't do online play.")
		return null
	links[who] = { conn = conn, id = id, age = 0.0 }
	conn.session_description_created.connect(func(type: String, sdp: String) -> void:
		conn.set_local_description(type, sdp)
		_send(type.to_upper(), who, { id = joiner_id, sdp = sdp }))
	conn.ice_candidate_created.connect(func(mid: String, index: int, sdp: String) -> void:
		_send("CANDIDATE", who, { mid = mid, index = index, sdp = sdp }))
	return conn
