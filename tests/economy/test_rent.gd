extends TestCase
## Rent, being behind with it, pensions and the daily accounts.

const Kit: GDScript = preload("res://tests/economy/kit.gd")


func test_rent_comes_every_six_days() -> void:
	var sim: Sim = Kit.town()
	sim.pay(Sim.OUTSIDE, "p:3", 2000, "test")
	var had: int = sim.person(3).money + sim.person(4).money
	sim.step(5.0 * 1440.0)
	same(sim.person(3).money + sim.person(4).money, had, "nothing yet")
	sim.step(1440.0 + 180.0)
	same(had - sim.person(3).money - sim.person(4).money, int(Data.dict("shops").rent.homes.house_1), "the rent of the house")
	check(sim.person(3).money > sim.person(4).money and sim.person(4).money > 200, "who has more pays more")
	same(sim.system(&"economy").call("rent_owed", "house_1"), 0, "nothing owed")


func test_nobody_is_left_with_nothing_beside_someone_with_plenty() -> void:
	var sim: Sim = Kit.town()
	sim.pay(Sim.OUTSIDE, "p:3", 2300, "test")
	sim.pay("p:4", Sim.OUTSIDE, 500, "test")
	var rent: int = Data.dict("shops").rent.homes.house_1
	sim.step(6.0 * 1440.0 + 180.0)
	same(sim.person(3).money + sim.person(4).money, 3000 - rent, "all of it is paid")
	close(sim.person(4).money, 100.0 * (3000 - rent) / 3000.0, 2.0, "she keeps the same part of hers as he does")


func test_missing_rent_gets_worse_but_nobody_is_thrown_out() -> void:
	var sim: Sim = Kit.town()
	var heard: Array[Dictionary] = Kit.listen(sim, ["unpaid"])
	var eco: SimSystem = sim.system(&"economy")
	var rent: int = Data.dict("shops").rent.homes.home
	sim.step(6.0 * 1440.0 + 180.0)
	same(eco.rent_owed("home"), rent, "too little for the rent")
	same(sim.person(1).money, 140, "and nothing is taken at first")
	var hers: Array = heard.filter(func(e: Dictionary) -> bool: return e.actor == 1)
	same(hers[0].data, {"amount": rent, "why": "rent", "from": "p:1", "to": Sim.OUTSIDE, "home": "home", "days_late": 0}, "she hears about it")
	sim.step(3.0 * 1440.0)
	same(sim.person(1).money, 40, "the collector comes back, and leaves a little")
	same(eco.rent_owed("home"), rent - 100 - 20, "that much less to pay")
	sim.step(3.0 * 1440.0)
	same(eco.rent_owed("home"), rent - 120 + ceili((rent - 120) * 0.05) + rent, "the next rent and a late fee")
	check(Kit.find(sim, "steam", "p:2") != null, "the kitchen is whole")
	sim.step(4.0 * 1440.0)
	check(Kit.find(sim, "steam", "p:2") == null, "now things are taken, the dearest first")
	check(Kit.find(sim, "pot", "p:2") != null, "never the pot")
	same(sim.person(1).home, "home", "she still lives there")
	sim.pay(Sim.OUTSIDE, "p:1", 3000, "test")
	sim.step(1440.0)
	same(eco.rent_owed("home"), 0, "money clears it")


func test_a_small_debt_costs_a_small_thing_and_gives_change() -> void:
	var sim: Sim = Kit.town()
	sim.pay("p:1", Sim.OUTSIDE, 140, "test")
	sim.pay("p:2", Sim.OUTSIDE, 60, "test")
	var eco: SimSystem = sim.system(&"economy")
	eco.rent.late["home"] = {"owed": 5, "since": -9}
	sim.step(180.0)
	same(eco.rent_owed("home"), 0, "paid")
	check(Kit.find(sim, "steam", "p:2") != null and Kit.find(sim, "pan", "p:2") != null, "not with the pan")
	same(sim.person(2).money, 20 - 5, "a bowl is worth 20 and 5 coins were owed")


func test_things_taken_count_against_the_debt() -> void:
	var sim: Sim = Kit.town()
	sim.pay("p:1", Sim.OUTSIDE, 140, "test")
	sim.pay("p:2", Sim.OUTSIDE, 60, "test")
	var eco: SimSystem = sim.system(&"economy")
	eco.rent.late["home"] = {"owed": 1000, "since": -9}
	sim.step(180.0)
	same(eco.rent_owed("home"), 1000 - 150, "half the price of the steamer")


func test_rent_cannot_be_dodged_by_spending_every_evening() -> void:
	var sim: Sim = Kit.town()
	sim.person(1).job = "farm_hand"
	var paid: Array[Dictionary] = Kit.listen(sim, ["paid"])
	for n: int in 18:
		Kit.work_day(sim)
		if sim.person(1).money > 0:
			sim.pay("p:1", Sim.OUTSIDE, sim.person(1).money, "a feast")
	var rent: int = 0
	for e: Dictionary in paid:
		rent += e.data.amount if e.actor == 1 and e.data.why == "rent" else 0
	check(rent >= 10 * 80, "part of each wage went to the rent: %d coins" % rent)
	var wages: Array = paid.filter(func(e: Dictionary) -> bool: return e.actor == 1 and e.data.why == "wage")
	check(rent <= wages.size() * int(wages[0].data.amount) / 2, "but never more than half")


func test_pension_and_owners() -> void:
	var sim: Sim = Kit.town()
	sim.pay(Sim.OUTSIDE, "shop:market", 20000, "test")
	var yuki: int = sim.person(8).money
	sim.step(1440.0)
	same(sim.person(8).money, yuki + int(Data.dict("shops").daily.pension.amount), "Yuki has her pension")
	same(sim.balance("shop:market"), int(Data.dict("shops").daily.money_cap["shop:market"]), "the owner took the rest")
	sim.pay("shop:tea_stall", Sim.OUTSIDE, sim.balance("shop:tea_stall"), "test")
	sim.step(1440.0)
	same(sim.balance("shop:tea_stall"), int(Data.dict("shops").daily.till_floor["shop:tea_stall"]), "and fills an empty till")
	same(Kit.money_total(sim), 0, "nothing came from nowhere")
