class_name Sim
extends RefCounted
## The game rules. Runs only on the host.

signal said(id: int, text: String)
signal intercom(text: String)
signal jingle_started
signal netted(cop_id: int, hit_id: int, was_hider: bool, shoes: int)
signal search_started
signal finished(searcher_won: bool)

enum Phase { BLEND, SEARCH, DONE }

var store: Store
var bodies: Array[Body] = []
var cop: Body
var phase := Phase.BLEND
var time_left := Tuning.BLEND_TIME
var shoes := 0

var jingle_in := Tuning.JINGLE_FIRST
var jingle_left := 0.0
var chatter_in := 18.0
var net_wait := 0.0
var worry_wait := 0.0
var queue: Array = [] ## Slot index -> Body or null.
var cop_target: Body
var cop_repath := 0.0


## players: [{ peer, costume, cop }]. Peer 0 is a bot.
func _init(s: Store, players: Array) -> void:
	store = s
	queue.resize(store.queue_slots.size())
	for p in players:
		var b := Body.new()
		b.peer = p.peer
		b.kind = Body.Kind.COP if p.cop else Body.Kind.HIDER
		b.costume = Tuning.Costume.NONE if p.cop else p.costume
		bodies.append(b)
		if p.cop:
			cop = b
	var dressed := int(round(Tuning.NPC_COUNT * Tuning.NPC_COSTUME_SHARE))
	for i in Tuning.NPC_COUNT:
		var b := Body.new()
		if i < dressed:
			b.costume = 1 + i % (Tuning.COSTUME_NAMES.size() - 1)
		bodies.append(b)
	# Shuffled, so a low id never means "real player".
	bodies.shuffle()
	for i in bodies.size():
		var b := bodies[i]
		b.id = i
		b.tint = randf()
		b.pos = store.random_floor()
		b.yaw = randf() * TAU
		b.want_yaw = b.yaw
		b.wait = randf_range(0, 2)
		b.next_signature = randf_range(4, 25)
	cop.pos = Store.COP_SPAWN
	cop.want_yaw = PI
	cop.yaw = PI


func by_peer(peer: int) -> Body:
	for b in bodies:
		if b.peer == peer and peer != 0:
			return b
	return null


func hiders() -> Array:
	return bodies.filter(func(b: Body) -> bool: return b.kind == Body.Kind.HIDER)


func step(dt: float) -> void:
	if phase == Phase.DONE:
		return
	time_left -= dt
	if phase == Phase.BLEND and time_left <= 0:
		phase = Phase.SEARCH
		time_left = Tuning.SEARCH_TIME
		search_started.emit()
	elif phase == Phase.SEARCH and time_left <= 0:
		_finish(false)
		return
	if phase == Phase.SEARCH:
		_step_store(dt)
	net_wait -= dt
	worry_wait -= dt
	for b in bodies:
		if b.caught:
			continue
		if b.act != Body.Act.NONE:
			b.act_left -= dt
			if b.act_left <= 0:
				b.act = Body.Act.NONE
		b.moving = false
		if b == cop:
			if phase == Phase.SEARCH:
				if b.is_bot(): _bot_cop(b, dt)
				else: _walk(b, b.input, dt)
		elif b.is_bot():
			_npc(b, dt)
		else:
			_player(b, dt)
		b.yaw = lerp_angle(b.yaw, b.want_yaw, 1.0 - exp(-10.0 * dt))
		_worry_about(b, dt)


# --- Store events --------------------------------------------------------

func _step_store(dt: float) -> void:
	if jingle_left > 0:
		jingle_left -= dt
	else:
		jingle_in -= dt
		if jingle_in <= 0:
			jingle_in = Tuning.JINGLE_EVERY - Tuning.JINGLE_LENGTH
			jingle_left = Tuning.JINGLE_LENGTH
			jingle_started.emit()
			for b in bodies:
				var r := Tuning.BOT_REACT if b.kind == Body.Kind.HIDER else Tuning.NPC_REACT
				b.react_in = randf_range(r.x, r.y)
	chatter_in -= dt
	if chatter_in <= 0 and jingle_left <= 0:
		chatter_in = randf_range(20, 30)
		intercom.emit(Tuning.INTERCOM_LINES.pick_random())


