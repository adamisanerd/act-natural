class_name Online
extends Node
## Browser multiplayer. The host's browser runs the game, and friends connect
## straight to it over WebRTC. A matchmaking server only introduces them:
## it speaks the PeerServer protocol (github.com/peers/peerjs-server), so you
## can run your own and change Tuning.MATCHMAKER.

signal opened(peer: WebRTCMultiplayerPeer)
signal failed(text: String)
signal progress(text: String)

const LETTERS := "BCDFGHJKLMNPQRSTVWXZ" ## No vowels, so codes can't spell anything.
const PREFIX := "act-natural-v1-"
## STUN finds a direct path. TURN relays when there isn't one: these are the PeerJS
## project's shared servers, with the public login its own library ships with.
const ICE := { "iceServers": [
	{ "urls": ["stun:stun.l.google.com:19302", "stun:stun.cloudflare.com:3478"] },
	{ "urls": ["turn:eu-0.turn.peerjs.com:3478", "turn:us-0.turn.peerjs.com:3478"], "username": "peerjs", "credential": "peerjsp" },
] }
const DIAL_TIME := 9.0 ## A busy matchmaker sometimes hangs instead of answering.
const DIAL_TRIES := 6
const KNOCK_TIME := 12.0 ## Then knock again: the host may have been in another app.
const KNOCK_TRIES := 15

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
var dials := 0
var knocks := 0
var answers := 0 ## Knocks the host heard. Heard but not connected = a blocked network.
var is_open := false ## Has the matchmaker ever let us in?
var up := false ## Is it letting us in right now?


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
	up = false
	dials = 0
	knocks = 0
	answers = 0
	code = ""
	_stay_awake(false)


## Browsers freeze games in hidden tabs. The page has a timer that keeps this one
## going, so a host can switch away to send the link. (See head_include in
## export_presets.cfg.)
func _stay_awake(on: bool) -> void:
	JavaScriptBridge.eval("window.keepAwake = %s" % ("true" if on else "false"), true)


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
	_stay_awake(true)
	dials += 1
	waiting = DIAL_TIME
	up = false
	if socket: socket.close()
	socket = WebSocketPeer.new()
	if dials > 1 and not is_open:
		progress.emit("The matchmaker is busy. Trying again (%d of %d)..." % [dials, DIAL_TRIES])
	if socket.connect_to_url("%s?key=peerjs&id=%s&token=%s&version=1.5.4" % [Tuning.MATCHMAKER, my_name, token]) != OK:
		waiting = 2.0


func _dial_failed() -> void:
	if hosting and is_open: # Players already in are fine. Keep redialing so more can join.
		_dial()
	elif dials < DIAL_TRIES:
		_dial()
	else:
		_fail("The matchmaker isn't answering. Wait a minute and try again. (Code M1)")


## Ask the host to let us in. Each knock is a fresh connection.
func _knock() -> void:
	knocks += 1
	if knocks > KNOCK_TRIES:
		if answers > 0:
			_fail("Found the host, but a network is blocking the connection. Try everyone on Wi-Fi, or switch Wi-Fi networks. (Code N1)")
		else:
			_fail("Nobody answered at room %s. Is the host on the game screen? (Code H1)" % code)
		return
	waiting = KNOCK_TIME
	if knocks == 1: progress.emit("Knocking on the store's door...")
	elif answers > 1: progress.emit("Found the host. Having trouble connecting, still trying...")
	else: progress.emit("Waiting for the host to come back to the game... (room %s)" % code)
	links.clear()
	peer = WebRTCMultiplayerPeer.new()
	var id := randi_range(2, 2147483646)
	peer.create_client(id)
	var conn := _link(PREFIX + code, 1, id)
	if conn:
		conn.create_offer()
		opened.emit(peer)


func _fail(text: String) -> void:
	close()
	failed.emit(text)


