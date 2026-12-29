extends NeedsLab
## Players never die. They are found, nursed at the clinic, and pay for it.


## Leaves the player with nothing until they collapse for good.
func _until_nursed(sim: Sim, heard: Array[Dictionary]) -> bool:
	sim.event.connect(func(e: Dictionary) -> void:
		if e.type in [&"died", &"rescued", &"woke", &"paid"]:
			heard.append(e))
	for n: int in 60 * 24 * 6:
		sim.step(1.0)
		if heard.any(func(e: Dictionary) -> bool: return e.type == &"rescued"):
			return true
	return false


func test_a_player_is_nursed_where_an_npc_dies() -> void:
	for player: bool in [true, false]:
		var sim: Sim = world()
		only(sim, [1])
		sim.person(1).is_player = player
		var heard: Array[Dictionary] = []
		var nursed: bool = _until_nursed(sim, heard)
		same(nursed, player, "nursed")
		same(sim.person(1).alive, player, "alive")


func test_being_nursed_costs_time_money_and_strength() -> void:
	var sim: Sim = world()
	only(sim, [1])
	var me: Person = sim.person(1)
	var heard: Array[Dictionary] = []
	check(_until_nursed(sim, heard), "nursed")
	same(me.place, "clinic", "at the clinic")
	same(me.money, 0, "all 140 coins went to the bill")
	same(sim.balance("org:clinic") + sim.balance("p:1") + sim.balance(Sim.OUTSIDE), 0 - _others(sim), "money adds up")
	same(sim.submit(1, &"move_to", {"place": "home"}).why, "asleep", "cannot leave yet")
	var since: float = sim.clock.t
	while me.activity.get("verb", "") == "nursed":
		sim.step(1.0)
	close(sim.clock.t - since, 1440.0, 10.0, "a whole day is gone")
	check(me.health > 15.0 and me.health < 50.0, "weak: %.0f" % me.health)
	check(me.needs.thirst > 40.0 and me.needs.hunger > 30.0, "fed and watered")
	sim.step(300.0)
	check(me.alive and me.activity.get("verb", "") != "nursed", "back on their feet")


func test_the_rest_of_the_bill_comes_out_of_wages() -> void:
	var sim: Sim = world()
	only(sim, [1])
	_until_nursed(sim, [] as Array[Dictionary])
	var owed: float = needs(sim).call("inner", sim.person(1)).bill
	check(owed > 0.0, "still owes %s" % owed)
	sim.pay(Sim.OUTSIDE, "p:1", 100, "wage")
	sim.emit_event(&"paid", 1, {"amount": 100, "why": "wage", "from": Sim.OUTSIDE, "to": "p:1"})
	same(sim.person(1).money, 50, "half the wage goes to the clinic")
	close(needs(sim).call("inner", sim.person(1)).bill, owed - 50.0, 0.01, "and off the bill")


func test_a_full_clinic_and_a_save_change_nothing() -> void:
	var sim: Sim = world()
	only(sim, [1, 2])
	put_at(sim, 2, "clinic/bed_1")
	sim.person(2).activity = {"verb": "sleep", "since": sim.clock.t, "bed": "clinic/bed_1"}
	needs(sim).call("harm", sim, sim.person(1), "fever", 60.0, "test")
	check(_until_nursed(sim, [] as Array[Dictionary]), "nursed anyway")
	var twin: Sim = Sim.new(1)
	quiet(twin)
	twin.from_dict(sim.to_dict())
	twin.tick_min = sim.tick_min
	sim.step(2000.0)
	twin.step(2000.0)
	same(var_to_str(twin.to_dict()), var_to_str(sim.to_dict()), "the same after loading")


func _others(sim: Sim) -> int:
	var sum: int = 0
	for k: String in sim.accounts:
		if k not in ["org:clinic", "p:1", Sim.OUTSIDE]:
			sum += sim.balance(k)
	return sum
