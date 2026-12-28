extends TestCase
## Goods run out, prices answer, and supply brings both back.

const Kit: GDScript = preload("res://tests/economy/kit.gd")


func _have(sim: Sim, kind: String) -> float:
	var sum: float = 0.0
	for s: Dictionary in sim.system(&"economy").call("stock", sim, "shop:market"):
		sum += s.amount if s.kind == kind else 0.0
	return sum


func _level(sim: Sim, kind: String) -> float:
	return sim.system(&"economy").shops.prices.level_of("shop:market", kind)


func test_a_shop_nobody_supplies_runs_out_and_recovers() -> void:
	var sim: Sim = Kit.town()
	var rice: Dictionary = Data.dict("shops").stores["shop:market"].goods.rice
	var every: Variant = rice.every_days
	rice.every_days = 0
	for n: int in 7:
		Kit.work_day(sim)
	close(_have(sim, "rice"), 0.0, 0.001, "no rice after a week")
	var high: float = _level(sim, "rice")
	check(high > 1.5, "the price has risen: x%.2f" % high)
	check(high <= float(Data.dict("shops").pricing.highest), "but within its limit")
	rice.every_days = every
	for n: int in 4:
		Kit.work_day(sim)
	check(_have(sim, "rice") > 5000.0, "rice again: %d g" % _have(sim, "rice"))
	check(_level(sim, "rice") < 1.15, "and back to its price: x%.2f" % _level(sim, "rice"))


func test_without_farm_hands_the_vegetables_run_out() -> void:
	var sim: Sim = Kit.town()
	for n: int in 6:
		Kit.work_day(sim, ["farm_hand"])
	close(_have(sim, "tomato"), 0.0, 0.001, "nobody picked tomatoes")
	check(_have(sim, "rice") > 0.0, "rice comes from elsewhere")
	check(_level(sim, "tomato") > 1.3, "tomatoes would be dear: x%.2f" % _level(sim, "tomato"))


func test_farm_work_makes_the_crops_that_reach_the_market() -> void:
	var sim: Sim = Kit.town()
	var grown: Array[Dictionary] = Kit.listen(sim, ["item_made"])
	for i: Item in sim.items.values():
		if i.kind == "onion":
			sim.destroy_item(i, "test")
	Kit.work_day(sim)
	Kit.work_day(sim)
	check(_have(sim, "onion") > 500.0, "onions on the stall: %d g" % _have(sim, "onion"))
	var by_farm: float = 0.0
	for e: Dictionary in grown:
		if e.data.kind == "onion":
			by_farm += e.data.amount
			same(e.data.why, "made", "every onion was grown here")
	var hours: float = sim.system(&"economy").jobs.effort.farm_hand / 60.0
	close(by_farm, hours * float(Data.dict("shops").stores["org:farm"].goods.onion.per_hour), 400.0, "as many as the hours worked")


func test_snacks_need_a_cook_and_flour() -> void:
	var sim: Sim = Kit.town()
	for i: Item in sim.items.values():
		if i.kind == "samosa" or (i.kind == "flour" and i.owner == "shop:tea_stall"):
			sim.destroy_item(i, "test")
	var goods: Dictionary = Data.dict("shops").stores["shop:tea_stall"].goods.flour
	var every: Variant = goods.every_days
	goods.every_days = 0
	Kit.at_work(sim, 6)
	sim.step(180.0)
	close(Kit.amounts(sim).get("samosa", 0.0), 0.0, 0.001, "no flour, no samosas")
	goods.every_days = every
	Kit.work_day(sim)
	Kit.to_hour(sim, 6.0)
	Kit.at_work(sim, 6)
	sim.step(240.0)
	check(float(Kit.amounts(sim).get("samosa", 0.0)) > 0.0, "samosas after the flour came")
	var flour: float = Data.dict("shops").stores["shop:tea_stall"].goods.flour.keep
	check(Kit.find(sim, "flour", "shop:tea_stall").amount < flour, "and flour was used")


func test_nobody_at_the_shop_means_no_delivery() -> void:
	var sim: Sim = Kit.town()
	var before: int = sim.balance("shop:market")
	for n: int in 3:
		Kit.work_day(sim, ["shopkeeper"])
	same(sim.balance("shop:market"), before, "no trade at all")


func test_food_goes_off() -> void:
	var sim: Sim = Kit.town()
	var fish: Item = Kit.give_new(sim, 1, "fish", 200.0)
	var rice: Item = Kit.give_new(sim, 1, "rice", 200.0)
	sim.step(720.0)
	check(fish.state.fresh < 0.7 and fish.state.fresh > 0.4, "half a day old: %.2f" % fish.state.fresh)
	check(not fish.state.get("spoiled", false), "still good")
	sim.step(1080.0)
	check(fish.state.get("spoiled", false), "gone off")
	same(fish.state.fresh, 0.0, "not fresh at all")
	same(rice.state, {}, "rice keeps")
	var new_fish: Item = Kit.give_new(sim, 1, "fish", 100.0)
	sim.submit(1, &"take", {"item": new_fish.id})
	var r: Dictionary = sim.submit(1, &"take", {"item": new_fish.id, "slot": "bag"})
	same(r.data.item, new_fish.id, "good fish is not mixed with bad")
	sim.step(4.0 * 1440.0)
	same(sim.item(fish.id), null, "and in the end it is gone")


func test_shops_do_not_sell_what_went_off() -> void:
	var sim: Sim = Kit.town()
	for n: int in 4:
		Kit.work_day(sim)
		Kit.to_hour(sim, 11.0)
		for s: Dictionary in sim.system(&"economy").call("stock", sim, "shop:market"):
			check(float(s.fresh) > 0.0, s.kind + " is still good")


func test_a_tick_is_cheap() -> void:
	var sim: Sim = Kit.town()
	sim.tick_min = 0.1
	for n: int in 320:
		sim.make_item("tomato", 70.0, Sim.at_place("farm", Vector3(55 + n % 20, 0, n / 20)), "org:farm")
	check(sim.items.size() >= 500, "%d things" % sim.items.size())
	for n: int in [3, 5, 4, 6]:
		sim.step(30.0)
		Kit.at_work(sim, n)
	Kit.to_hour(sim, 9.0)
	var eco: SimSystem = sim.system(&"economy")
	var began: int = Time.get_ticks_usec()
	var spent: Array[int] = []
	for n: int in 3000:
		sim.clock.t += 0.1
		var t: int = Time.get_ticks_usec()
		eco.step(sim, 0.1)
		spent.append(Time.get_ticks_usec() - t)
	var each: float = float(Time.get_ticks_usec() - began) / 3000.0
	spent.sort()
	print("        economy tick: %.1f us on average, %d us in the slowest 1 in 100, %d us at worst" % [each, spent[2970], spent[-1]])
	check(each < 100.0, "%.1f us a tick" % each)
