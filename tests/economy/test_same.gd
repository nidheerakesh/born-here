extends TestCase
## The same life at any tick, and after saving and loading.

const Kit: GDScript = preload("res://tests/economy/kit.gd")
const Driver: GDScript = preload("res://tests/economy/driver.gd")


func _days(sim: Sim, days: int) -> void:
	Driver.new().run(sim, days * 1440.0)


func test_fine_and_coarse_ticks_agree() -> void:
	var fine: Sim = Kit.town(3)
	var coarse: Sim = Kit.town(3)
	fine.tick_min = 0.1
	_days(fine, 2)
	_days(coarse, 2)
	for key: String in coarse.accounts:
		if key != Sim.OUTSIDE:
			close(fine.balance(key), coarse.balance(key), maxf(12.0, coarse.balance(key) * 0.02), "money of " + key)
	var a: Dictionary = fine.system(&"economy").shops.prices.level
	var b: Dictionary = coarse.system(&"economy").shops.prices.level
	for k: String in b:
		close(a[k], b[k], 0.03, "price level of " + k)
	var x: Dictionary = Kit.amounts(fine)
	var y: Dictionary = Kit.amounts(coarse)
	for kind: String in y:
		# One customer more or less by midnight is fine.
		var one: float = Data.dict("items")[kind].get("portion", 1.0)
		close(x.get(kind, 0.0), y[kind], maxf(float(y[kind]) * 0.05, one), "amount of " + kind)


func test_a_saved_town_lives_the_same_life() -> void:
	var a: Sim = Kit.town(4)
	var driver: Driver = Driver.new()
	driver.run(a, 3.0 * 1440.0 + 370.0)
	sim_debts(a)
	var b: Sim = Kit.copy(a)
	b.to_dict()
	same(var_to_bytes(b.system(&"economy").to_dict()), var_to_bytes(a.system(&"economy").to_dict()), "the same after loading")
	for n: int in 30:
		for s: Sim in [a, b]:
			Kit.stand(s, 1, Vector3(13, 0, 17))
			s.submit(1, &"buy", {"item": Kit.find(s, "rice", "shop:market").id, "amount": 20 + n})
			for id: int in [3, 5, 6]:
				if s.person(id).job != "" and s.person(id).activity.is_empty():
					Kit.at_work(s, id)
			s.step(173.0)
	same(b.people.size(), a.people.size(), "the same people")
	var x: Dictionary = a.to_dict()
	var y: Dictionary = b.to_dict()
	for k: String in x:
		if k != "systems":
			check(var_to_bytes(x[k]) == var_to_bytes(y[k]), "the same %s after four more days" % k)
	check(var_to_bytes(x.systems.economy) == var_to_bytes(y.systems.economy), "the same economy after four more days")


## So that late rent, unpaid wages and lost jobs are in the save too.
func sim_debts(sim: Sim) -> void:
	sim.pay("org:clinic", Sim.OUTSIDE, sim.balance("org:clinic"), "test")
	Kit.at_work(sim, 4)
	sim.step(600.0)
	var eco: SimSystem = sim.system(&"economy")
	eco.jobs.fired[7] = {"farm_hand": 1}
	eco.rent.late["home"] = {"owed": 200, "since": 2}
	check(not eco.jobs.owed.is_empty(), "someone is owed wages")
