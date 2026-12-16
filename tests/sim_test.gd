extends SceneTree
## Plays rounds with no graphics:  godot --headless -s res://tests/sim_test.gd
## Prints how bots do, which helps when changing numbers in tuning.gd.

func _init() -> void:
	var store := Store.new()
	for s in store.melon_spots + store.freezer_spots + store.sample_spots:
		assert(not store.blocked(s.p), "spot inside furniture")
	for q in store.queue_slots:
		assert(not store.blocked(q), "queue slot inside furniture")
	var rounds := 40
	var cop_wins := 0
	var shoes := 0
	var lengths := []
	var acts := {}
	for r in rounds:
		var cast := [{ peer = 0, costume = 0, cop = true }]
		for i in 4:
			cast.append({ peer = 0, costume = 1 + i % 3, cop = false })
		# A fake human, so the round doesn't end early for having only bots.
		cast[1].peer = 99
		var sim := Sim.new(store, cast)
		var result := []
		sim.finished.connect(func(w: bool) -> void: result.append(w))
		var human := sim.by_peer(99)
		var ticks := 0
		var route := PackedVector2Array()
		while result.is_empty() and ticks < 60 * 300:
			ticks += 1
			# A decent player: walks from spot to spot, acts, salutes on time.
			human.input = Vector2.ZERO
			if sim.jingle_left > 0:
				if sim.jingle_left < Tuning.JINGLE_LENGTH - 0.9: sim.act_natural(human)
			elif human.act == Body.Act.NONE:
				if route.is_empty():
					route = store.find_path(human.pos, (store.melon_spots + store.freezer_spots + store.sample_spots).pick_random().p)
				elif human.pos.distance_to(route[0]) < 0.15:
					route.remove_at(0)
					if route.is_empty(): sim.act_natural(human)
				else:
					human.input = human.pos.direction_to(route[0])
			sim.step(1.0 / 60)
			if ticks % 60 == 0:
				for b in sim.bodies:
					assert(b.pos.is_finite())
					acts[Body.Act.keys()[b.act]] = acts.get(Body.Act.keys()[b.act], 0) + 1
		assert(result.size() == 1, "round never ended")
		cop_wins += int(result[0])
		shoes += sim.shoes
		lengths.append(ticks / 60)
	print("rounds %d | searcher wins %d | wrong guesses per round %.1f" % [rounds, cop_wins, float(shoes) / rounds])
	lengths.sort()
	print("seconds per round: ", lengths)
	print("time spent: ", acts)
	quit()
