extends TestTown
## Vessels hold only so much, numbers stay finite, traces are cleaned up, and weight adds up.


func _v(id: int) -> Dictionary:
	return sim.item(id).state.vessel


func test_every_vessel_has_a_size() -> void:
	for k: String in Data.dict("items"):
		if Data.dict("items")[k].get("vessel", false):
			check(KitchenRules.room(KitchenRules.vessel(k)) >= 300.0, k + " holds something")


func test_a_tap_fills_only_to_the_brim() -> void:
	_start()
	var pot: int = _new("pot")
	var bowl: int = _new("bowl")
	var size: float = KitchenRules.room(_v(pot))
	_stand_at(TAP)
	close(_do(&"use", {"object": TAP, "item": pot, "set": 1e308}).data.ml, size, 0.001, "tells how much went in")
	same(sim.submit(1, &"use", {"object": TAP, "item": pot, "set": 1e308}).why, "full", "no more fits")
	close(_v(pot).water, size, 0.001, "full to the brim")
	_do(&"cook", {"op": "pour", "vessel": pot, "into": bowl, "share": 0.5})
	close(_v(pot).water + _v(bowl).water, size, 0.001, "what does not fit stays in the pot")
	close(KitchenRules.room(_v(bowl)), 0.0, 0.001, "the bowl is full")
	same(sim.submit(1, &"cook", {"op": "pour", "vessel": pot, "into": bowl}).why, "full", "pouring into a full bowl")
	same(sim.submit(1, &"cook", {"op": "add", "vessel": bowl, "item": _new("rice", 50.0)}).why, "full", "adding to a full bowl")
	check(is_finite(_food(pot).grams) and is_finite(_food(bowl).water_ml), "numbers stay numbers")


func test_a_big_sack_leaves_what_does_not_fit() -> void:
	_start()
	var plate: int = _new("plate")
	var bowl: int = _new("bowl")
	var sack: int = _new("rice", 50000.0)
	var size: float = KitchenRules.room(_v(plate))
	close(_do(&"cook", {"op": "add", "vessel": plate, "item": sack}).data.grams, size, 0.001, "a plateful")
	close(sim.item(sack).amount, 50000.0 - size, 0.001, "the rest stays in the sack")
	_do(&"cook", {"op": "add", "vessel": bowl, "item": _new("egg", 200.0)})
	var room: float = KitchenRules.room(_v(bowl))
	check(room < size, "the bowl cannot take it all")
	_do(&"cook", {"op": "take", "vessel": plate, "into": bowl, "lot": _v(plate).items[0].id})
	close(KitchenRules.grams(_v(bowl), "rice"), room, 0.001, "only what fits is taken")
	close(KitchenRules.grams(_v(plate), "rice"), size - room, 0.001, "nothing lost")
	same(sim.submit(1, &"cook", {"op": "take", "vessel": plate, "into": bowl, "lot": _v(plate).items[0].id}).why, "full", "taking into a full bowl")


func test_endless_small_shares_stay_finite() -> void:
	var k: TestKitchen = TestKitchen.new([["add", "bowl", {"flour": 100, "salt": 1}]])
	for n: int in 200:
		KitchenRules.give(k.vs.bowl, k.vs.board, k.vs.bowl.items.map(func(i: Dictionary) -> Array: return [i.id, 0.9989]))
		for id: String in ["bowl", "board"]:
			for i: Dictionary in k.vs[id].items:
				check(i.g >= 0.001, "no dust: %s g of %s" % [i.g, i.k])
	close(KitchenRules.grams(k.vs.bowl, "flour") + KitchenRules.grams(k.vs.board, "flour"), 100.0, 0.000001, "all the flour is somewhere")
	KitchenRules.add(k.vs.bowl, "water", 50.0)
	KitchenRules.pour(k.vs.board, k.vs.bowl)
	KitchenRules.stir(k.vs.bowl)
	check(is_finite(KitchenRules.weight(k.vs.bowl)) and is_finite(KitchenRules.avg(k.vs.bowl, "flour", "hyd")), "still a number")


