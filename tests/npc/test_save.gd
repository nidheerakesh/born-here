extends TestCase
## A saved town goes on exactly as it would have.


func _same(a: Sim, b: Sim, what: String) -> void:
	var x: Dictionary = a.to_dict()
	var y: Dictionary = b.to_dict()
	for k: String in x:
		if var_to_bytes(x[k]) == var_to_bytes(y[k]):
			check(true, k)
			continue
		var where: String = k
		if k == "systems":
			for s: Variant in x[k]:
				if var_to_bytes(x[k][s]) != var_to_bytes(y[k][s]):
					where += " " + str(s)
					if str(s) == "npc":
						for f: String in x[k][s]:
							if var_to_bytes(x[k][s][f]) != var_to_bytes(y[k][s][f]):
								where += "." + f
		check(false, "%s: differs in %s" % [what, where])


func test_save_and_load_anywhere_changes_nothing() -> void:
	var a: Sim = Sim.new_game(9)
	a.tick_min = 1.0
	NpcKit.npc(a).drive(1, true)
	var chatting: bool = false
	var playing: bool = false
	for h: float in [5.3, 6.1, 9.7, 8.4]:
		a.step(roundf(h * 60.0))
		for n: int in 90:  # a moment when people are talking or playing
			if not NpcKit.npc(a).chats.is_empty() and not NpcKit.npc(a).playing.is_empty():
				break
			a.step(1.0)
		var b: Sim = NpcKit.copy(a)
		_same(a, b, "at once")
		chatting = chatting or not NpcKit.npc(a).chats.is_empty()
		playing = playing or not NpcKit.npc(a).playing.is_empty()
		a.step(240.0)
		b.step(240.0)
		_same(a, b, "four hours later at %s" % NpcDiary.at(a))
	check(chatting and playing, "it was saved in the middle of talk and play")


func test_save_with_a_funeral_ahead_and_a_house_empty() -> void:
	var a: Sim = Sim.new_game(10)
	a.tick_min = 1.0
	NpcKit.npc(a).drive(1, true)
	a.step(300.0)
	for id: int in [8, 9]:
		a.person(id).alive = false
		a.emit_event(&"died", id, {"cause": "fever"})
	a.step(200.0)
	var b: Sim = NpcKit.copy(a)
	a.step(3.6 * Clock.per_day())
	b.step(3.6 * Clock.per_day())
	_same(a, b, "after the funeral")
	same(NpcKit.npc(b).graves.size(), 2, "both were buried")


func test_the_same_seed_gives_the_same_days() -> void:
	var a: Sim = Sim.new_game(12)
	var b: Sim = Sim.new_game(12)
	var c: Sim = Sim.new_game(13)
	for s: Sim in [a, b, c]:
		s.tick_min = 1.0
		s.step(1500.0)
	_same(a, b, "one seed")
	check(var_to_bytes(a.to_dict()) != var_to_bytes(c.to_dict()), "another seed, another day")
