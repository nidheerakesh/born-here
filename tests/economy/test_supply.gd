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


func test_a_shop_that_was_emptied_comes_back() -> void:
	for shop: String in ["shop:market", "shop:tea_stall"]:
		var sim: Sim = Kit.town()
		for i: Item in sim.items.values():
			if i.owner == shop and not i.def().get("fixed", false):
				sim.destroy_item(i, "stolen")
		sim.pay(shop, Sim.OUTSIDE, sim.balance(shop), "test")
		for n: int in 6:
			Kit.work_day(sim)
		Kit.to_hour(sim, 9.0)
		var kinds: int = 0
		for kind: String in Data.dict("shops").stores[shop].goods:
			kinds += 0 if Data.dict("shops").stores[shop].goods[kind].get("pantry", false) else 1
		check(sim.system(&"economy").stock(sim, shop).size() >= kinds * 0.7, "%s has goods again: %d of %d" % [shop, sim.system(&"economy").stock(sim, shop).size(), kinds])
		check(sim.balance(shop) > 300, "%s has money: %d" % [shop, sim.balance(shop)])


func test_the_shop_pays_for_what_is_delivered() -> void:
	var sim: Sim = Kit.town()
	var seen: Array[int] = [0]
	var ledger: Array[Dictionary] = sim.ledger
	sim.event.connect(func(e: Dictionary) -> void:
		if e.type == &"item_made" and e.data.why == "delivered" and Data.dict("prices")[e.data.kind].has("per_g"):
			seen[0] += 1
			var last: Dictionary = ledger[-1]
			same([last.to, last.why], [Sim.OUTSIDE, "supply " + String(e.data.kind)], "paid before it came")
			close(last.amount, float(e.data.amount) * float(Data.dict("prices")[e.data.kind].per_g) * float(Data.dict("shops").pricing.cost_share), 1.0, "the price of the " + String(e.data.kind)))
	for n: int in 2:
		Kit.work_day(sim)
	check(seen[0] >= 10, "%d deliveries" % seen[0])


func test_kitchen_things_wear_out() -> void:
	var sim: Sim = Kit.town()
	Kit.stand(sim, 1, Vector3(-39, 0, -17.5))
	var gone: Array[Dictionary] = Kit.listen(sim, ["item_gone"])
	var pot: Item = Kit.find(sim, "pot", "p:2")
	var meals: int = 0
	pot.state["vessel"] = {"id": "pot", "items": [], "water": 300.0, "oil": 0.0}
	while float(pot.state.get("wear", 0.0)) < 1.0 and meals < 500:
		meals += 1
		sim.emit_event(&"cooked", 1, {"vessel": pot.id, "name": "Rice", "taste": 50.0})
	close(meals, float(pot.def().lasts), 15.0, "meals before it is worn out")
	sim.step(5.0)
	check(sim.item(pot.id) != null, "it holds while there is soup in it")
	pot.state.vessel.water = 0.0
	sim.step(5.0)
	check(sim.item(pot.id) == null, "then it breaks")
	same(gone.filter(func(e: Dictionary) -> bool: return e.data.kind == "pot").map(func(e: Dictionary) -> String: return e.data.why), ["broke"], "and the world hears why")
	check(Kit.find(sim, "knife", "p:2").state.wear > 0.5, "the knife is worn too")
	for n: int in 200:
		sim.emit_event(&"ate", 1, {"food": "Rice", "fed_by": 1})
	sim.step(5.0)
	check(gone.any(func(e: Dictionary) -> bool: return e.data.kind in ["plate", "bowl"]), "and plates break")
	same(sim.items.values().filter(func(i: Item) -> bool: return i.owner == "p:3" and i.state.has("wear")).size(), 0, "nobody else's")


