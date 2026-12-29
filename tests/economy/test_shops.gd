extends TestCase
## Buying, selling, opening hours and the story's 140 coins.

const Kit: GDScript = preload("res://tests/economy/kit.gd")

const STALL: Vector3 = Vector3(13, 0, 17)


func _open_market() -> Sim:
	var sim: Sim = Kit.town()
	Kit.to_hour(sim, 8.5)
	Kit.at_work(sim, 3)
	return sim


func test_an_onion_and_two_eggs() -> void:
	var sim: Sim = _open_market()
	Kit.stand(sim, 1, Vector3(8, 0, 17))
	var had: float = Kit.find(sim, "onion", "shop:market").amount
	var r: Dictionary = sim.submit(1, &"buy", {"item": Kit.find(sim, "onion", "shop:market").id})
	check(r.ok, "buys an onion: " + r.why)
	close(r.data.amount, 60.0, 0.001, "one onion")
	close(Kit.find(sim, "onion", "shop:market").amount, had - 60.0, 0.001, "the stall has one less")
	Kit.stand(sim, 1, Vector3(20, 0, 17))
	var eggs: Item = Kit.find(sim, "egg", "shop:market")
	var shown: int = sim.system(&"economy").call("price_of", sim, eggs, 100.0)
	var before: int = sim.balance("shop:market")
	r = sim.submit(1, &"buy", {"item": eggs.id, "amount": 100})
	same(r.data.price, shown, "pays the price that was shown")
	same(sim.balance("shop:market") - before, shown, "the shop got it")
	same(sim.item(r.data.item).where.slot, "bag", "into the bag")
	same(sim.item(r.data.item).owner, "p:1", "hers now")
	check(sim.person(1).money >= 110, "plenty left: %d coins" % sim.person(1).money)


func test_140_on_snacks_leaves_too_little_for_the_clinic() -> void:
	var sim: Sim = Kit.town()
	Kit.at_work(sim, 6)
	Kit.stand(sim, 1, Vector3(36, 0, 12))
	var eco: SimSystem = sim.system(&"economy")
	var kinds: Array = (eco.call("stock", sim, "shop:tea_stall") as Array).map(func(s: Dictionary) -> String: return s.kind)
	kinds.sort()
	same(kinds, ["banana_chips", "bun", "samosa", "sweet", "tea_cup"], "what the cafe sells, not its flour")
	for round_no: int in 3:
		for s: Dictionary in eco.call("stock", sim, "shop:tea_stall"):
			if sim.person(1).money >= 100:
				check(sim.submit(1, &"buy", {"item": s.item}).ok, "buys " + s.kind)
	check(sim.person(1).money < 100, "less than the clinic asks: %d coins" % sim.person(1).money)
	check(sim.carried(1).size() >= 3, "a few snacks were enough")


func test_buy_fails() -> void:
	var sim: Sim = _open_market()
	Kit.stand(sim, 1, STALL)
	var rice: Item = Kit.find(sim, "rice", "shop:market")
	same(sim.submit(1, &"buy", {"item": 99999}).why, "not_for_sale", "nothing")
	same(sim.submit(1, &"buy", {"item": Kit.find(sim, "fish", "shop:market").id}).why, "too_far", "the other stall")
	same(sim.submit(1, &"buy", {"item": rice.where.id}).why, "not_for_sale", "the stall itself")
	same(sim.submit(1, &"buy", {"item": Kit.give_new(sim, 1, "salt", 10.0).id}).why, "not_for_sale", "her own salt")
	same(sim.submit(1, &"buy", {"item": rice.id, "amount": 0}).why, "bad_args", "none of it")
	same(sim.submit(1, &"buy", {"item": rice.id, "amount": 5000}).why, "no_money", "more than she has")
	sim.pay(Sim.OUTSIDE, "p:1", 5000, "test")
	same(sim.submit(1, &"buy", {"item": rice.id, "amount": 9000}).why, "too_heavy", "more than the bag holds")
	rice.state["spoiled"] = true
	same(sim.submit(1, &"buy", {"item": rice.id}).why, "not_for_sale", "gone off")
	rice.state.erase("spoiled")
	sim.submit(3, &"work", {"stop": true})
	same(sim.submit(1, &"buy", {"item": rice.id}).why, "closed", "nobody is serving")
	Kit.at_work(sim, 3)
	check(sim.submit(1, &"buy", {"item": rice.id}).ok, "served again")
	same(sim.person(1).money, 5140 - 6, "paid once")