func test_a_trace_is_finished() -> void:
	_start()
	var food: SimSystem = sim.system(&"cooking")
	var plate: int = _new("plate")
	var banana: int = _new("banana", 100.0)
	_do(&"cook", {"op": "add", "vessel": plate, "item": _new("rice", 200.0)})
	_do(&"cook", {"op": "add", "vessel": plate, "item": _new("salt", 2.0)})
	var eaten: float = 0.0
	for n: int in 12:
		eaten += food.call("take_share", sim, sim.item(plate), 0.5).get("grams", 0.0)
	same(_food(plate), {}, "a plate eaten in halves is finished")
	close(eaten, 202.0, 0.000001, "and all of it was eaten")
	for n: int in 12:
		if sim.item(banana):
			food.call("take_share", sim, sim.item(banana), 0.5)
	same(sim.item(banana), null, "so is a banana")
	var pan: int = _new("pan")
	_do(&"cook", {"op": "add", "vessel": pan, "item": _new("oil", 0.8)})
	_do(&"cook", {"op": "pour", "vessel": pan, "into": plate})
	close(_v(plate).oil, 0.8, 0.000001, "a few drops can be poured")
	run(sim, 1.0)
	same(_v(plate).oil, 0.0, "or dry up on a cold plate")


func test_only_steam_takes_weight_away() -> void:
	var ev: Dictionary = Ingredients.all.evaporate
	for r: Array in [
		["pot", {"lentils": 100, "water": 400, "onion": 60, "tomato": 60, "salt": 3}],
		["pot", {"rice": 100, "water": 300, "milk": 100, "chicken": 100, "oil": 10}],
		["pan", {"flour": 100, "water": 200, "egg": 50, "banana": 50, "sugar": 10}],
		["steam", {"lentils": 50, "water": 100, "fish": 100, "coconut": 40}],
	]:
		var v: Dictionary = TestKitchen.new([["add", r[0], r[1]], ["stir", r[0]], ["heat", r[0], 2]]).vs[r[0]]
		var worst: float = 0.0
		for n: int in 350:
			var before: float = KitchenRules.weight(v)
			var water: float = v.water
			KitchenRules.step(v, 0.1)
			var ml: float = 0.0
			if r[0] != "steam" and v.T > ev.from_c:
				ml = (ev.boil[2] if v.T > ev.boil_c else ev.hot if v.T > ev.hot_c else ev.warm) * 0.1 * (ev.pan if r[0] == "pan" else 1.0)
			worst = maxf(worst, absf(before - minf(ml, water) - KitchenRules.weight(v)))
		close(worst, 0.0, 0.000001, "%s with %s" % [r[0], r[1].keys()])


func test_a_reused_pan_fries_like_a_clean_one() -> void:
	var clean: Dictionary = KitchenRules.vessel("pan")
	var used: Dictionary = KitchenRules.vessel("pan")
	KitchenRules.add(used, "onion", 50.0)
	KitchenRules.advance(used, 500.0)
	KitchenRules.stir(used)
	KitchenRules.pour(used, KitchenRules.vessel("bowl"))
	for v: Dictionary in [clean, used]:
		KitchenRules.add(v, "oil", 15.0)
		KitchenRules.add(v, "egg", 50.0)
		v.heat = 2
		KitchenRules.advance(v, 6.0)
	check(clean.items[0].brown > 0.1, "it browns")
	close(used.items[0].brown, clean.items[0].brown, 0.000001, "just as brown")


