extends TestCase


func test_a_theft_nobody_saw_is_still_a_theft() -> void:
	var sim: Sim = Sim.new_game(1)
	sim.systems.erase(&"npc")
	var thief: Person = sim.person(1)
	var pot: Item = sim.make_item("pot", 1.0, Sim.in_hands(thief), "p:1")
	var rice: Item = sim.make_item("rice", 100.0, Sim.at_place("house_4", sim.map.centre("house_4")), "p:10")
	for p: Person in sim.living():
		p.pos = sim.map.centre("farm")
		p.place = "farm"
	thief.pos = sim.map.centre("house_4")
	thief.place = "house_4"
	var heard: Array[Dictionary] = []
	sim.event.connect(func(e: Dictionary) -> void:
		if e.type == &"theft":
			heard.append(e))
	check(sim.submit(1, &"cook", {"op": "add", "vessel": pot.id, "item": rice.id}).ok, "takes it")
	same(heard.size(), 1, "one theft")
	check(heard.size() == 1 and (heard[0].data.seen_by as Array).is_empty(), "seen by nobody")
