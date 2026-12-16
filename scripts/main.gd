extends Node3D
## Menus, networking, camera and HUD. The host runs Sim; everyone else sends
## buttons and draws what they're told.

enum Screen { MENU, LOBBY, GAME, RESULTS }

var screen := Screen.MENU
var store := Store.new()
var sfx := Sfx.new()
var online := Online.new()
var pad := TouchPad.new()
var sun := DirectionalLight3D.new()
var web := OS.has_feature("web")
var touch := false ## True once someone taps the screen. A mouse switches it back.
var cam := Camera3D.new()
var crowd := Node3D.new()
var puppets: Array[Puppet] = []

# Host only.
var sim: Sim
var lobby := {} ## peer -> costume pick (0 = still choosing). Never sent to clients.
var round_no := 0
var practice := "" ## "", "searcher" or "hider"
var snapshot_wait := 0.0

# This player.
var my_id := -1
var am_cop := false
var my_costume := 0
var caught := false
var cam_yaw := PI
var cam_pitch := -0.45
var time_left := 0.0
var blending := false
var squeak_wait := 0.0

var ui := CanvasLayer.new()
var menu: Control
var lobby_box: Control
var results: Control
var hud: Control
var status: Label
var ip_box: LineEdit
var hint: Label
var who: Label
var pick_buttons: Array[Button] = []
var start_button: Button
var invite_button: Button
var share_button: Button
var leave_button: Button
var room_label: Label
var room_note: Label
var click_me: Label
var again_button: Button
var results_text: Label
var timer_label: Label
var banner: Label
var banner_left := 0.0
var reveal: Label
var reveal_left := 0.0
var help: Label
var blindfold: ColorRect


