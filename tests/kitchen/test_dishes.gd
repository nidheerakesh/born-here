extends HandsCase
## Whole dishes made by hand, food that is left alone, and the words on the screen.


## Lifts the pot, fills it at the tap and puts it on the stove.
func _pot_with_water(ml: float) -> int:
	var pot: int = _shelf_item("pot")
	check(bench.grab({"on": "thing", "item": pot}), "lift the pot: %s" % [said])
	bench.walk(bench.plan.along(bench.plan.spout) - 0.3)
	run(sim, 1.0)
	bench.turn_tap()
	for n: int in 2000:
		if float(sim.item(pot).state.vessel.water) >= ml:
			break
		bench.run_tap(pot, 0.05)
	bench.turn_tap()
	bench.walk(0.62)
	run(sim, 1.0)
	check(bench.release({"on": "stove"}), "pot on the stove: %s" % [said])
	return pot


func _rice(ml: float, grams: float, minutes: float, stirred: bool) -> String:
	_kitchen(3)
	var pot: int = _pot_with_water(ml)
	_pour_in(_shelf_item("rice"), pot, grams)
	bench.turn_knob(3)
	check(not stirred or bench.grab({"on": "thing", "item": _shelf_item("spoon")}), "take the spoon")
	var left: float = minutes
	while left > 0.0:
		run(sim, 1.0)
		left -= 1.0
		bench.sync()
		if float(sim.item(pot).state.vessel.T) > 98.0:
			bench.turn_knob(1)
		if stirred:
			bench.stir(pot, 0.5, 1.0)
	_weighs("rice in %d ml" % int(ml))
	return _food(pot).name


func test_much_water_gives_porridge_and_little_gives_rice() -> void:
	var much: String = _rice(1000.0, 90.0, 26.0, true)
	check(much.contains("porridge"), "a lot of water, stirred: " + much)
	var little: String = _rice(300.0, 150.0, 22.0, false)
	check(little.contains("rice") and not little.contains("porridge") and not little.contains("soak"), "little water, left alone: " + little)


func test_rice_burns_while_nobody_looks() -> void:
	_kitchen(4)
	var pot: int = _pot_with_water(250.0)
	_pour_in(_shelf_item("rice"), pot, 120.0)
	bench.turn_knob(3)
	bench.let_go()
	var seen: FoodPieces = bench.food[pot]
	me.place = "market"
	me.pos = sim.map.centre("market")
	run(sim, 70.0)
	same(sim.item(pot).state.vessel.items.size(), 1, "the rice is still in the pot")
	_hands()
	var now: FoodPieces = bench.food[pot]
	check(now != seen, "looked at anew")
	check(float(now.mix.bed_brown) > 1.0, "black in the pot when back: %s" % now.mix.bed_brown)
	check(now.pieces.all(func(p: FoodPieces.Piece) -> bool: return p.brown > 1.0), "every grain is black")
	check(String(_food(pot).name).to_lower().contains("burnt") or String(_food(pot).name).to_lower().contains("charcoal"), "it says so: " + String(_food(pot).name))
	_weighs("burnt rice")


## Nothing on the screen may say what to do. All the words come from data/kitchen.json or stand in the scripts here.
func test_no_advice_anywhere() -> void:
	var words: Array[String] = []
	var k: Dictionary = Data.dict("kitchen")
	for table: String in ["told", "names"]:
		for w: Variant in (k[table] as Dictionary).values():
			words.append(String(w))
	var quoted: RegEx = RegEx.create_from_string("\"([^\"]*)\"")
	for file: String in DirAccess.get_files_at("res://game/kitchen"):
		if not file.ends_with(".gd") or file in ["kitchen_shots.gd", "try.gd"]:
			continue
		for line: String in FileAccess.get_file_as_string("res://game/kitchen/" + file).split("\n"):
			for m: RegExMatch in quoted.search_all(line.get_slice("##", 0)):
				if m.get_string(1).contains(" "):
					words.append(m.get_string(1))
	check(words.size() > 20, "found the words: %d" % words.size())
	var advice: RegEx = RegEx.create_from_string("(?i)\\b(should|must|try|tip|hint|recipe|add|next|ready|enough|until|minutes?|wait|remember|careful|better|best|need|now you|you can|press|click|drag|cook|stir|chop|pour)\\b")
	for w: String in words:
		check(advice.search(w) == null, "sounds like advice: " + w)
	same(k.told.has("else"), true, "every refusal has words")