func test_a_worn_pot_that_is_always_full_bursts() -> void:
	var sim: Sim = Kit.town()
	var pot: Item = Kit.find(sim, "pot", "p:2")
	pot.state["wear"] = 0.99
	pot.state["vessel"] = {"id": "pot", "items": [], "water": 300.0, "oil": 0.0}
	for n: int in 12:
		sim.emit_event(&"cooked", 1, {"vessel": pot.id, "name": "Rice", "taste": 50.0})
	sim.step(2.0)
	check(sim.item(pot.id) == null, "it does not last for ever")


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


func test_every_box_is_far_bigger_than_what_is_kept_in_it() -> void:
	var sim: Sim = Kit.town()
	for shop: String in Data.dict("shops").stores:
		var most: Dictionary = {}
		var goods: Dictionary = Data.dict("shops").stores[shop].goods
		for kind: String in goods:
			var d: Dictionary = Data.dict("items")[kind]
			var grams: float = float(d.get("weight_g", 0.0)) if d.unit == "count" else 1.0
			most[kind] = float(goods[kind].keep) * float(Data.dict("shops").pricing.overstock) * grams
		var boxes: Array[Item] = sim.system(&"economy").shops.boxes(sim, shop)
		for n: int in boxes.size():
			var sum: float = 0.0
			for kind: String in goods:
				sum += float(most[kind]) if int(goods[kind].box) == n else 0.0
			check(sum < float(boxes[n].def().holds_g) / 2.0, "%s box %d holds at most %d g" % [shop, n, sum])


## The slowest tick of a day, taking the best of several equal runs so that a
## busy machine does not decide the result.
func test_no_tick_is_slow() -> void:
	var best: Array[int] = []
	for n: int in 12:
		var took: Array[int] = _time_a_day()
		if best.is_empty():
			best = took
		for k: int in took.size():
			best[k] = mini(best[k], took[k])
		if n >= 3 and best.max() < 200:
			break
	var sum: int = 0
	for t: int in best:
		sum += t
	var worst: int = best.max()
	print("        economy tick over a day: %.1f us on average, %d us at worst (quarter %d)" % [float(sum) / best.size(), worst, best.find(worst)])
	check(worst < 200, "%d us at worst" % worst)


func _time_a_day() -> Array[int]:
	var sim: Sim = Kit.town()
	for n: int in 320:
		sim.make_item("tomato", 70.0, Sim.at_place("farm", Vector3(55 + n % 20, 0, n / 20)), "org:farm")
	var eco: SimSystem = sim.system(&"economy")
	var out: Array[int] = []
	for n: int in 5760:
		if n % 60 == 0:
			for p: Person in sim.living():
				if p.job != "" and p.activity.is_empty():
					Kit.at_work(sim, p.id)
		sim.clock.t += 0.25
		var t: int = Time.get_ticks_usec()
		eco.step(sim, 0.25)
		out.append(Time.get_ticks_usec() - t)
	return out


func test_looking_at_the_shelves_is_cheap() -> void:
	var sim: Sim = Kit.town()
	Kit.at_work(sim, 3)
	var eco: SimSystem = sim.system(&"economy")
	var t: int = Time.get_ticks_usec()
	for n: int in 1000:
		eco.stock(sim, "shop:market")
	var each: float = (Time.get_ticks_usec() - t) / 1000.0
	print("        looking at the market shelves: %.1f us" % each)
	check(each < 50.0, "%.1f us" % each)
	Kit.to_hour(sim, 9.0)
	Kit.at_work(sim, 3)
	Kit.stand(sim, 1, Vector3(13, 0, 17))
	var before: float = _have(sim, "rice")
	sim.submit(1, &"buy", {"item": Kit.find(sim, "rice", "shop:market").id, "amount": 200})
	close(_have(sim, "rice"), before - 200.0, 0.001, "and what is seen is always true")
	sim.submit(1, &"take", {"item": Kit.find(sim, "rice", "shop:market").id, "amount": 100})
	close(_have(sim, "rice"), before - 300.0, 0.001, "also after a theft")