func test_it_closes_at_six() -> void:
	var sim: Sim = _open_market()
	var heard: Array[Dictionary] = Kit.listen(sim, ["shop_opened", "shop_closed"])
	check(sim.system(&"economy").call("is_open", sim, "shop:market"), "open by day")
	Kit.stand(sim, 1, STALL)
	Kit.to_hour(sim, 18.0)
	same(sim.submit(1, &"buy", {"item": Kit.find(sim, "rice", "shop:market").id}).why, "closed", "after hours")
	same(heard.size(), 1, "one closing")
	same(heard[0].data.shop, "shop:market", "the market")
	Kit.to_hour(sim, 7.0)
	same(Kit.at_work(sim, 3).why, "closed", "too early to open")
	Kit.to_hour(sim, 8.0)
	check(Kit.at_work(sim, 3).ok, "opens at eight")
	same(heard[-1].type, &"shop_opened", "and the world hears it")


func test_sell() -> void:
	var sim: Sim = _open_market()
	Kit.stand(sim, 1, STALL)
	var eggs: Item = Kit.give_new(sim, 1, "egg", 200.0)
	var before: float = Kit.amounts(sim).egg
	var shown: int = sim.system(&"economy").call("offer_for", sim, "shop:market", eggs, 100.0)
	var r: Dictionary = sim.submit(1, &"sell", {"item": eggs.id, "shop": "shop:market", "amount": 100})
	check(r.ok, "sells two eggs: " + r.why)
	same(r.data.price, shown, "for what the shop said")
	check(shown >= 5 and shown <= 7, "about half of the 14 coins they cost: %d" % shown)
	same(sim.item(r.data.item).owner, "shop:market", "on the shelf")
	close(Kit.amounts(sim).egg, before, 0.001, "no egg appeared")
	same(sim.submit(1, &"sell", {"item": eggs.id, "shop": "shop:nowhere"}).why, "not_wanted", "no such shop")
	same(sim.submit(1, &"sell", {"item": Kit.give_new(sim, 1, "samosa", 60.0).id, "shop": "shop:market"}).why, "not_wanted", "they do not deal in snacks")
	same(sim.submit(1, &"sell", {"item": Kit.give_new(sim, 1, "salt", 10.0).id, "shop": "shop:market"}).why, "not_wanted", "a pinch of salt")
	same(sim.submit(1, &"sell", {"item": Kit.give_new(sim, 5, "salt", 10.0).id, "shop": "shop:market"}).why, "too_far", "not in her hands")
	var others: Item = sim.make_item("rice", 500.0, Sim.in_bag(sim.person(1)), "p:5")
	same(sim.submit(1, &"sell", {"item": others.id, "shop": "shop:market"}).why, "not_yours", "someone else's rice")
	var pot: Item = Kit.give_new(sim, 1, "pot", 1.0, "hands")
	pot.state["vessel"] = {"items": [], "water": 500.0}
	same(sim.submit(1, &"sell", {"item": pot.id, "shop": "shop:market"}).why, "not_wanted", "not with soup in it")
	pot.state.vessel.water = 0.0
	var all: int = sim.balance("shop:market")
	sim.pay("shop:market", Sim.OUTSIDE, all, "test")
	same(sim.submit(1, &"sell", {"item": pot.id, "shop": "shop:market"}).why, "shop_has_no_money", "an empty till")
	sim.pay(Sim.OUTSIDE, "shop:market", all, "test")
	check(sim.submit(1, &"sell", {"item": pot.id, "shop": "shop:market"}).ok, "a pot is worth something")
	Kit.to_hour(sim, 19.0)
	same(sim.submit(1, &"sell", {"item": eggs.id, "shop": "shop:market"}).why, "closed", "at night")
	Kit.stand(sim, 1, Vector3(-36, 0, -14))
	same(sim.submit(1, &"sell", {"item": eggs.id, "shop": "shop:market"}).why, "too_far", "from home")


func test_the_shop_does_not_want_too_much() -> void:
	var sim: Sim = _open_market()
	Kit.stand(sim, 1, STALL)
	var salt: Item = Kit.give_new(sim, 1, "salt", 5000.0)
	same(sim.submit(1, &"sell", {"item": salt.id, "shop": "shop:market"}).why, "not_wanted", "it has salt")