func _worry_about(b: Body, dt: float) -> void:
	if b.moving or b.act != Body.Act.NONE:
		b.idle_for = 0
		return
	b.idle_for += dt
	if b.kind != Body.Kind.HIDER or b.idle_for < Tuning.IDLE_LIMIT or worry_wait > 0:
		return
	var near: Body
	for n in bodies:
		if n.kind == Body.Kind.NPC and n.act in [Body.Act.NONE, Body.Act.MELON, Body.Act.FREEZER, Body.Act.SAMPLE]:
			if near == null or n.pos.distance_to(b.pos) < near.pos.distance_to(b.pos):
				near = n
	if near:
		worry_wait = 5.0
		near.start(Body.Act.WORRY, 2.5)
		near.face(b.pos)
		said.emit(near.id, Tuning.WORRY_LINES.pick_random())


# --- Movement ------------------------------------------------------------

func _walk(b: Body, dir: Vector2, dt: float) -> void:
	if dir.length() < 0.15:
		return
	if b.act == Body.Act.TANTRUM:
		return
	if b.act != Body.Act.SWING:
		b.act = Body.Act.NONE # Walking cancels whatever you were doing.
	dir = dir.limit_length(1.0)
	var speed := Tuning.WALK_SPEED
	if b.kind == Body.Kind.COP:
		speed = maxf(Tuning.COP_MIN_SPEED, Tuning.COP_SPEED - shoes * Tuning.SHOE_PENALTY)
	b.pos += dir * speed * dt
	for o in bodies: # Gentle shoulder-bumping.
		if o != b and not o.caught:
			var d := b.pos - o.pos
			var l := d.length()
			if l < 0.6 and l > 0.001:
				b.pos += (d / l + Vector2(-d.y, d.x) / l * 0.6) * (0.6 - l) * 2.5 * dt
	b.pos = store.push_out(b.pos)
	b.want_yaw = atan2(dir.x, dir.y)
	b.moving = true


## Returns true on arrival.
func _follow(b: Body, dt: float) -> bool:
	while b.path.size() > 0 and b.pos.distance_to(b.path[0]) < 0.12:
		b.path.remove_at(0)
	if b.path.is_empty():
		return true
	var d := b.path[0] - b.pos
	_walk(b, d.normalized() * clampf(d.length() / (Tuning.WALK_SPEED * dt), 0.2, 1.0), dt)
	return false


func _player(b: Body, dt: float) -> void:
	_walk(b, b.input, dt)


# --- Player buttons ------------------------------------------------------

## The one "act natural" button: does whatever fits.
func act_natural(b: Body) -> void:
	if b.caught or b.kind != Body.Kind.HIDER or phase == Phase.DONE:
		return
	if jingle_left > 0:
		_salute(b)
		return
	var spot := store.spot_near(b.pos)
	if spot.is_empty():
		signature(b)
	else:
		b.face(spot.f)
		_routine(b, spot.act)


func signature(b: Body) -> void:
	if b.caught or b.costume == 0 or b.act == Body.Act.SIGNATURE or phase == Phase.DONE:
		return
	b.start(Body.Act.SIGNATURE, 2.0)
	said.emit(b.id, Tuning.SIGNATURE_LINES[b.costume])


func _salute(b: Body) -> void:
	if b.act == Body.Act.SALUTE:
		return
	b.face(Store.CABBAGE)
	b.start(Body.Act.SALUTE, jingle_left + randf_range(0.0, 0.5))
	if randf() < 0.2:
		said.emit(b.id, Tuning.SALUTE_LINES.pick_random())


func _routine(b: Body, act: Body.Act) -> void:
	if b.act == act:
		return
	b.start(act, randf_range(3.5, 7.0))
	if randf() < 0.5:
		var lines: Array = { Body.Act.MELON: Tuning.MELON_LINES, Body.Act.FREEZER: Tuning.FREEZER_LINES,
			Body.Act.QUEUE: Tuning.QUEUE_LINES, Body.Act.SAMPLE: Tuning.SAMPLE_LINES }[act]
		said.emit(b.id, lines.pick_random())


