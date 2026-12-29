extends TestCase


func test_new_game_has_the_start_of_the_story() -> void:
	var sim: Sim = Sim.new_game()
	same(sim.people.size(), 11, "the player and ten others")
	same(sim.person(1).money, 140, "player money")
	check(sim.person(2).health < 80.0 and not sim.person(2).conditions.is_empty(), "mother is ill")
	var kinds: Array = sim.items.values().filter(func(i: Item) -> bool: return sim.item_place(i) == "home").map(func(i: Item) -> String: return i.kind)
	check("rice" in kinds and "salt" in kinds, "rice and salt at home")


func test_bad_intents_are_refused() -> void:
	var sim: Sim = Sim.new_game()
	same(sim.submit(1, &"fly", {}).why, "no_such_verb", "unknown verb")
	same(sim.submit(1, &"take", {}).why, "bad_args", "missing argument")
	same(sim.submit(1, &"take", {"item": "x"}).why, "bad_args", "wrong type")
	same(sim.submit(1, &"take", {"item": 1, "extra": 1}).why, "bad_args", "unknown argument")
	same(sim.submit(1, &"move_to", {"pos": Vector3(NAN, 0, 0)}).why, "bad_args", "not a number")
	same(sim.submit(99, &"sleep", {}).why, "no_such_person", "nobody")
	sim.person(1).alive = false
	same(sim.submit(1, &"sleep", {}).why, "dead", "the dead do nothing")


func test_walking_to_the_market() -> void:
	var sim: Sim = Sim.new_game()
	var arrived: Array[String] = []
	sim.event.connect(func(e: Dictionary) -> void:
		if e.type == &"arrived" and e.actor == 1:
			arrived.append(e.place))
	check(sim.submit(1, &"move_to", {"place": "market"}).ok, "sets off")
	run(sim, 2.0)
	check(sim.person(1).place != "market", "it takes time")
	run(sim, 60.0)
	same(sim.person(1).place, "market", "gets there")
	same(arrived, ["market"] as Array[String], "one arrival")


func test_an_item_is_in_exactly_one_place() -> void:
	var sim: Sim = Sim.new_game()
	var p: Person = sim.person(1)
	var i: Item = sim.make_item("rice", 100.0, Sim.in_bag(p))
	var pot: Item = sim.make_item("pot", 1.0, Sim.at_place("home", p.pos))
	sim.move_item(i, Sim.in_item(pot))
	same(sim.carried(1).size(), 0, "left the bag")
	same(sim.contents(pot.id), [i] as Array[Item], "is in the pot")
	sim.move_item(pot, Sim.in_hands(p))
	same(sim.item_place(i), "home", "place follows the holder")
	check(sim.can_reach(p, i) and not sim.can_reach(sim.person(2), i), "only the holder reaches it")


func test_split_and_merge_keep_the_weight() -> void:
	var sim: Sim = Sim.new_game()
	var i: Item = sim.make_item("rice", 100.0, Sim.in_bag(sim.person(1)))
	var part: Item = sim.split_item(i, 30.0)
	close(i.amount + part.amount, 100.0, 0.0001, "split")
	sim.merge_items(i, part)
	close(i.amount, 100.0, 0.0001, "merge")
	same(sim.item(part.id), null, "the merged one is gone")


func test_money_only_moves() -> void:
	var sim: Sim = Sim.new_game()
	check(not sim.pay("p:1", "p:2", 141, "too much"), "cannot overspend")
	check(not sim.pay("p:1", "p:2", -5, "negative"), "no negative payments")
	check(sim.pay("p:1", "p:2", 40, "gift"), "pays")
	same(sim.person(1).money, 100, "left")
	var total: int = 0
	for k: String in sim.accounts:
		total += sim.balance(k)
	same(total, 0, "all accounts add up to nothing")


func test_save_and_load_is_identical_and_stays_identical() -> void:
	var a: Sim = Sim.new_game(7)
	a.submit(1, &"move_to", {"place": "clinic"})
	run(a, 300.0)
	var b: Sim = Sim.new()
	b.from_dict(bytes_to_var(var_to_bytes(a.to_dict())))
	same(var_to_bytes(b.to_dict()), var_to_bytes(a.to_dict()), "same after loading")
	run(a, 600.0)
	run(b, 600.0)
	check(var_to_bytes(b.to_dict()) == var_to_bytes(a.to_dict()), "same after living on")


func test_same_seed_same_world_at_any_frame_rate() -> void:
	var a: Sim = Sim.new_game(3)
	var b: Sim = Sim.new_game(3)
	for n: int in 600:
		a.step(0.1)
	for n: int in 60:
		b.step(1.0)
	close(a.clock.t, b.clock.t, 0.001, "same time")
	close(a.person(3).pos.distance_to(b.person(3).pos), 0.0, 0.01, "same place")


func test_every_door_can_be_reached_from_every_other() -> void:
	var map: TownMap = TownMap.new()
	for a: String in map.places:
		for b: String in map.places:
			var r: Array[Vector3] = map.route(map.centre(a), map.centre(b))
			check(r.size() >= (1 if a == b else 3), "%s to %s" % [a, b])
			same(map.place_at(r[-1]), b, "%s to %s ends inside" % [a, b])


func test_the_clock() -> void:
	var c: Clock = Clock.new()
	c.t = 23.5 * 60.0 + 1440.0 * 2.0
	same(c.day(), 2, "day")
	check(c.between(22, 6) and not c.between(8, 18), "across midnight")


func test_the_clock_strikes_exactly() -> void:
	for tick: float in [0.1, 0.25, 0.35, 1.0]:
		var sim: Sim = Sim.new_game(1)
		sim.systems.clear()
		sim.tick_min = tick
		sim.step(1440.0 * 3.0)
		var gone: float = sim.clock.t - 390.0
		var off: float = absf(gone - roundf(gone / tick) * tick)
		check(off < 0.0000001, "tick %s is off by %s" % [tick, off])
		if tick == 0.1:
			same(sim.clock.t, 390.0 + 4320.0, "half past six, three days on")