func _ready() -> void:
	_make_inputs()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("fbeedb")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.5
	add_child(env)
	sun.rotation_degrees = Vector3(-60, 35, 0)
	sun.light_energy = 0.62
	add_child(sun)
	store.build(self)
	add_child(crowd)
	add_child(cam)
	add_child(sfx)
	add_child(online)
	cam.fov = 65
	_make_ui()
	get_tree().root.size_changed.connect(_fit_screen)
	_fit_screen()
	pad.looked.connect(func(d: Vector2) -> void: _look(d * 1.7))
	pad.pushed.connect(func(i: int) -> void: _press.rpc_id(1, i))
	online.opened.connect(_on_online)
	online.progress.connect(func(t: String) -> void: status.text = t)
	online.failed.connect(func(t: String) -> void: _leave(t))
	multiplayer.peer_connected.connect(_on_peer_joined)
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.connected_to_server.connect(func() -> void: _show(Screen.LOBBY))
	multiplayer.connection_failed.connect(func() -> void: if not web: _leave("Couldn't connect. Check the address, and that the host's firewall allows UDP port %d." % Tuning.PORT))
	multiplayer.server_disconnected.connect(func() -> void: _leave("The host left the store."))
	_show(Screen.MENU)
	# Shortcuts for testing: godot -- --host   or   godot -- --join=192.168.1.20
	for a in OS.get_cmdline_user_args():
		if a == "--host": _host()
		elif a.begins_with("--join="): _join(a.trim_prefix("--join="))
	if web:
		var room := Online.clean_code(str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('room') || ''", true)))
		if room.length() == 5:
			ip_box.text = room
			invite_button.text = "Join your friends (room %s)" % room
			invite_button.visible = true


# --- Connecting ----------------------------------------------------------

func _host() -> void:
	if web:
		status.text = "Opening the store..."
		online.host()
		return
	var p := ENetMultiplayerPeer.new()
	if p.create_server(Tuning.PORT, Tuning.MAX_PLAYERS - 1) != OK:
		status.text = "Port %d is busy. Is another copy already hosting?" % Tuning.PORT
		return
	multiplayer.multiplayer_peer = p
	practice = ""
	lobby = { 1: 0 }
	_enter_lobby()


func _join(address: String) -> void:
	if web:
		status.text = "Finding the store..."
		online.join(address)
		return
	var p := ENetMultiplayerPeer.new()
	address = address.strip_edges()
	if address == "": address = "127.0.0.1"
	if p.create_client(address, Tuning.PORT) != OK:
		status.text = "That address doesn't look right."
		return
	multiplayer.multiplayer_peer = p
	status.text = "Finding the store..."


func _on_online(peer: WebRTCMultiplayerPeer) -> void:
	multiplayer.multiplayer_peer = peer
	if online.hosting:
		practice = ""
		lobby = { 1: 0 }
		_enter_lobby()


func _share() -> void:
	var link := str(JavaScriptBridge.eval("location.origin + location.pathname", true)) + "?room=" + online.code
	DisplayServer.clipboard_set(link)
	share_button.text = "Link copied!"
	await get_tree().create_timer(2).timeout
	share_button.text = "Copy invite link"


func _practice(role: String) -> void:
	online.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	practice = role
	lobby = { 1: 0 }
	_enter_lobby()


func _leave(message := "") -> void:
	sim = null
	lobby = {}
	online.close()
	if multiplayer.multiplayer_peer: multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_clear_crowd()
	_show(Screen.MENU)
	status.text = message


func _on_peer_joined(id: int) -> void:
	if multiplayer.is_server():
		lobby[id] = 0
		if sim == null:
			_enter_lobby()
		else:
			_tell.rpc_id(id, "A round is on. You're in the next one!")


func _on_peer_left(id: int) -> void:
	if multiplayer.is_server():
		lobby.erase(id)
		if sim:
			sim.drop_peer(id)
		else:
			_lobby_count()


# --- Lobby ---------------------------------------------------------------

func _enter_lobby() -> void:
	sim = null
	for p in lobby:
		lobby[p] = 0
	_to_lobby.rpc(Tuning.LOBBY_HINTS.pick_random())
	_lobby_count()


func _lobby_count() -> void:
	var ready_count := lobby.values().filter(func(c: int) -> bool: return c > 0).size()
	_lobby_info.rpc(ready_count, lobby.size())


@rpc("authority", "call_local", "reliable")
func _to_lobby(text: String) -> void:
	_clear_crowd()
	my_costume = 0
	_mark_pick()
	hint.text = text
	_show(Screen.LOBBY)


@rpc("authority", "call_local", "reliable")
func _lobby_info(ready_count: int, total: int) -> void:
	who.text = "%d of %d shoppers dressed" % [ready_count, total]
	start_button.visible = multiplayer.is_server()
	start_button.disabled = ready_count < total
	var in_room := web and online.code != ""
	room_label.visible = in_room
	share_button.visible = in_room
	room_label.text = "Room code: %s" % online.code
	room_note.visible = in_room and online.hosting


@rpc("authority", "call_remote", "reliable")
func _tell(text: String) -> void:
	hint.text = text


func _choose(costume: int) -> void:
	my_costume = costume
	_mark_pick()
	_pick.rpc_id(1, costume)


func _mark_pick() -> void:
	for i in pick_buttons.size():
		var mine := i + 1 == my_costume
		pick_buttons[i].text = Tuning.COSTUME_NAMES[i + 1]
		_paint_button(pick_buttons[i], Color("d4534a") if mine else Color("3f8f80"))


## Goes to the host only, and the host tells nobody.
@rpc("any_peer", "call_local", "reliable")
func _pick(costume: int) -> void:
	if not multiplayer.is_server() or sim: return
	var from := _sender()
	if lobby.has(from):
		lobby[from] = clampi(costume, 1, Tuning.COSTUME_NAMES.size() - 1)
		_lobby_count()


func _sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else 1


# --- Rounds (host) -------------------------------------------------------

func _start_round() -> void:
	var peers := lobby.keys()
	peers.sort()
	var cop_peer: int = peers[round_no % peers.size()]
	if practice == "searcher" : cop_peer = 1
	elif practice == "hider": cop_peer = 0
	elif peers.size() == 1: cop_peer = 1
	round_no += 1
	var cast := []
	var hider_count := 0
	for p in peers:
		cast.append({ peer = p, costume = lobby[p], cop = p == cop_peer })
		if p != cop_peer: hider_count += 1
	if cop_peer == 0:
		cast.append({ peer = 0, costume = 0, cop = true })
	while hider_count < Tuning.MIN_HIDERS:
		cast.append({ peer = 0, costume = randi_range(1, Tuning.COSTUME_NAMES.size() - 1), cop = false })
		hider_count += 1

	sim = Sim.new(store, cast)
	sim.said.connect(func(id: int, t: String) -> void: _say.rpc(id, t))
	sim.intercom.connect(func(t: String) -> void: _intercom.rpc(t, false))
	sim.jingle_started.connect(func() -> void: _intercom.rpc("ATTENTION SHOPPERS: SALUTE THE HEAD CABBAGE!", true))
	sim.netted.connect(func(c: int, h: int, was: bool, s: int) -> void: _netted.rpc(c, h, was, s))
	sim.search_started.connect(func() -> void: _doors_open.rpc())
	sim.finished.connect(_on_finished)
	var looks := PackedFloat32Array()
	for b in sim.bodies:
		looks.append_array([b.costume, b.tint])
	_begin.rpc(looks, sim.cop.id)
	# Each player is told which body is theirs, and nothing about anyone else.
	for b in sim.bodies:
		if b.peer != 0:
			_you_are.rpc_id(b.peer, b.id, b == sim.cop, b.costume, b.yaw)


func _on_finished(searcher_won: bool) -> void:
	var names := {}
	for b in sim.hiders():
		var who_was := "Bot" if b.is_bot() else "Player %d" % (lobby.keys().find(b.peer) + 1)
		names[b.id] = "%s (%s)" % [who_was, Tuning.COSTUME_NAMES[b.costume]]
	var free := sim.hiders().filter(func(b: Body) -> bool: return not b.caught).size()
	_round_over.rpc(searcher_won, names, free, sim.shoes)


func _physics_process(dt: float) -> void:
	if screen == Screen.GAME and my_id >= 0:
		_send_input()
	if sim and multiplayer.is_server():
		sim.step(dt)
		snapshot_wait -= dt
		if snapshot_wait <= 0:
			snapshot_wait = 0.05
			var s := PackedFloat32Array([sim.time_left])
			for b in sim.bodies:
				s.append_array([b.pos.x, b.pos.y, b.yaw, b.act, b.act_seq])
			_snapshot.rpc(s)


# --- Buttons, player to host ---------------------------------------------

func _send_input() -> void:
	var v := Vector2.ZERO
	if not caught and (touch or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
		var i := pad.move if touch else Input.get_vector("left", "right", "back", "forward")
		var f := Vector2(sin(cam_yaw), cos(cam_yaw))
		v = f * i.y + Vector2(-f.y, f.x) * i.x
	_move.rpc_id(1, v)


@rpc("any_peer", "call_local", "unreliable_ordered")
func _move(v: Vector2) -> void:
	if not sim: return
	var b := sim.by_peer(_sender())
	if b and v.is_finite():
		b.input = v.limit_length(1.0)


@rpc("any_peer", "call_local", "reliable")
func _press(button: int) -> void:
	if not sim: return
	var b := sim.by_peer(_sender())
	if b == null: return
	if b == sim.cop:
		sim.swing_net()
	elif button == 0:
		sim.act_natural(b)
	else:
		sim.signature(b)


func _look(d: Vector2) -> void:
	cam_yaw -= d.x * 0.003
	cam_pitch = clampf(cam_pitch - d.y * 0.003, -1.2, -0.1)


## Notice whether this person is using fingers or a mouse.
func _input(e: InputEvent) -> void:
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventScreenTouch and not touch:
		touch = true
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		_fit_screen()
	elif e is InputEventMouseButton and touch:
		touch = false
		_fit_screen()


func _unhandled_input(e: InputEvent) -> void:
	if screen != Screen.GAME or touch or e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		# Browsers only lend out the mouse after a click.
		if e is InputEventMouseButton and e.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if e is InputEventMouseMotion:
		_look(e.relative)
	elif e.is_action_pressed("act"):
		_press.rpc_id(1, 0)
	elif e.is_action_pressed("signature"):
		_press.rpc_id(1, 1)


func _fit_screen() -> void:
	var w := get_tree().root
	var tall := w.size.y > w.size.x
	if tall: w.content_scale_size = Vector2i(620, 1100)
	elif touch: w.content_scale_size = Vector2i(1070, 600)
	else: w.content_scale_size = Vector2i(1280, 720)
	cam.keep_aspect = Camera3D.KEEP_WIDTH if tall else Camera3D.KEEP_HEIGHT
	cam.fov = 52 if tall else 65


# --- News, host to everyone ----------------------------------------------

@rpc("authority", "call_local", "reliable")
func _begin(looks: PackedFloat32Array, cop_id: int) -> void:
	_clear_crowd()
	for i in looks.size() / 2:
		var p := Puppet.new()
		crowd.add_child(p)
		p.setup(int(looks[i * 2]), i == cop_id, looks[i * 2 + 1])
		puppets.append(p)
	caught = false
	blending = true
	banner_left = 0
	_show(Screen.GAME)
	sfx.play("start")


@rpc("authority", "call_local", "reliable")
func _you_are(id: int, cop: bool, costume: int, yaw: float) -> void:
	my_id = id
	am_cop = cop
	cam_yaw = yaw
	cam_pitch = -0.45
	reveal_left = 6.0
	pad.is_cop = cop
	pad.reset()
	if cop:
		reveal.text = ""
		blindfold.visible = true
		help.text = "WASD: move   •   Mouse: look   •   Click or E: swing the net   •   Esc: free the mouse"
	else:
		reveal.text = "You dressed as: %s\nThis is: A SUPERMARKET" % Tuning.COSTUME_NAMES[costume].to_upper()
		help.text = "WASD: move   •   Mouse: look   •   Click or E: act natural   •   Space: costume move"


@rpc("authority", "call_local", "unreliable_ordered")
func _snapshot(s: PackedFloat32Array) -> void:
	if s.size() != puppets.size() * 5 + 1:
		return
	time_left = s[0]
	for i in puppets.size():
		var o := 1 + i * 5
		puppets[i].sync(Vector2(s[o], s[o + 1]), s[o + 2], int(s[o + 3]), int(s[o + 4]))


@rpc("authority", "call_local", "reliable")
func _say(id: int, text: String) -> void:
	if id < puppets.size():
		puppets[id].say(text)


@rpc("authority", "call_local", "reliable")
func _intercom(text: String, jingle: bool) -> void:
	if screen != Screen.GAME: return
	_set_banner(text)
	if jingle:
		sfx.play("jingle")


@rpc("authority", "call_local", "reliable")
func _doors_open() -> void:
	blending = false
	blindfold.visible = false
	if screen == Screen.GAME:
		_set_banner("Find the fakes. Trust no one. Squeak proudly." if am_cop else "The searcher is here. Be normal. NORMALER.")
		sfx.play("start")


@rpc("authority", "call_local", "reliable")
func _netted(cop_id: int, hit: int, was_hider: bool, shoes: int) -> void:
	if screen != Screen.GAME: return
	if hit < 0:
		sfx.play("miss")
	elif was_hider:
		sfx.play("catch")
		if hit == my_id:
			caught = true
			_set_banner("You've been netted! Lie there and think about what you've done.")
		else:
			_set_banner("The searcher caught a fake! Someone's costume budget is wasted.")
	else:
		sfx.play("wrong")
		puppets[cop_id].wear_clown_shoes(shoes)
		_set_banner("WRONG! Just a guy. Net confiscated for %d seconds. Shoes enlarged." % Tuning.WRONG_COOLDOWN)


@rpc("authority", "call_local", "reliable")
func _round_over(searcher_won: bool, names: Dictionary, free: int, shoes: int) -> void:
	if screen != Screen.GAME: return
	for id in names:
		puppets[id].say(names[id])
		puppets[id].bubble_left = 999
	var head := "THE SEARCHER WINS!" if searcher_won else "THE HIDERS WIN!"
	var tail := "Every fake was found." if searcher_won else "%d perfectly normal shopper%s got away with it." % [free, "" if free == 1 else "s"]
	results_text.text = "%s\n%s\nInnocent people netted: %d\nThe fakes: %s" % [head, tail, shoes, ", ".join(names.values())]
	again_button.visible = multiplayer.is_server()
	sfx.play("catch")
	_show(Screen.RESULTS)


# --- Camera and HUD ------------------------------------------------------

func _process(dt: float) -> void:
	if screen == Screen.GAME:
		var paused := not touch and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
		pad.visible = touch and not caught
		help.visible = not touch
		click_me.visible = paused
		leave_button.visible = touch or paused
		var stick := Input.get_vector("look_left", "look_right", "look_down", "look_up")
		cam_yaw -= stick.x * 2.5 * dt
		cam_pitch = clampf(cam_pitch + stick.y * 1.8 * dt, -1.2, -0.1)
		var target := Vector3(0, 1.3, 0)
		if my_id >= 0 and my_id < puppets.size():
			target += puppets[my_id].position
			if am_cop:
				_squeak(dt)
		var back := Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch))
		var at := target - back * 5.0
		at.y = maxf(at.y, 1.9)
		at = store.camera_room(target, at)
		cam.position = at
		if at.distance_to(target) > 0.3:
			cam.look_at(target)
		timer_label.text = ("Searcher arrives in %d" if blending else "%d") % maxi(0, int(ceil(time_left)))
		if not blending:
			timer_label.text = "%d:%02d" % [int(maxf(time_left, 0)) / 60, int(maxf(time_left, 0)) % 60]
		reveal_left -= dt
		reveal.visible = reveal_left > 0
		banner_left -= dt
		banner.visible = banner_left > 0
	else:
		var t := Time.get_ticks_msec() * 0.00008
		cam.position = Vector3(sin(t) * 9, 8.5, 8.5)
		cam.look_at(Vector3(0, 0.5, 0))