func swing_net() -> void:
	if phase != Phase.SEARCH or net_wait > 0:
		return
	net_wait = Tuning.NET_COOLDOWN
	cop.start(Body.Act.SWING, 0.5)
	var hit: Body
	var best := INF
	var aim := Vector2(sin(cop.want_yaw), cos(cop.want_yaw))
	for b in bodies:
		if b == cop or b.caught or b.act == Body.Act.TANTRUM:
			continue
		var d := b.pos - cop.pos
		var l := d.length()
		if l < Tuning.NET_RANGE and (l < 0.5 or aim.dot(d / l) > 0.55) and l < best:
			best = l
			hit = b
	if hit == null:
		netted.emit(cop.id, -1, false, shoes)
		said.emit(cop.id, Tuning.COP_MISS_LINES.pick_random())
		return
	hit.suspicion = 0
	if hit.kind == Body.Kind.HIDER:
		hit.caught = true
		hit.moving = false
		hit.start(Body.Act.CAUGHT, 9999)
		netted.emit(cop.id, hit.id, true, shoes)
		said.emit(hit.id, Tuning.CAUGHT_LINES.pick_random())
		_check_over()
		return
	shoes += 1
	net_wait = Tuning.WRONG_COOLDOWN
	hit.start(Body.Act.TANTRUM, Tuning.TANTRUM_TIME)
	_leave_queue(hit)
	hit.goal = {}
	hit.path.clear()
	netted.emit(cop.id, hit.id, false, shoes)
	said.emit(hit.id, Tuning.TANTRUM_LINES.pick_random())
	var boos := 0
	for b in bodies:
		if b.kind == Body.Kind.NPC and b != hit and b.pos.distance_to(hit.pos) < 7 and boos < 5:
			boos += 1
			said.emit(b.id, Tuning.BOO_LINES.pick_random())


func _check_over() -> void:
	var free := hiders().filter(func(b: Body) -> bool: return not b.caught)
	# Don't make caught humans sit through a bots-only ending.
	var humans_watching := not cop.is_bot() or free.any(func(b: Body) -> bool: return not b.is_bot())
	if free.is_empty() or not humans_watching:
		_finish(true)


func _finish(searcher_won: bool) -> void:
	if phase != Phase.DONE:
		phase = Phase.DONE
		finished.emit(searcher_won)


## Someone rage-quit or lost wifi. Their body wanders off as an NPC.
func drop_peer(peer: int) -> void:
	var b := by_peer(peer)
	if b == null or phase == Phase.DONE:
		return
	b.peer = 0
	if b == cop:
		_finish(false)
		return
	b.kind = Body.Kind.NPC
	b.goal = {}
	if hiders().is_empty():
		_finish(true)
	else:
		_check_over()


# --- NPC brains (bot hiders use these too, just worse) -------------------

func _npc(b: Body, dt: float) -> void:
	if b.act == Body.Act.TANTRUM:
		b.want_yaw += 9.0 * dt
		return
	if jingle_left > 0 and b.act != Body.Act.SALUTE:
		b.react_in -= dt
		if b.react_in <= 0:
			_salute(b)
	if b.act != Body.Act.NONE:
		return
	if b.costume != 0:
		b.next_signature -= dt
		if b.next_signature <= 0:
			b.next_signature = randf_range(10, 28)
			signature(b)
			return
	if b.bump_left > 0: # Walking confidently into a shelf.
		b.bump_left -= dt
		_walk(b, b.bump_dir, dt)
		return
	if b.wait > 0:
		b.wait -= dt
		return
	if b.goal.is_empty():
		_pick_goal(b)
		return
	if b.goal.act == Body.Act.QUEUE:
		_npc_queue(b, dt)
		return
	# Sometimes you just forget why you came in here.
	var flaky := 0.08 if b.kind == Body.Kind.HIDER else 0.035
	if randf() < flaky * dt:
		b.goal = {}
		b.wait = randf_range(0.3, 1.5)
		return
	if _follow(b, dt):
		if b.goal.act == Body.Act.NONE:
			b.wait = randf_range(0.3, 2.5)
			if randf() < 0.2:
				b.bump_left = randf_range(0.8, 2.0)
				b.bump_dir = Vector2.from_angle(randf() * TAU)
		else:
			b.face(b.goal.f)
			_routine(b, b.goal.act)
			b.wait = randf_range(0.2, 1.0)
		b.goal = {}