func test_buying_and_selling_back_never_pays() -> void:
	var r: Dictionary = Data.dict("shops").pricing
	check(float(r.buy_share) < float(r.lowest), "what a shop gives is always below what it ever asks")
	var sim: Sim = _open_market()
	sim.pay(Sim.OUTSIDE, "p:1", 5000, "test")
	var had: int = sim.person(1).money
	for n: int in 60:
		Kit.stand(sim, 1, Vector3(20, 0, 17))
		var b: Dictionary = sim.submit(1, &"buy", {"item": Kit.find(sim, "egg", "shop:market").id, "amount": 500})
		sim.step(5.0)
		if b.ok:
			sim.submit(1, &"sell", {"item": b.data.item, "shop": "shop:market"})
	check(sim.person(1).money < had, "sixty rounds of trading lose money")


func test_every_kind_has_a_price_and_a_known_item() -> void:
	var kinds: int = 0
	for key: String in Data.dict("shops").stores:
		var goods: Dictionary = Data.dict("shops").stores[key].goods
		kinds += goods.size()
		for kind: String in goods:
			check(Data.dict("items").has(kind), kind + " is an item")
			check(Data.dict("prices").has(kind), kind + " has a price")
	check(kinds <= 60, "each kind in each store has its own minute in the hour")
	for kind: String in ["rice", "egg", "flour", "potato", "onion", "tomato", "fish", "oil", "milk", "sugar", "salt", "chilli", "choc", "coconut", "curry_leaves", "garlic", "ginger", "green_chilli", "turmeric", "coriander", "lentils", "chicken", "banana", "tea", "pot", "pan", "steam", "bowl", "plate", "board", "spoon", "knife"]:
		check(Kit.find(Kit.town(), kind, "shop:market") != null, kind + " is in the market")


func test_home_starts_with_one_meal() -> void:
	var sim: Sim = Kit.town()
	var food: Dictionary = {}
	for i: Item in sim.items.values():
		if sim.item_place(i) == "home" and i.def().unit != "count":
			food[i.kind] = i.amount
	same(food.keys(), ["rice", "salt"], "only rice and salt")
	close(food.rice, 150.0, 0.0, "one meal of rice")


func test_buying_makes_a_thing_wanted() -> void:
	var levels: Array[float] = []
	for buys: bool in [false, true]:
		var sim: Sim = _open_market()
		sim.pay(Sim.OUTSIDE, "p:1", 5000, "test")
		Kit.stand(sim, 1, STALL)
		for n: int in 4:
			if buys:
				check(sim.submit(1, &"buy", {"item": Kit.find(sim, "lentils", "shop:market").id, "amount": 900}).ok, "buys")
				sim.submit(1, &"put", {"item": sim.carried(1)[0].id})
			sim.step(60.0)
		levels.append(sim.system(&"economy").shops.prices.level_of("shop:market", "lentils"))
	check(levels[1] > levels[0] + 0.03, "x%.2f against x%.2f" % [levels[1], levels[0]])


func test_a_shop_never_pays_by_its_raised_price() -> void:
	var sim: Sim = _open_market()
	var eco: SimSystem = sim.system(&"economy")
	var pan: Item = Kit.give_new(sim, 1, "pan", 1.0)
	eco.shops.prices.level["shop:market/pan"] = 1.0
	var normal: int = eco.offer_for(sim, "shop:market", pan)
	eco.shops.prices.level["shop:market/pan"] = 1.8
	same(eco.offer_for(sim, "shop:market", pan), normal, "dear in the shop, no dearer from her")
	pan.state["wear"] = 0.5
	close(eco.offer_for(sim, "shop:market", pan), normal / 2.0, 1.0, "a worn pan is worth less")


func test_asking_about_a_place_that_is_no_shop() -> void:
	var sim: Sim = _open_market()
	Kit.at_work(sim, 5)
	var eco: SimSystem = sim.system(&"economy")
	for what: String in ["org:clinic", "org:farm", "shop:nowhere", ""]:
		same(eco.is_open(sim, what), false, what + " is no shop")
		same(eco.stock(sim, what).size(), 0, what + " sells nothing")


func test_soup_is_not_for_sale() -> void:
	var sim: Sim = _open_market()
	Kit.stand(sim, 1, Vector3(20, 0, 17))
	var bowl: Item = Kit.find(sim, "bowl", "shop:market")
	bowl.state["vessel"] = {"id": "bowl", "items": [], "water": 200.0, "oil": 0.0}
	same(sim.submit(1, &"buy", {"item": bowl.id}).why, "not_for_sale", "a bowl someone filled")