func _squeak(dt: float) -> void:
	var p := puppets[my_id]
	squeak_wait -= dt * p.speed
	if squeak_wait <= 0 and p.shoes > 0:
		squeak_wait = 1.4
		sfx.play("squeak", -18)


func _set_banner(text: String) -> void:
	banner.text = text
	banner_left = 5.0


func _clear_crowd() -> void:
	for p in puppets:
		p.queue_free()
	puppets.clear()
	my_id = -1
	am_cop = false


func _show(s: Screen) -> void:
	screen = s
	menu.visible = s == Screen.MENU
	lobby_box.visible = s == Screen.LOBBY
	hud.visible = s == Screen.GAME
	results.visible = s == Screen.RESULTS
	if s != Screen.GAME:
		blindfold.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if s == Screen.GAME and not touch else Input.MOUSE_MODE_VISIBLE


func _label(parent: Node, text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if parent is BoxContainer: # On a cream panel.
		l.add_theme_color_override("font_color", Color("5a2a20") if color == Color.WHITE else color)
	else: # Floating over the store.
		l.add_theme_color_override("font_color", color)
		l.add_theme_color_override("font_outline_color", Color("5a2a20"))
		l.add_theme_constant_override("outline_size", maxi(8, size / 3))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.add_theme_font_size_override("font_size", 22)
	_paint_button(b, Color("3f8f80"))
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


func _paint_button(b: Button, c: Color) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = { normal = c, hover = c.lightened(0.12), pressed = c.darkened(0.15), disabled = Color("d8cdb9"), focus = Color.TRANSPARENT }[state]
		s.set_corner_radius_all(16)
		s.content_margin_left = 10
		s.content_margin_right = 10
		if state != "disabled" and state != "focus":
			s.border_color = c.darkened(0.25)
			s.border_width_bottom = 5
		b.add_theme_stylebox_override(state, s)
	for f in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(f, Color("fff6e6"))
	b.add_theme_color_override("font_disabled_color", Color("9c8d78"))


func _panel() -> Array:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("fff4e2f2")
	style.border_color = Color("3f8f80")
	style.set_border_width_all(6)
	style.set_corner_radius_all(28)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 520
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	return [center, v]


func _make_ui() -> void:
	add_child(ui)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hud)
	blindfold = ColorRect.new()
	blindfold.color = Color("3f8f80")
	blindfold.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blindfold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(blindfold)
	var bl := _label(blindfold, "You are THE SEARCHER\n\nNo peeking. The shoppers are getting into character.", 38)
	bl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	timer_label = _label(hud, "", 34)
	banner = _label(hud, "", 30, Color("ffd23f"))
	reveal = _label(hud, "", 46)
	help = _label(hud, "", 20)
	click_me = _label(hud, "Click to play", 44, Color("ffd23f"))
	hud.add_child(pad)
	leave_button = _button(hud, "Leave", _leave)
	leave_button.position = Vector2(14, 12)
	leave_button.size = Vector2(96, 46)
	for spec in [[timer_label, 0.0, 14], [banner, 0.0, 74], [reveal, 0.3, 0], [help, 1.0, -46], [click_me, 0.62, 0]]:
		var l: Label = spec[0]
		l.anchor_left = 0.08
		l.anchor_right = 0.92
		l.anchor_top = spec[1]
		l.anchor_bottom = spec[1]
		l.offset_top = spec[2]

	var m := _panel()
	menu = m[0]
	var logo := TextureRect.new()
	logo.texture = preload("res://art/logo.png")
	logo.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, 118)
	m[1].add_child(logo)
	_label(m[1], "Everyone here is a normal shopper. Especially you.", 20)
	invite_button = _button(m[1], "", func() -> void: _join(ip_box.text))
	invite_button.visible = false
	_paint_button(invite_button, Color("d4534a"))
	var solo := HBoxContainer.new()
	m[1].add_child(solo)
	for role in ["searcher", "hider"]:
		_button(solo, "Practice: " + role, _practice.bind(role)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(m[1], "Host a game with friends", _host)
	var row := HBoxContainer.new()
	m[1].add_child(row)
	ip_box = LineEdit.new()
	ip_box.placeholder_text = "Room code" if web else "Host's IP address (blank = this computer)"
	ip_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip_box.add_theme_font_size_override("font_size", 18)
	ip_box.text_submitted.connect(_join)
	var field := StyleBoxFlat.new()
	field.bg_color = Color.WHITE
	field.border_color = Color("d9c8ab")
	field.set_border_width_all(3)
	field.set_corner_radius_all(14)
	field.content_margin_left = 14
	for state in ["normal", "focus"]: ip_box.add_theme_stylebox_override(state, field)
	ip_box.add_theme_color_override("font_color", Color("5a2a20"))
	ip_box.add_theme_color_override("caret_color", Color("5a2a20"))
	ip_box.add_theme_color_override("font_placeholder_color", Color("a08d78"))
	row.add_child(ip_box)
	_button(row, "  Join  ", func() -> void: _join(ip_box.text))
	status = _label(m[1], "", 18, Color("c23a33"))

	var lo := _panel()
	lobby_box = lo[0]
	_label(lo[1], "Pick your costume", 42, Color("d4534a"))
	hint = _label(lo[1], "", 24)
	var rack := HBoxContainer.new()
	lo[1].add_child(rack)
	for i in range(1, Tuning.COSTUME_NAMES.size()):
		var b := _button(rack, Tuning.COSTUME_NAMES[i], _choose.bind(i))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick_buttons.append(b)
	_label(lo[1], "Your pick is secret. Nobody else will see it here.", 18)
	room_label = _label(lo[1], "", 34)
	share_button = _button(lo[1], "Copy invite link", _share)
	room_note = _label(lo[1], "You can switch away to send the link, but keep this tab open. Come back before you start.", 16)
	who = _label(lo[1], "", 20)
	start_button = _button(lo[1], "Open the doors", _start_round)
	_paint_button(start_button, Color("d4534a"))
	start_button.visible = false
	_button(lo[1], "Leave", _leave)

	var re := _panel()
	results = re[0]
	(results as CenterContainer).anchor_bottom = 0.55
	results_text = _label(re[1], "", 26)
	again_button = _button(re[1], "Back to the costume rack", _enter_lobby)
	_button(re[1], "Leave", _leave)


func _make_inputs() -> void:
	var keys := {
		left = [KEY_A, KEY_LEFT], right = [KEY_D, KEY_RIGHT], forward = [KEY_W, KEY_UP], back = [KEY_S, KEY_DOWN],
		act = [KEY_E], signature = [KEY_SPACE], look_left = [], look_right = [], look_up = [], look_down = [] }
	var sticks := { left = [JOY_AXIS_LEFT_X, -1], right = [JOY_AXIS_LEFT_X, 1], forward = [JOY_AXIS_LEFT_Y, -1], back = [JOY_AXIS_LEFT_Y, 1],
		look_left = [JOY_AXIS_RIGHT_X, -1], look_right = [JOY_AXIS_RIGHT_X, 1], look_up = [JOY_AXIS_RIGHT_Y, -1], look_down = [JOY_AXIS_RIGHT_Y, 1] }
	for a in keys:
		InputMap.add_action(a, 0.2)
		for k in keys[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
	for a in sticks:
		var e := InputEventJoypadMotion.new()
		e.axis = sticks[a][0]
		e.axis_value = sticks[a][1]
		InputMap.action_add_event(a, e)
	for pair in [["act", JOY_BUTTON_A], ["signature", JOY_BUTTON_X]]:
		var e := InputEventJoypadButton.new()
		e.button_index = pair[1]
		InputMap.action_add_event(pair[0], e)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("act", click)
