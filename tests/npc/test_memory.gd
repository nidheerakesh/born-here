extends TestCase
## Deeds are remembered by those who were there or were told, and change what
## people do days later.

var sim: Sim
var n: NpcSystem


func _town(seed_value: int = 1) -> void:
	sim = Sim.new_game(seed_value)
	sim.tick_min = 1.0
	n = NpcKit.npc(sim)
	NpcKit.to_hour(sim, 12.0)
	for p: Person in sim.living():
		NpcKit.well(p)
	sim.person(2).conditions.clear()


## The player takes something of Omar's before his eyes, or behind his back.
func _steal(seen: bool) -> Person:
	NpcKit.alone(sim, [1, 3] if seen else [1])
	NpcKit.stand(sim, 1, "house_1")
	var omar: Person = sim.person(3)
	if seen:
		NpcKit.stand(sim, 3, "house_1", Vector3(1.5, 0, 0), 60.0)
	var thing: Item = sim.make_item("choc", 100.0, Sim.at_place("house_1", sim.person(1).pos), omar.key(), "test")
	var r: Dictionary = sim.submit(1, &"take", {"item": thing.id})
	check(r.ok, "taken: %s" % r.why)
	return omar


## Days pass with nobody lost.
func _days(count: float) -> void:
	n.drive(1, true)
	sim.step(count * Clock.per_day())
	n.drive(1, false)


func test_only_witnesses_know_a_thief() -> void:
	_town()
	_steal(true)
	check(NpcWork.is_thief(sim, sim.person(3), 1), "Omar saw it")
	for p: Person in sim.living():
		if p.id not in [1, 3]:
			check(not NpcWork.is_thief(sim, p, 1), p.name + " was not there and cannot know")
	_town()
	_steal(false)
	for p: Person in sim.living():
		check(not NpcWork.is_thief(sim, p, 1), p.name + " saw nothing")


func test_a_thief_is_not_served_days_later() -> void:
	_town()
	var omar: Person = _steal(true)
	sim.step(3.0)
	_days(2.9)
	check(NpcWork.is_thief(sim, omar, 1), "Omar still knows after three days")
	check(NpcMemory.warmth(omar, 1) < -10.0, "and has not warmed to them: %d" % NpcMemory.warmth(omar, 1))
	# He is alone at the stalls. The thief comes, and then somebody else.
	for who: int in [1, 8]:
		NpcKit.to_hour(sim, 11.0)
		NpcKit.alone(sim, [3, who])
		NpcKit.stand(sim, 3, "market")
		n.mind(omar).off = false
		NpcKit.well(omar)
		omar.job = "shopkeeper"
		sim.submit(3, &"work", {})
		n.mind(omar).task = {"do": "work", "score": 75.0, "since": sim.clock.t}
		sim.step(5.0)
		NpcKit.stand(sim, who, "market", Vector3(1.5, 0, 0), 60.0)
		sim.step(8.0)
		var goods: Dictionary = {}
		for s: Dictionary in sim.system(&"economy").call("stock", sim, "shop:market"):
			if s.kind == "potato":
				goods = s
		var p: Person = sim.person(who)
		p.pos = sim.item_pos(sim.item(goods.item)) + Vector3(0.5, 0, 0.5)
		sim.pay(Sim.OUTSIDE, p.key(), 50, "test")
		var r: Dictionary = sim.submit(who, &"buy", {"item": goods.item, "amount": goods.portion})
		if who == 1:
			check(not r.ok, "no sale to a thief")
			sim.step(60.0)
		else:
			check(r.ok, "Yuki buys as always: %s" % r.why)


