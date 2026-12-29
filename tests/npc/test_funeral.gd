extends TestCase
## A neighbour dies. Those who cared come, and the grave stays.

var sim: Sim
var n: NpcSystem


func _death(who: int, seed_value: int = 1) -> void:
	sim = Sim.new_game(seed_value)
	sim.tick_min = 1.0
	n = NpcKit.npc(sim)
	n.drive(1, true)
	NpcKit.to_hour(sim, 11.0)
	var p: Person = sim.person(who)
	p.alive = false
	p.health = 0.0
	sim.emit_event(&"died", who, {"cause": "fever"})


func test_the_town_buries_its_dead() -> void:
	_death(8)
	var told: Array[Dictionary] = NpcKit.listen(sim, ["funeral"])
	var there: Dictionary = {}
	for m: int in 1440 + 420:
		sim.step(1.0)
		for f: Dictionary in n.funerals:
			if f.began:
				for p: Person in sim.living():
					if p.place == "cemetery" and p.path.is_empty():
						there[p.id] = int(there.get(p.id, 0)) + 1
	same(told.size(), 2, "it began and it ended")
	same(int(told[0].t / Clock.per_day()), 1, "the day after")
	check(int(there.get(9, 0)) >= 25, "Kenji, her grandson, stood there: %s" % [there])
	check(int(there.get(2, 0)) >= 25, "Rosa, her friend, too")
	check(there.size() >= 3, "%d people came" % there.size())
	check(there.size() < 10, "but not those who hardly knew her: %d" % there.size())
	same(n.graves.size(), 1, "one grave")
	var g: Dictionary = n.graves[0]
	same([g.name, g.who, g.place], ["Yuki", 8, "cemetery"], "her name is on it")
	close((float(g.died) - float(g.born)) / Clock.per_day() / float(Data.dict("time").days_per_year), 67.0, 0.01, "and her years")
	same(sim.map.place_at(g.pos), "cemetery", "in the cemetery")
	var b: Sim = NpcKit.copy(sim)
	same(NpcKit.npc(b).graves, n.graves, "it is still there after loading")


func test_grief_shows_and_passes() -> void:
	_death(8)
	var kenji: Person = sim.person(9)
	sim.step(60.0)
	var first: float = n.grief_of(sim, kenji)
	check(first > 30.0, "Kenji grieves: %.0f" % first)
	same(n.grief_of(sim, sim.person(6)) < first * 0.5, true, "Grace hardly does")
	NpcKit.to_hour(sim, 11.0)
	check(NpcWords.state(sim, kenji) == "grief", "it is what he speaks of")
	var last: float = first
	for d: int in 3:
		sim.step(1.5 * Clock.per_day())
		var now: float = n.grief_of(sim, kenji)
		check(now < last, "a little less each time: %.0f, then %.0f" % [last, now])
		last = now
	check(last > 10.0, "a grandmother is not forgotten in a week: %.0f" % last)
	sim.clock.t += 60.0 * Clock.per_day()
	check(n.grief_of(sim, kenji) < 14.0, "and in two months it rests")


func test_who_has_not_heard_does_not_come() -> void:
	_death(8)
	for p: Person in sim.living():
		if p.home != "house_3" and p.place != "house_3" and NpcMemory.latest(p, "died", 8).is_empty() == false:
			check(sim.near(p, sim.person(8).pos, 15.0), p.name + " knows without having been there")
	check(NpcMemory.latest(sim.person(11), "died", 8).is_empty(), "Sam does not know yet")
	check(not NpcFuneral.knows(sim.person(11), 8), "so he has no funeral to go to")


## Players do not die, but their mother may, and the player is told by the town.
func test_a_death_in_the_night_and_two_deaths() -> void:
	_death(2)
	sim.step(30.0)
	sim.person(8).alive = false
	sim.emit_event(&"died", 8, {"cause": "fever"})
	sim.step(2.2 * Clock.per_day())
	same(n.graves.size(), 2, "two graves")
	check(n.graves[0].pos.distance_to(n.graves[1].pos) > 1.5, "beside each other")
