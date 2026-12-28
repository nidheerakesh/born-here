extends TestTown
## Food as it comes from the shops: ready to eat, and food that has gone off.

const READY: Dictionary = {"kcal_per_g": 3.0, "water_per_g": 0.3, "taste": 78.0, "gentle": 30.0, "safe": 92.0, "spice": 0.5, "salt": 1.0}


func _with(kind: String, amount: float, fresh: float, spoiled: bool = false) -> int:
	var id: int = _new(kind, amount)
	sim.item(id).state["fresh"] = fresh
	if spoiled:
		sim.item(id).state["spoiled"] = true
	return id


func test_ready_made_food() -> void:
	_start()
	Data.dict("items")["test_samosa"] = {"name": "Samosa", "unit": "g", "ready": READY}
	Data.dict("items")["test_tea_cup"] = {"name": "Glass of tea", "unit": "ml", "ready": READY.merged({"kcal_per_g": 0.45, "water_per_g": 0.92}, true)}
	var one: int = _new("test_samosa", 60.0)
	same(_food(one), {"name": "Samosa", "grams": 60.0, "kcal": 180.0, "water_ml": 18.0, "taste": 78.0, "gentle": 30.0, "safe": 92.0, "spice": 0.5, "salt": 1.0, "temp_c": 28.0, "kinds": ["test_samosa"] as Array[String], "raw": {}}, "samosa")
	var bite: Dictionary = sim.system(&"cooking").call("take_share", sim, sim.item(one), 0.25)
	close(bite.kcal, 45.0, 0.0001, "a bite")
	close(sim.item(one).amount, 45.0, 0.0001, "the rest")
	sim.system(&"cooking").call("take_share", sim, sim.item(one), 1.0)
	same(sim.item(one), null, "eaten")
	close(_food(_new("test_tea_cup", 150.0)).water_ml, 138.0, 0.0001, "tea is mostly water")
	var off: Dictionary = _food(_with("test_samosa", 60.0, 0.0, true))
	check(off.safe < 50.0 and off.taste < 45.0, "a samosa gone off: %s" % off)
	check(_food(_with("test_samosa", 60.0, 0.9)).taste == 78.0, "a day in the shop does no harm")
	Data.dict("items").erase("test_samosa")
	Data.dict("items").erase("test_tea_cup")


func test_spoiled_food_is_bad_raw() -> void:
	_start()
	for k: String in ["banana", "tomato", "fish", "milk"]:
		var good: Dictionary = _food(_new(k, 100.0))
		var old: Dictionary = _food(_with(k, 100.0, 0.1))
		var off: Dictionary = _food(_with(k, 100.0, 0.0, true))
		check(old.taste <= good.taste and old.safe < good.safe, "%s getting old: %d/%d to %d/%d" % [k, good.taste, good.safe, old.taste, old.safe])
		check(off.safe <= maxf(good.safe - 40.0, 0.0) and off.taste <= maxf(good.taste - 25.0, 0.0), "%s gone off: %d/%d to %d/%d" % [k, good.taste, good.safe, off.taste, off.safe])


func test_cooking_old_fish_does_not_make_it_fresh() -> void:
	for kind: String in ["fish", "milk"]:
		var got: Array = []
		for spoiled: bool in [false, true]:
			_start()
			var pot: int = _new("pot")
			var bowl: int = _new("bowl")
			KitchenRules.add(sim.item(pot).state.vessel, "water", 100.0)
			_do(&"cook", {"op": "add", "vessel": pot, "item": _with(kind, 150.0, 0.0 if spoiled else 1.0, spoiled)})
			_do(&"cook", {"op": "add", "vessel": pot, "item": _new("salt", 2.0)})
			_do(&"use", {"object": STOVE, "item": pot, "set": 2})
			run(sim, 14.0)
			_do(&"cook", {"op": "pour", "vessel": pot, "into": bowl, "share": 0.5})
			got.append([_food(pot), _food(bowl)])
		for n: int in 2:
			check(got[1][n].safe <= got[0][n].safe - 40.0 and got[1][n].taste <= got[0][n].taste - 25.0, "%s: %d/%d to %d/%d" % [kind, got[0][n].taste, got[0][n].safe, got[1][n].taste, got[1][n].safe])
			same(got[1][n].name, got[0][n].name, "it is still the same dish")


func test_a_little_that_is_off_spoils_the_pot() -> void:
	_start()
	var pot: int = _new("pot")
	_do(&"cook", {"op": "add", "vessel": pot, "item": _new("fish", 200.0)})
	_do(&"cook", {"op": "add", "vessel": pot, "item": _with("fish", 100.0, 0.0, true)})
	var f: Dictionary = _food(pot)
	for i: Dictionary in sim.item(pot).state.vessel.items:
		i.cook = 1.0
	check(_food(pot).safe < 60.0, "a third is off: safe %d, %s" % [_food(pot).safe, f.name])
	check("Something in it has gone off." in FoodJudge.judge(sim.item(pot).state.vessel).why, "and you can taste it")
