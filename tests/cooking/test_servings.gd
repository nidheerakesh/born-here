extends TestTown
## What a serving is called and worth, and when a dish is announced.


## A plate of plain rice and fish curry.
func _rice_and_curry() -> int:
	_start()
	var plate: int = _new("plate")
	var k: TestKitchen = TestKitchen.new([["add", "pot", {"rice": 100, "water": 260, "salt": 2}], ["heat", "pot", 2], ["wait", 20]])
	sim.item(plate).state.vessel = k.vs.plate
	var pot: int = _new("pot")
	sim.item(pot).state.vessel = k.vs.pot
	_do(&"cook", {"op": "pour", "vessel": pot, "into": plate})
	k.do(["add", "pot", {"onion": 60, "tomato": 70, "fish": 150, "oil": 10, "chilli": 1, "salt": 2, "water": 150}])
	k.wait(20)
	_do(&"cook", {"op": "pour", "vessel": pot, "into": plate, "share": 0.6})
	same(_food(plate).name, "Plain rice and fish curry", "two dishes")
	return plate


func _lot(id: int, kind: String) -> int:
	for i: Dictionary in sim.item(id).state.vessel.items:
		if i.k == kind:
			return i.id
	return 0


func test_a_plate_forgets_a_dish_that_was_taken_off() -> void:
	var plate: int = _rice_and_curry()
	var bowl: int = _new("bowl")
	_do(&"cook", {"op": "take", "vessel": plate, "into": bowl, "lot": _lot(plate, "rice"), "share": 0.4})
	same(_food(plate).name, "Plain rice and fish curry", "some rice taken")
	for n: int in 4:
		_do(&"cook", {"op": "take", "vessel": plate, "into": bowl, "lot": _lot(plate, "rice"), "share": 0.6})
	check("lain rice and" not in _food(plate).name, "the rice is almost gone: " + _food(plate).name)
	plate = _rice_and_curry()
	bowl = _new("bowl")
	for k: String in ["fish", "onion", "tomato"]:
		_do(&"cook", {"op": "take", "vessel": plate, "into": bowl, "lot": _lot(plate, k)})
	check("curry" not in _food(plate).name, "only rice is left: " + _food(plate).name)


func test_a_plate_drowned_in_liquid_is_not_two_dishes() -> void:
	for liquid: Array in [["water", 200.0], ["oil", 80.0], ["milk", 150.0]]:
		var plate: int = _rice_and_curry()
		KitchenRules.add(sim.item(plate).state.vessel, liquid[0], 10.0)
		same(_food(plate).name, "Plain rice and fish curry", "a splash of " + liquid[0])
		KitchenRules.add(sim.item(plate).state.vessel, liquid[0], liquid[1])
		check("lain rice and" not in _food(plate).name, "drowned in %s: %s" % [liquid[0], _food(plate).name])
	var wet: int = _rice_and_curry()
	var cup: int = _new("bowl")
	KitchenRules.add(sim.item(cup).state.vessel, "water", 10.0)
	_do(&"cook", {"op": "pour", "vessel": cup, "into": wet})
	same(_food(wet).name, "Plain rice and fish curry", "a splash poured from a bowl")


func test_nothing_is_announced_away_from_the_stove() -> void:
	_start()
	var pot: int = _rice_on()
	var plate: int = _new("plate")
	run(sim, 21.0)
	_do(&"use", {"object": STOVE, "set": 0})
	same(_told().size(), 1, "announced when done")
	_do(&"cook", {"op": "pour", "vessel": pot, "into": plate, "share": 0.5})
	for id: int in [plate, pot]:
		sim.system(&"cooking").call("take_share", sim, sim.item(id), 0.3)
		_do(&"cook", {"op": "add", "vessel": id, "item": _new("salt", 30.0)})
		sim.system(&"cooking").call("take_share", sim, sim.item(id), 0.3)
		_do(&"cook", {"op": "add", "vessel": id, "item": _new("oil", 30.0)})
		_do(&"cook", {"op": "pour", "vessel": id, "into": _new("bowl"), "share": 0.5})
	same(_told().size(), 1, "eating, salting and serving are not cooking: %s" % [_told()])


func test_a_drink_going_cold_is_not_news() -> void:
	_start()
	var pot: int = _new("pot")
	_do(&"cook", {"op": "add", "vessel": pot, "item": _new("milk", 200.0)})
	_do(&"cook", {"op": "add", "vessel": pot, "item": _new("choc", 25.0)})
	_do(&"use", {"object": STOVE, "item": pot, "set": 1})
	run(sim, 8.0)
	_do(&"use", {"object": STOVE, "set": 0})
	run(sim, 120.0)
	_do(&"cook", {"op": "pour", "vessel": pot, "into": _new("bowl")})
	same(_told(), ["Hot chocolate"], "once, while hot")


func test_a_second_dish_in_the_same_pot_is_news() -> void:
	for left: float in [0.0, 0.1]:
		_start()
		var pot: int = _rice_on()
		run(sim, 21.0)
		_do(&"cook", {"op": "pour", "vessel": pot, "into": _new("bowl"), "share": 1.0 - left})
		_do(&"cook", {"op": "add", "vessel": pot, "item": _new("rice", 100.0)})
		KitchenRules.add(sim.item(pot).state.vessel, "water", 260.0)
		run(sim, 21.0)
		_do(&"cook", {"op": "pour", "vessel": pot, "into": _new("bowl")})
		same(_told(), ["Plain rice", "Plain rice"], "two pots of rice, %d%% left in the first" % roundi(left * 100.0))


func test_serving_from_a_lit_stove_is_told_once() -> void:
	_start()
	var pot: int = _rice_on(1)
	run(sim, 60.0)
	for n: int in 4:
		_do(&"cook", {"op": "pour", "vessel": pot, "into": _new("bowl"), "share": 0.2})
		run(sim, 1.0)
	same(_told().size(), 1, "one pot, one dish: %s" % [_told()])


func test_warming_food_up_again_is_not_cooking_it() -> void:
	_start()
	var pot: int = _rice_on()
	var bowl: int = _new("bowl")
	run(sim, 21.0)
	_do(&"cook", {"op": "pour", "vessel": pot, "into": bowl})
	_do(&"use", {"object": STOVE, "set": 1})
	_do(&"cook", {"op": "pour", "vessel": bowl, "into": pot})
	KitchenRules.add(sim.item(pot).state.vessel, "water", 10.0)
	run(sim, 3.0)
	_do(&"cook", {"op": "pour", "vessel": pot, "into": bowl})
	same(_told(), ["Plain rice"], "still the same rice")


func test_what_is_added_to_leftovers_is_counted_in_full() -> void:
	var pan: Dictionary = TestKitchen.new([["add", "pan", {"oil": 15}], ["heat", "pan", 2], ["wait", 2], ["add", "pan", {"egg": 50}], ["wait", 3]]).vs.pan
	KitchenRules.remove(pan, 0.8)
	var before: float = FoodJudge.judge(pan).kcal
	KitchenRules.add(pan, "oil", 15.0)
	close(FoodJudge.judge(pan).kcal, before + 135.0, 0.001, "15 ml of oil is 135 kcal")
	check("Greasy." in FoodJudge.judge(pan).why, "and greasy")
	KitchenRules.add(pan, "sugar", 10.0)
	close(FoodJudge.judge(pan).kcal, before + 175.0, 0.001, "10 g of sugar is 40 kcal")