func test_every_fact_is_right() -> void:
	_start()
	var bowl: int = _new("bowl")
	for part: Array in [["chicken", 100.0], ["salt", 4.0], ["chilli", 2.0], ["green_chilli", 10.0], ["egg", 50.0], ["oil", 10.0]]:
		_do(&"cook", {"op": "add", "vessel": bowl, "item": _new(part[0], part[1])})
	KitchenRules.add(_v(bowl), "water", 124.0)
	for i: Dictionary in _v(bowl).items:
		i.cook = {"chicken": 0.5, "egg": 1.2}.get(i.k, 0.0)
	_v(bowl).T = 50.0
	var f: Dictionary = _food(bowl)
	close(f.grams, 300.0, 0.001, "grams")
	close(f.kcal, 170.0 + 4.0 + 75.0 + 90.0, 0.001, "kcal")
	close(f.water_ml, 124.0 + 70.0 + 0.16 + 8.8 + 37.5, 0.001, "water_ml")
	close(f.salt, 400.0 / 300.0, 0.001, "salt")
	close(f.spice, 400.0 / 300.0, 0.001, "spice")
	same(f.raw, {"chicken": 0.5, "egg": 1.0}, "raw")
	same(f.temp_c, 50.0, "temp_c")
	same(f.kinds, ["chicken", "salt", "chilli", "green_chilli", "egg", "oil", "water"] as Array[String], "kinds")
	same(f.safe, 35.0, "safe: 30 off for being half cooked, 35 for chicken at all")
	check(f.name != "" and f.taste < 60.0 and f.gentle < 20.0, "name, taste and gentle: %s" % f)
	same(f.keys().size(), 12, "twelve facts")
	close(_food(_new("banana", 200.0)).water_ml, 150.0, 0.001, "water in a banana")
	var pot: int = _rice_on()
	run(sim, 21.0)
	close(_food(pot).water_ml, _food(pot).grams - 100.0 - 3.0 + 12.0, 0.001, "water soaked up by rice")


func test_a_neighbour_taking_food_is_a_thief() -> void:
	for op: String in ["add", "take", "pour"]:
		for family: bool in [true, false]:
			_start()
			var mine: int = _new("bowl")
			var owned: Person = null
			for p: Person in sim.living():
				if p != me and (p.home == me.home) == family:
					owned = p
			var from: int = sim.make_item("rice" if op == "add" else "plate", 50.0 if op == "add" else 1.0, Sim.at_place(me.place, me.pos), owned.key()).id
			var watcher: Person = sim.person(3)
			watcher.pos = me.pos
			watcher.place = me.place
			var args: Dictionary = {"op": op, "vessel": mine, "item": from}
			if op != "add":
				KitchenRules.add(_v(from), "rice", 50.0)
				args = {"op": op, "vessel": from, "into": mine, "share": 0.5}
				if op == "take":
					args["lot"] = _v(from).items[0].id
			_do(&"cook", args)
			var seen: Array = heard.filter(func(e: Dictionary) -> bool: return e.type == &"theft")
			same(seen.size(), 0 if family else 1, "%s from %s" % [op, owned.name])
			if not family and not seen.is_empty():
				check(seen[0].data.item == from and seen[0].data.owner == owned.key() and 3 in seen[0].data.seen_by, "who took what: %s" % seen[0].data)


func test_serving_a_shop_its_own_food_is_not_theft() -> void:
	_start()
	var at: Dictionary = Sim.at_place(me.place, me.pos)
	var pot: int = sim.make_item("pot", 1.0, at, "shop:tea_stall").id
	var bowl: int = sim.make_item("bowl", 1.0, at, "shop:tea_stall").id
	sim.person(3).pos = me.pos
	sim.person(3).place = me.place
	KitchenRules.add(_v(pot), "milk", 100.0)
	_do(&"cook", {"op": "pour", "vessel": pot, "into": bowl})
	check(not heard.any(func(e: Dictionary) -> bool: return e.type == &"theft"), "nothing left the shop")


func test_a_refused_stove_stays_as_it_was() -> void:
	_start()
	var pot: int = _rice_on()
	sim.move_item(sim.item(pot), Sim.in_hands(me))  # lifted, and nobody told the stove yet
	var before: PackedByteArray = var_to_bytes(sim.to_dict())
	same(sim.submit(1, &"use", {"object": STOVE, "item": 99999}).why, "cannot", "no such thing")
	check(var_to_bytes(sim.to_dict()) == before, "nothing changed")


func test_a_took_event_frees_the_stove_at_once() -> void:
	_start()
	var pot: int = _rice_on()
	run(sim, 21.0)
	var other: Sim = Sim.new()
	other.from_dict(bytes_to_var(var_to_bytes(sim.to_dict())))  # and also right after loading
	for s: Sim in [sim, other]:
		s.move_item(s.item(pot), Sim.in_hands(s.person(1)))
		s.emit_event(&"took", 1, {"item": pot, "kind": "pot", "amount": 1.0, "to": "hands"})
		same(s.fixture_state[STOVE], {"heat": 2}, "nothing on the stove")
		same(s.item(pot).state.vessel.heat, 0, "no heat under the pot")
