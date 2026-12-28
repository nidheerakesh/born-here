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
	sim.step(6.0 * 1440.0 + 180.0)
	same(eco.call("rent_owed", "home"), 240, "too little for the rent")
	same(sim.person(1).money, 140, "and nothing is taken at first")
	check(heard.any(func(e: Dictionary) -> bool: return e.actor == 1 and e.data.why == "rent"), "she hears about it")
	sim.step(3.0 * 1440.0)
	same(sim.person(1).money, 40, "the collector comes back, and leaves a little")
	same(eco.call("rent_owed", "home"), 240 - 100 - 20, "that much less to pay")
	sim.step(3.0 * 1440.0)
	same(eco.call("rent_owed", "home"), 120 + 6 + 240, "the next rent and a late fee")
	check(Kit.find(sim, "steam", "p:2") != null, "the kitchen is whole")
	sim.step(4.0 * 1440.0)
	check(Kit.find(sim, "steam", "p:2") == null, "now things are taken")
	check(Kit.find(sim, "pot", "p:2") != null, "never the pot")
	same(sim.person(1).home, "home", "she still lives there")
	sim.pay(Sim.OUTSIDE, "p:1", 3000, "test")
	sim.step(1440.0)
	same(eco.call("rent_owed", "home"), 0, "money clears it")


func test_pension_and_owners() -> void:
	var sim: Sim = Kit.town()
	sim.pay(Sim.OUTSIDE, "shop:market", 20000, "test")
	var asha: int = sim.person(8).money
	sim.step(1440.0)
	same(sim.person(8).money, asha + int(Data.dict("shops").daily.pension.amount), "Asha has her pension")
	same(sim.balance("shop:market"), int(Data.dict("shops").daily.money_cap["shop:market"]), "the owner took the rest")
	same(Kit.money_total(sim), 0, "nothing came from nowhere")
