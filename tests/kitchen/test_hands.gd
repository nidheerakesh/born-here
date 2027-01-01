extends HandsCase
## The hands alone: every movement is one request, and what is seen is what the rules have.


func test_two_eggs_and_only_one_on_the_plate() -> void:
	_kitchen()
	var pan: int = _pan_on()
	var plate: int = _shelf_item("plate")
	check(_carry(plate, {"on": "counter", "at": bench.plan.spot(0.8)}), "plate on the counter")
	bench.turn_knob(2)
	_pour_in(_has("oil", 100.0), pan, 10.0)
	var eggs: int = _has("egg", 300.0)
	for n: int in 2:
		check(_carry(eggs, _to(pan, Vector3(0.05 * (n * 2 - 1), 0.05, 0))), "egg %d in the pan" % n)
	same(sim.item(eggs).amount, 200.0, "two eggs less in the bag")
	same(bench.food[pan].count("fried"), 2, "two eggs to be seen in the pan")
	for n: int in 25:
		run(sim, 0.4)
		bench.sync()
	_weighs("after frying")
	check(bench.food[pan].pieces[0].cook > 0.9, "they are done: %s" % bench.food[pan].pieces[0].cook)
	check(bench.grab(_piece(pan, 1)), "grab one egg")
	same(bench.food[pan].count("fried"), 2, "a lifted egg is still the pan's")
	check(bench.release(_to(plate)), "egg on the plate")
	same([bench.food[pan].count("fried"), bench.food[plate].count("fried")], [1, 1], "one here and one there")
	close(KitchenRules.grams(sim.item(plate).state.vessel, "egg"), 50.0, 0.001, "one egg on the plate")
	close(KitchenRules.grams(sim.item(pan).state.vessel, "egg"), 50.0, 0.001, "one egg in the pan")
	_weighs("after moving one")
	same(_food(plate).name, "Fried egg", "its name")


func test_a_refused_movement_springs_back() -> void:
	_kitchen()
	var pan: int = _pan_on()
	var eggs: int = _has("egg", 50.0)
	_carry(eggs, _to(pan))
	var was: Vector3 = bench.food[pan].pieces[0].at
	check(bench.grab(_piece(pan)), "grab the egg")
	check(not bench.release({"on": "counter", "at": bench.plan.spot(0.8)}), "a bare worktop does not hold an egg")
	same(said, ["Nothing there to hold it"], "a fact is told")
	same(bench.food[pan].pieces.size(), 1, "the egg is still in the pan")
	same(bench.food[pan].pieces[0].at, was, "where it was")
	var pot: int = _shelf_item("pot")
	check(not _carry(pot, {"on": "stove"}), "the flame is taken")
	same(sim.item(pot).where.in, "item", "the pot is on the shelf again")
	check(bench.held.is_empty(), "the hand is empty")
	var board: int = _shelf_item("board")
	check(not _carry(board, {"on": "stove"}), "a board does not go on the flame")
	same(sim.item(board).where.in, "item", "the board too")


func test_full_vessels_and_heavy_hands() -> void:
	_kitchen()
	var bowl: int = _shelf_item("bowl")
	_carry(bowl, {"on": "counter", "at": bench.plan.spot(0.8)})
	_pour_in(_has("milk", 2000.0), bowl, 1000.0)
	check("No room for more" in said, "told once that it is full: %s" % [said])
	check(said.count("No room for more") <= 2, "and not again and again: %s" % [said])
	_weighs("a full bowl")
	check(KitchenRules.mass(sim.item(bowl).state.vessel) <= 600.01, "no more than fits")


func test_closing_in_the_middle_of_a_grab_loses_nothing() -> void:
	_kitchen()
	var pan: int = _pan_on()
	var eggs: int = _has("egg", 100.0)
	_carry(eggs, _to(pan))
	check(bench.grab(_piece(pan)), "an egg in the hand")
	bench.let_go()
	close(KitchenRules.grams(sim.item(pan).state.vessel, "egg"), 50.0, 0.001, "still in the pan")
	check(not bench.food[pan].pieces[0].held, "lying down again")
	check(bench.grab({"on": "thing", "item": eggs}), "the other egg")
	bench.let_go()
	var left: float = 0.0
	for i: Item in sim.carried(1):
		left += i.amount if i.kind == "egg" else 0.0
	close(left, 50.0, 0.001, "back in the bag")
	check(bench.grab({"on": "vessel", "item": pan}), "the pan itself")
	bench.let_go()
	same(sim.fixture_state[STOVE].get("vessel", 0), pan, "the pan is on the stove again")
	close(KitchenRules.grams(sim.item(pan).state.vessel, "egg"), 50.0, 0.001, "with its egg")
	var rice: int = _shelf_item("rice")
	check(bench.grab({"on": "thing", "item": rice}), "the rice")
	bench.let_go()
	same(sim.item(rice).where.in, "item", "the rice is on the shelf")
	same(sim.carried(1, "hands").size(), 0, "nothing sticks to the hands")