func _process(dt: float) -> void:
	if socket == null:
		return
	if not hosting and peer and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		socket.close() # Introduced. The matchmaker's job is done.
		socket = null
		return
	dt = minf(dt, 0.5) # After a nap, don't count the time asleep.
	socket.poll()
	var state := socket.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		beat -= dt
		if beat <= 0:
			beat = 5.0
			socket.send_text('{"type":"HEARTBEAT"}')
		while socket and socket.get_available_packet_count() > 0:
			var m = JSON.parse_string(socket.get_packet().get_string_from_utf8())
			if m is Dictionary: _heard(m)
		if socket == null: return
	if not up:
		if state == WebSocketPeer.STATE_CLOSED: waiting = minf(waiting, 2.0)
		waiting -= dt
		if waiting <= 0: _dial_failed()
		return
	if state == WebSocketPeer.STATE_CLOSED:
		dials = 0
		_dial()
		return
	if not hosting:
		waiting -= dt
		if waiting <= 0: _knock()
		return
	for who in links.keys(): # Forget introductions that never worked out.
		links[who].age += dt
		if links[who].age > 40.0: _forget(who)


func _forget(who: String) -> void:
	var id: int = links[who].id
	if peer.has_peer(id) and not peer.get_peer(id).connected:
		peer.remove_peer(id)
	links.erase(who)


func _send(type: String, to: String, payload: Dictionary) -> void:
	if socket and socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		socket.send_text(JSON.stringify({ type = type, dst = to, payload = payload }))


## Messages come from strangers on the internet, so check every field.
func _heard(m: Dictionary) -> void:
	var from := str(m.get("src", ""))
	var p: Dictionary = m.payload if m.get("payload") is Dictionary else {}
	match m.get("type"):
		"OPEN":
			up = true
			dials = 0
			var first := not is_open
			is_open = true
			if not hosting:
				_knock()
			elif first:
				peer = WebRTCMultiplayerPeer.new()
				peer.create_server()
				opened.emit(peer)
		"ID-TAKEN":
			if hosting and not is_open:
				_new_code()
			waiting = minf(waiting, 2.0)
		"OFFER":
			if not hosting or peer == null: return
			var id := int(p.get("id", 0))
			if id < 2 or id > 2147483646 or peer.has_peer(id) or not p.get("sdp") is String: return
			if links.has(from): _forget(from) # They knocked again.
			if peer.get_peers().size() >= Tuning.MAX_PLAYERS - 1:
				_send("ANSWER", from, { id = id, full = true })
				return
			var conn := _link(from, id, id)
			if conn: conn.set_remote_description("offer", p.sdp)
		"ANSWER":
			if hosting or not links.has(from): return
			if p.get("full", false):
				_fail("That store is full.")
			elif int(p.get("id", 0)) == links[from].joiner and p.get("sdp") is String:
				answers += 1
				links[from].conn.set_remote_description("answer", p.sdp)
		"CANDIDATE":
			if links.has(from) and int(p.get("id", 0)) == links[from].joiner and p.get("mid") is String and p.get("sdp") is String:
				links[from].conn.add_ice_candidate(p.mid, int(p.get("index", 0)), p.sdp)


func _link(who: String, id: int, joiner_id: int) -> WebRTCPeerConnection:
	var conn := WebRTCPeerConnection.new()
	if conn.initialize(ICE) != OK or peer.add_peer(conn, id) != OK:
		_fail("This browser can't do online play.")
		return null
	links[who] = { conn = conn, id = id, joiner = joiner_id, age = 0.0 }
	conn.session_description_created.connect(func(type: String, sdp: String) -> void:
		conn.set_local_description(type, sdp)
		_send(type.to_upper(), who, { id = joiner_id, sdp = sdp }))
	conn.ice_candidate_created.connect(func(mid: String, index: int, sdp: String) -> void:
		_send("CANDIDATE", who, { id = joiner_id, mid = mid, index = index, sdp = sdp }))
	return conn