func test_a_kindness_is_returned_when_it_is_needed() -> void:
	_town(2)
	NpcKit.alone(sim, [1, 9])
	NpcKit.stand(sim, 1, "green")
	var kenji: Person = NpcKit.stand(sim, 9, "green", Vector3(1.2, 0, 0), 60.0)
	kenji.needs.hunger = 20.0
	var cold: float = NpcMemory.warmth(kenji, 1)
	var bread: Item = sim.make_item("bun", 140.0, Sim.in_hands(sim.person(1)), sim.person(1).key(), "test")
	check(sim.submit(1, &"give", {"item": bread.id, "to": 9}).ok, "given")
	check(NpcMemory.warmth(kenji, 1) > cold + 8.0, "even Kenji warms")
	sim.step(5.0)
	_days(2.0)
	check(NpcMemory.owes(sim, kenji, 1) > 20.0, "he has not forgotten")
	# Two days later the player lies ill at home, and Kenji hears of it. He is
	# the miser of the town, and brings nothing to those he owes nothing.
	var ill: Dictionary = {"id": "fever", "severity": 45.0}
	var came: Array[Dictionary] = NpcKit.listen(sim, ["gave"])
	var p: Person = sim.person(1)
	NpcKit.to_hour(sim, 9.0)
	p.conditions.assign(Sim.new_game(1).person(2).conditions.duplicate(true))
	p.conditions[0].severity = ill.severity
	NpcMemory.add(sim, kenji, "ill", 1, 1)
	kenji.job = ""
	sim.person(9).money = maxi(kenji.money, 100)
	for hour: int in 9:
		NpcKit.stand(sim, 1, "home")
		sim.step(60.0)
	check(came.any(func(e: Dictionary) -> bool: return int(e.actor) == 9 and int(e.data.to) == 1), "Kenji came with something to eat")


func test_news_travels_only_by_talking() -> void:
	_town()
	_steal(true)
	var lena: Person = sim.person(4)
	# In another place she hears nothing, however long it takes.
	sim.step(30.0)
	check(not NpcWork.is_thief(sim, lena, 1), "Lena is away and does not know")
	NpcKit.stand(sim, 3, "green", Vector3.ZERO, 200.0)
	NpcKit.stand(sim, 4, "green", Vector3(1.6, 0, 0), 200.0)
	NpcKit.well(sim.person(3))
	NpcKit.well(lena)
	sim.step(150.0)
	var m: Dictionary = NpcMemory.latest(lena, "robbed", 1)
	check(not m.is_empty(), "he told her")
	if not m.is_empty():
		same([int(m.from), int(m.hop)], [3, 1], "she knows it from him")
		check(absf(float(m.feeling)) < absf(float(NpcMemory.latest(sim.person(3), "robbed", 1).feeling)), "it weighs less, second hand")


func test_memories_fade_and_strong_ones_last() -> void:
	_town()
	var p: Person = sim.person(6)
	p.memories.clear()
	NpcMemory.add(sim, p, "ignored", 1, 6)
	NpcMemory.add(sim, p, "saved", 1, 6)
	NpcMemory.add(sim, p, "insulted", 9, 6)
	var angry: float = NpcMemory.owes(sim, p, 9)
	sim.clock.t += 12.0 * Clock.per_day()
	NpcMemory.new_day(sim, p)
	check(NpcMemory.latest(p, "ignored", 1).is_empty(), "a slight is gone")
	check(NpcMemory.owes(sim, p, 9) > angry * 0.5, "an insult fades")
	check(NpcMemory.owes(sim, p, 1) > 60.0, "a saved life does not: %.0f" % NpcMemory.owes(sim, p, 1))


func test_lists_stay_short() -> void:
	_town()
	var p: Person = sim.person(6)
	NpcMemory.add(sim, p, "saved", 1, 6)
	for i: int in 200:
		sim.clock.t += 700.0
		NpcMemory.add(sim, p, ["fun", "ignored", "praised", "visited"][i % 4], 2 + i % 9, 6)
	check(p.memories.size() <= int(Data.dict("npc").memory.most), "%d memories" % p.memories.size())


func test_neighbours_remember_each_other_too() -> void:
	_town()
	NpcKit.alone(sim, [9, 10])
	NpcKit.stand(sim, 9, "green", Vector3.ZERO, 60.0)
	var ines: Person = NpcKit.stand(sim, 10, "green", Vector3(1.0, 0, 0), 60.0)
	ines.needs.hunger = 25.0
	var i: Item = sim.make_item("bun", 140.0, Sim.in_hands(sim.person(9)), sim.person(9).key(), "test")
	var before: float = NpcMemory.warmth(ines, 9)
	check(sim.submit(9, &"give", {"item": i.id, "to": 10}).ok, "given")
	check(NpcMemory.warmth(ines, 9) > before + 5.0, "Ines warms to Kenji")
