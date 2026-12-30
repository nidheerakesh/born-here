extends TestCase
## Rosa starts ill. Neighbours are kind once or twice. That does not save her:
## somebody has to look after her.


func test_neighbours_help_a_little_and_it_is_not_enough() -> void:
	var gifts: int = 0
	for s: int in [21, 22]:
		var w: NpcWatcher = NpcWatcher.new(s, false)
		var got: Array[Dictionary] = NpcKit.listen(w.sim, ["gave"])
		w.days(7.0)
		var rosa: Array = w.deaths.filter(func(d: Dictionary) -> bool: return d.id == 2)
		same(rosa.size(), 1, "seed %d: left alone she dies, health %.0f" % [s, w.sim.person(2).health])
		if not rosa.is_empty():
			check(int(rosa[0].day) >= 3, "seed %d: not at once, on day %d" % [s, rosa[0].day])
		var to_her: Array = got.filter(func(e: Dictionary) -> bool: return int(e.data.to) == 2)
		gifts += to_her.size()
		check(to_her.size() <= 4, "seed %d: %d gifts of food are not a rota" % [s, to_her.size()])
		for e: Dictionary in to_her:
			check(NpcMind.trait_of(w.sim.person(e.actor), "kind") >= 0.65, "%s is one of the kind ones" % w.sim.person(e.actor).name)
	check(gifts >= 1, "somebody came by with food")


## How the player's character looks after her differs from town to town: by the
## spoon, at the clinic, or with a pot on the stove, which she eats from herself.
func test_looked_after_she_gets_well() -> void:
	var grateful: int = 0
	for s: int in [23, 24, 25]:
		var w: NpcWatcher = NpcWatcher.new(s, true)
		w.days(6.0)
		var rosa: Person = w.sim.person(2)
		check(rosa.alive and rosa.health > 80.0, "seed %d: health %.0f" % [s, rosa.health])
		check(NpcMemory.warmth(rosa, 1) > 80.0, "seed %d: she is fond of her child" % s)
		grateful += 1 if NpcMemory.owes(w.sim, rosa, 1) > 20.0 else 0
	check(grateful >= 2, "and she knows who did it, in %d towns of 3" % grateful)