func _pick_goal(b: Body) -> void:
	var roll := randf()
	if roll < 0.25:
		var s: Dictionary = store.melon_spots.pick_random()
		b.goal = { act = Body.Act.MELON, p = s.p, f = s.f }
	elif roll < 0.45:
		var s: Dictionary = store.freezer_spots.pick_random()
		b.goal = { act = Body.Act.FREEZER, p = s.p + Vector2(randf_range(-0.35, 0.35), 0), f = s.f }
	elif roll < 0.65:
		var s: Dictionary = store.sample_spots.pick_random()
		b.goal = { act = Body.Act.SAMPLE, p = s.p, f = s.f }
	elif roll < 0.86 and queue.back() == null:
		b.queue_slot = queue.size() - 1
		queue[b.queue_slot] = b
		b.goal = { act = Body.Act.QUEUE, p = store.queue_slots[b.queue_slot] }
	else:
		b.goal = { act = Body.Act.NONE, p = store.random_floor() }
	b.path = store.find_path(b.pos, b.goal.p)


func _leave_queue(b: Body) -> void:
	if b.queue_slot >= 0:
		queue[b.queue_slot] = null
		b.queue_slot = -1


func _npc_queue(b: Body, dt: float) -> void:
	if not _follow(b, dt):
		return
	var i := b.queue_slot
	if i > 0 and queue[i - 1] == null:
		queue[i] = null
		queue[i - 1] = b
		b.queue_slot = i - 1
		b.path = PackedVector2Array([store.queue_slots[i - 1]])
		b.wait = randf_range(0.1, 0.5)
		return
	b.face(store.ahead_of(i))
	if i == 0 and b.goal.has("paid"):
		said.emit(b.id, Tuning.PAY_LINES.pick_random())
		_leave_queue(b)
		b.goal = {}
		b.wait = 0.5
		return
	if i == 0:
		b.goal.paid = true
	_routine(b, Body.Act.QUEUE)


# --- Bot searcher, for solo practice -------------------------------------

## It only reacts to things a human could see: idling, missing the salute.
func _bot_cop(b: Body, dt: float) -> void:
	var top: Body
	for o in bodies:
		if o == cop or o.caught or o.act == Body.Act.TANTRUM:
			continue
		o.suspicion = maxf(0, o.suspicion - 0.6 * dt)
		if o.pos.distance_to(b.pos) < 11:
			if o.idle_for > 2.5:
				o.suspicion += 7 * dt
			if jingle_left > 0 and jingle_left < Tuning.JINGLE_LENGTH - 1.4 and o.act != Body.Act.SALUTE:
				o.suspicion += 11 * dt
			if o.costume != 0 and randf() < 0.035 * dt:
				o.suspicion += randf_range(4, 14) # Vibes-based policing.
		if top == null or o.suspicion > top.suspicion:
			top = o
	if cop_target and (cop_target.caught or cop_target.act == Body.Act.TANTRUM or cop_target.suspicion <= 0):
		cop_target = null
	if cop_target == null and top and top.suspicion > 20:
		cop_target = top
		cop_repath = 0
	if cop_target:
		cop_target.suspicion += 0.6 * dt
		if cop_target.pos.distance_to(b.pos) < 1.4:
			b.face(cop_target.pos)
			if net_wait <= 0:
				swing_net()
				cop_target = null
			return
		cop_repath -= dt
		if cop_repath <= 0:
			cop_repath = 0.4
			b.path = store.find_path(b.pos, cop_target.pos)
	elif b.path.is_empty():
		b.wait -= dt
		if b.wait > 0:
			return
		b.wait = randf_range(0.5, 2.0)
		b.path = store.find_path(b.pos, store.random_floor())
	_follow(b, dt)