func test_cutting_goes_where_the_knife_goes() -> void:
	_kitchen()
	var board: int = _shelf_item("board")
	_carry(board, {"on": "counter", "at": bench.plan.spot(0.9)})
	_carry(_has("onion", 60.0), _to(board, Vector3(-0.05, 0.05, 0)))
	_carry(_has("potato", 80.0), _to(board, Vector3(0.05, 0.05, 0)))
	var first: Dictionary = _piece(board, 0)
	same(first.piece.kind, "onion", "the onion lies first")
	check(bench.chop(_piece(board, 0)), "the first cut")
	var onion: Callable = func(size: float) -> Array: return bench.food[board].pieces.filter(func(p: FoodPieces.Piece) -> bool: return p.kind == "onion" and p.size == size)
	same([onion.call(1.0).size(), onion.call(0.5).size()], [0, 2], "two halves")
	_weighs("halved")
	var half: FoodPieces.Piece = onion.call(0.5)[0]
	var other: FoodPieces.Piece = onion.call(0.5)[1]
	check(bench.chop({"on": "piece", "item": board, "piece": half, "local": half.at}), "one half again")
	same([onion.call(0.5), onion.call(0.25).size()], [[other], 3], "the other half is as it was, and lies where it lay")
	_weighs("one half in slices")
	check(bench.chop({"on": "piece", "item": board, "piece": other, "local": other.at}), "the other half")
	same([onion.call(0.5).size(), onion.call(0.25).size()], [0, 6], "six slices")
	_weighs("all in slices")
	for n: int in 30:
		var left: Array = onion.call(0.25)
		if left.is_empty():
			break
		check(bench.chop({"on": "piece", "item": board, "piece": left[0], "local": left[0].at}), "slice %d" % n)
		_weighs("slice %d" % n)
	same(onion.call(0.25).size(), 0, "all of it small")
	var bit: FoodPieces.Piece = onion.call(0.1)[0]
	check(not bench.chop({"on": "piece", "item": board, "piece": bit, "local": bit.at}), "and no smaller")
	same(sim.item(board).state.vessel.items.filter(func(l: Dictionary) -> bool: return l.k == "potato")[0].size, 1.0, "the potato is whole")


func test_a_knife_needs_a_board() -> void:
	_kitchen()
	var onion: int = _has("onion", 60.0)
	_carry(onion, {"on": "counter", "at": bench.plan.spot(0.5)})
	check(bench.grab({"on": "thing", "item": _shelf_item("knife")}), "the knife")
	check(bench.uses({"on": "thing", "item": onion}), "it is tried on the onion and not laid down")
	check(not bench.chop({"on": "thing", "item": onion}), "but does not cut it")
	same(said, ["No board under it"], "and says why")


func test_a_bag_over_a_pot_is_not_laid_down_beside_it() -> void:
	_kitchen()
	var pot: int = _shelf_item("pot")
	_carry(pot, {"on": "stove"})
	var rice: int = _shelf_item("rice")
	check(not _carry(rice, _to(pot)), "letting go over the pot")
	same(bench.held.get("item", 0), rice, "the rice is still in the hand")
	check(bench.release({"on": "counter", "at": bench.plan.spot(0.5)}), "put down elsewhere")


func test_everything_from_the_bag_has_its_own_spot() -> void:
	_kitchen()
	_carry(_shelf_item("pan"), {"on": "counter", "at": bench.plan.spot(1.0)})
	for kind: String in ["onion", "egg", "potato", "oil", "tomato", "fish", "milk", "flour"]:
		_has(kind, 180.0)
	_hands()
	var seen: Dictionary = {}
	for id: int in bench.spots:
		if sim.item(id).where.in == "person" or sim.item(id).where.in == "place":
			for other: int in seen:
				check((seen[other] as Vector3).distance_to(bench.spots[id]) > 0.12, "%s and %s lie apart" % [sim.item(other).kind, sim.item(id).kind])
			seen[id] = bench.spots[id]
	check(seen.size() >= 9, "nine things: %d" % seen.size())
	var was: Vector3 = bench.spots.values().back()
	me.pos += Vector3(1.0, 0, 0)
	bench.sync()
	same(bench.spots.values().back(), was, "and they do not walk along with the person")


func test_water_from_the_tap_and_pouring() -> void:
	_kitchen()
	var pot: int = _shelf_item("pot")
	check(bench.grab({"on": "vessel", "item": pot}), "the pot")
	me.pos = sim.map.fixtures[TAP].pos + Vector3(0, 0, 0.4)
	bench.turn_tap()
	for n: int in 10:
		bench.run_tap(pot, 0.16)
	bench.turn_tap()
	var ml: float = sim.item(pot).state.vessel.water
	close(ml, 208.0, 1.0, "ten sips of the tap")
	me.pos = sim.map.fixtures[STOVE].pos + Vector3(0.62, 0, 0.5)
	bench.sync()
	var bowl: int = _shelf_item("bowl")
	for n: int in 60:
		bench.tilt(60.0, _to(bowl), 0.16)
	close(sim.item(bowl).state.vessel.water, ml, 0.01, "all of it in the bowl")
	_weighs("poured")
	check(bench.release({"on": "stove"}), "the pot on the stove")
	check(bench.grab({"on": "vessel", "item": bowl}), "the bowl")
	me.needs.thirst = 40.0
	for n: int in 3:
		bench.tilt(60.0, {"on": "mouth"}, 0.16)
	check(sim.item(bowl).state.vessel.water < ml - 20.0, "drunk from the bowl")
	check(me.needs.thirst > 40.0, "less thirsty")
	_weighs("after a sip")
