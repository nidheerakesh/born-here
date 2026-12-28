extends TestCase
## Cooking through the simulation: verbs, stoves, reach, saving and the clock.

const STOVE: String = "home/stove"
const TAP: String = "home/tap"

var sim: Sim
var me: Person
var heard: Array[Dictionary] = []


func _start(seed_value: int = 5) -> void:
	for k: String in Ingredients.kinds:
		if not Data.dict("items").has(k):  # until the economy's list has every ingredient
			Data.dict("items")[k] = {"name": Ingredients.kinds[k].n, "unit": "ml" if k in ["oil", "milk"] else "g"}
	sim = Sim.new_game(seed_value)
	me = sim.person(1)
	_stand_at(STOVE)
	heard = []
	sim.event.connect(func(e: Dictionary) -> void: heard.append(e))


func _stand_at(fixture: String) -> void:
	me.path.clear()
	me.pos = sim.map.fixtures[fixture].pos
	me.place = sim.map.fixtures[fixture].place


func _new(kind: String, amount: float = 1.0) -> int:
	return sim.make_item(kind, amount, Sim.in_bag(me), me.key()).id


func _do(verb: StringName, args: Dictionary) -> Dictionary:
	var r: Dictionary = sim.submit(1, verb, args)
	check(r.ok, "%s %s failed: %s" % [verb, args, r.why])
	return r


func _food(id: int) -> Dictionary:
	return sim.system(&"cooking").call("facts", sim, sim.item(id))


func _told() -> Array:
	return heard.filter(func(e: Dictionary) -> bool: return e.type == &"cooked").map(func(e: Dictionary) -> String: return e.data.name)


## Rice, salt and water in a pot on the lit stove.
func _rice_on(heat: int = 2) -> int:
	var pot: int = _new("pot")
	_stand_at(TAP)
	_do(&"use", {"object": TAP, "item": pot, "set": 260})
	_stand_at(STOVE)
	_do(&"cook", {"op": "add", "vessel": pot, "item": _new("rice", 100.0)})
	_do(&"cook", {"op": "add", "vessel": pot, "item": _new("salt", 40.0), "amount": 3.0})
	_do(&"use", {"object": STOVE, "item": pot, "set": heat})
	return pot


func test_a_whole_meal() -> void:
	_start()
	var rice: int = _new("rice", 150.0)
	var pot: int = _new("pot")
	var bowl: int = _new("bowl")
	_stand_at(TAP)
	_do(&"use", {"object": TAP, "item": pot, "set": 260})
	_stand_at(STOVE)
	_do(&"use", {"object": STOVE, "set": 2})
	_do(&"use", {"object": STOVE, "item": pot})
	same(sim.fixture_state[STOVE], {"heat": 2, "vessel": pot}, "the stove is lit with the pot on it")
	var added: Dictionary = _do(&"cook", {"op": "add", "vessel": pot, "item": rice, "amount": 100.0})
	check(added.data.lot > 0, "tells which lot")
	close(sim.item(rice).amount, 50.0, 0.0001, "rice left in the bag")
	_do(&"cook", {"op": "add", "vessel": pot, "item": _new("salt", 3.0)})
	run(sim, 21.0)
	_do(&"cook", {"op": "pour", "vessel": pot, "into": bowl, "share": 0.5})
	same(_told(), ["Plain rice"], "one dish announced when served")
	var all: Dictionary = _food(bowl)
	same(all.name, "Plain rice", "name")
	check(all.taste > 70.0 and all.safe == 100.0 and all.temp_c > 60.0, "good and hot: %s" % all)
	close(all.kcal, 180.0, 0.01, "half the energy of 100 g of rice")
	same(all.kinds.slice(0, 2), ["rice", "salt"], "kinds")
	var eaten: Dictionary = sim.system(&"cooking").call("take_share", sim, sim.item(bowl), 0.25)
	close(eaten.kcal, 45.0, 0.01, "a quarter eaten")
	close(_food(bowl).grams, all.grams * 0.75, 0.001, "three quarters left")
	same(_food(bowl).name, "Plain rice", "still rice")
	sim.system(&"cooking").call("take_share", sim, sim.item(bowl), 1.0)
	same(_food(bowl), {}, "all gone")
	check(sim.item(bowl) != null, "the bowl stays")
	_do(&"use", {"object": STOVE, "set": 0})
	same(_told().size(), 1, "not announced twice")


func test_a_plate_of_rice_and_curry_is_two_dishes() -> void:
	_start()
	var plate: int = _new("plate")
	var pot: int = _rice_on()
	run(sim, 21.0)
	_do(&"cook", {"op": "pour", "vessel": pot, "into": plate})
	for k: String in ["onion", "tomato", "fish", "oil", "chilli", "salt"]:
		_do(&"cook", {"op": "add", "vessel": pot, "item": _new(k, {"onion": 60.0, "tomato": 70.0, "fish": 150.0, "oil": 15.0}.get(k, 2.0))})
	KitchenRules.add(sim.item(pot).state.vessel, "water", 150.0)
	run(sim, 20.0)
	_do(&"cook", {"op": "pour", "vessel": pot, "into": plate, "share": 0.5})
	same(_food(plate).name, "Plain rice and fish curry", "both names")
	_do(&"cook", {"op": "pour", "vessel": pot, "into": plate, "share": 0.5})
	same(_food(plate).name, "Plain rice and fish curry", "a second ladle changes nothing")
	check(_food(plate).taste > 75.0, "a proper meal: %s" % _food(plate))
	sim.system(&"cooking").call("take_share", sim, sim.item(plate), 0.9)
	same(_food(plate).name, "Plain rice and fish curry", "to the last bite")
	_do(&"cook", {"op": "add", "vessel": plate, "item": _new("banana", 100.0)})
	check(not _food(plate).name.begins_with("Plain rice and"), "until something else goes in")


func test_raw_food_can_be_eaten_as_it_is() -> void:
	_start()
	var food: SimSystem = sim.system(&"cooking")
	var banana: Dictionary = _food(_new("banana", 100.0))
	check(banana.name == "Banana" and banana.safe == 100.0 and banana.taste > 60.0 and banana.kcal == 90.0, "banana %s" % banana)
	var egg: int = _new("egg", 50.0)
	check(_food(egg).safe < 60.0 and _food(egg).raw == {"egg": 0.0}, "raw egg %s" % _food(egg))
	check(_food(_new("chicken", 100.0)).safe < 10.0, "raw chicken")
	food.call("take_share", sim, sim.item(egg), 0.5)
	close(sim.item(egg).amount, 25.0, 0.0001, "half an egg left")
	food.call("take_share", sim, sim.item(egg), 1.0)
	same(sim.item(egg), null, "egg gone")
	for k: String in Ingredients.kinds:
		var f: Dictionary = _food(_new(k, 100.0))
		check(not f.is_empty() and f.name != "" and f.kinds[0] == k, "%s: %s" % [k, f])
	same(_food(_new("pot")), {}, "an empty pot is not food")
	same(_food(_new("shelf")), {}, "a shelf is not food")
	same(food.call("take_share", sim, sim.item(_new("shelf")), 1.0), {}, "nobody eats a shelf")


func test_every_way_to_fail_changes_nothing() -> void:
	_start()
	var pot: int = _rice_on()
	var bowl: int = _new("bowl")
	var pan: int = _new("pan")
	var onion: int = _new("onion", 60.0)
	var far: int = sim.make_item("bowl", 1.0, Sim.at_place("market", sim.map.centre("market"))).id
	var far_egg: int = sim.make_item("egg", 50.0, Sim.at_place("market", sim.map.centre("market"))).id
	var hers: int = sim.make_item("bowl", 1.0, Sim.in_hands(sim.person(2))).id
	var lot: int = sim.item(pot).state.vessel.items[0].id
	var before: PackedByteArray = var_to_bytes(sim.to_dict())
	var cases: Array = [
		["cook", {"op": "fry", "vessel": pot}, "bad_op"],
		["cook", {"op": "stir", "vessel": onion}, "not_a_vessel"],
		["cook", {"op": "stir", "vessel": 99999}, "not_a_vessel"],
		["cook", {"op": "stir", "vessel": far}, "too_far"],
		["cook", {"op": "stir", "vessel": hers}, "too_far"],
		["cook", {"op": "stir", "vessel": bowl}, "nothing_there"],
		["cook", {"op": "cut", "vessel": bowl}, "nothing_there"],
		["cook", {"op": "crack", "vessel": bowl}, "nothing_there"],
		["cook", {"op": "flatten", "vessel": bowl}, "nothing_there"],
		["cook", {"op": "cut", "vessel": pot, "lot": 999}, "nothing_there"],
		["cook", {"op": "add", "vessel": bowl}, "nothing_there"],
		["cook", {"op": "add", "vessel": bowl, "item": 99999}, "nothing_there"],
		["cook", {"op": "add", "vessel": bowl, "item": far_egg}, "too_far"],
		["cook", {"op": "add", "vessel": bowl, "item": pan}, "cannot"],
		["cook", {"op": "add", "vessel": bowl, "item": onion, "amount": 0}, "bad_args"],
		["cook", {"op": "add", "vessel": bowl, "item": onion, "amount": -5.0}, "bad_args"],
		["cook", {"op": "add", "vessel": bowl, "item": onion, "amount": NAN}, "bad_args"],
		["cook", {"op": "add", "vessel": far, "item": onion}, "too_far"],
		["cook", {"op": "take", "vessel": pot, "into": bowl}, "nothing_there"],
		["cook", {"op": "take", "vessel": pot, "into": bowl, "lot": 999}, "nothing_there"],
		["cook", {"op": "take", "vessel": pot, "lot": lot}, "not_a_vessel"],
		["cook", {"op": "take", "vessel": pot, "into": far, "lot": lot}, "too_far"],
		["cook", {"op": "take", "vessel": pot, "into": bowl, "lot": lot, "share": 0}, "bad_args"],
		["cook", {"op": "pour", "vessel": pot, "into": onion}, "not_a_vessel"],
		["cook", {"op": "pour", "vessel": pot, "into": far}, "too_far"],
		["cook", {"op": "pour", "vessel": pot, "into": pot}, "cannot"],
		["cook", {"op": "pour", "vessel": bowl, "into": pot}, "nothing_there"],
		["use", {"object": STOVE, "item": bowl}, "cannot"],
		["use", {"object": STOVE, "item": onion}, "cannot"],
		["use", {"object": STOVE, "item": 99999}, "cannot"],
		["use", {"object": STOVE, "item": pan}, "in_use"],
		["use", {"object": "house_1/stove", "set": 2}, "too_far"],
		["use", {"object": "house_1/tap", "item": bowl}, "too_far"],
		["use", {"object": "nowhere/stove"}, "cannot"],
	]
	for c: Array in cases:
		same(sim.submit(1, StringName(c[0]), c[1]).why, c[2], "%s %s" % [c[0], c[1]])
	check(var_to_bytes(sim.to_dict()) == before, "the world is as it was")
	_stand_at(TAP)
	same(sim.submit(1, &"use", {"object": TAP, "item": onion}).why, "cannot", "an onion holds no water")
	same(sim.submit(1, &"use", {"object": TAP, "item": bowl, "set": -5}).why, "cannot", "no negative water")
	same(sim.submit(1, &"use", {"object": TAP, "item": far}).why, "too_far", "the bowl is far away")
	same(sim.system(&"cooking").apply(sim, me, &"use", {"object": TAP}).why, "not_mine", "washing belongs to the body")
	same(sim.system(&"cooking").apply(sim, me, &"use", {"object": "clinic/bed_1"}).why, "not_mine", "beds are not mine")


func test_rice_left_on_high_burns_with_nobody_there() -> void:
	_start()
	sim.tick_min = 1.0
	var pot: int = _rice_on(3)
	me.pos = sim.map.centre("market")
	me.place = "market"
	run(sim, 90.0)
	check(_food(pot).name.begins_with("Charcoal"), _food(pot).name)
	check(_food(pot).taste < 20.0 and _food(pot).safe < 90.0, "nobody wants it")


func test_a_vessel_lifted_away_cools_and_the_stove_is_free() -> void:
	_start()
	var pot: int = _rice_on()
	run(sim, 21.0)
	_do(&"take", {"item": pot})
	run(sim, 0.1)
	same(sim.fixture_state[STOVE], {"heat": 2}, "nothing on the stove, which is still lit")
	same(sim.item(pot).state.vessel.heat, 0, "no heat under it")
	same(_told(), ["Plain rice"], "announced when taken off")
	var before: Dictionary = _food(pot)
	run(sim, 80.0)
	check(_food(pot).temp_c < 45.0 and before.temp_c > 90.0, "it cools, %d to %d" % [before.temp_c, _food(pot).temp_c])
	same(_food(pot).name, "Plain rice", "and does not burn")
	_do(&"use", {"object": STOVE, "item": _new("pan")})


func test_turning_the_stove_off_announces_the_dish_once() -> void:
	_start()
	var pot: int = _rice_on()
	run(sim, 21.0)
	same(_told(), [], "quiet while it cooks")
	_do(&"use", {"object": STOVE, "set": 0})
	_do(&"use", {"object": STOVE, "set": 1})
	run(sim, 1.0)
	_do(&"use", {"object": STOVE, "set": 0})
	_do(&"cook", {"op": "pour", "vessel": pot, "into": _new("bowl")})
	same(_told(), ["Plain rice"], "once")
	same(heard.filter(func(e: Dictionary) -> bool: return e.type == &"cooked")[0].actor, 1, "and says who cooked")


func test_hands_work_on_food() -> void:
	_start()
	var board: int = _new("board")
	var bowl: int = _new("bowl")
	_do(&"cook", {"op": "add", "vessel": board, "item": _new("onion", 60.0)})
	var tomato: int = _do(&"cook", {"op": "add", "vessel": board, "item": _new("tomato", 70.0)}).data.lot
	check(_do(&"cook", {"op": "cut", "vessel": board, "lot": tomato}).data.changed, "cut")
	var v: Dictionary = sim.item(board).state.vessel
	check(v.items[0].size == 1.0 and v.items[1].size == 0.5, "only the tomato")
	var moved: Dictionary = _do(&"cook", {"op": "take", "vessel": board, "into": bowl, "lot": tomato, "share": 0.5})
	close(KitchenRules.grams(sim.item(bowl).state.vessel, "tomato"), 35.0, 0.0001, "half the tomato")
	check(not KitchenRules.lot(sim.item(bowl).state.vessel, moved.data.lots[tomato]).is_empty(), "says which lot it became")
	var plate: int = _new("plate")
	_do(&"cook", {"op": "add", "vessel": plate, "item": _new("egg", 50.0)})
	check(_do(&"cook", {"op": "crack", "vessel": plate}).data.changed, "cracked")
	check(not _do(&"cook", {"op": "crack", "vessel": plate}).data.changed, "only once")
	var dough: int = _new("bowl")
	_do(&"cook", {"op": "add", "vessel": dough, "item": _new("flour", 100.0)})
	KitchenRules.add(sim.item(dough).state.vessel, "water", 60.0)
	check(not _do(&"cook", {"op": "flatten", "vessel": dough}).data.changed, "flour does not roll out")
	_do(&"cook", {"op": "stir", "vessel": dough})
	check(_do(&"cook", {"op": "flatten", "vessel": dough}).data.changed, "dough does")


func test_weight_moves_and_is_never_lost() -> void:
	_start()
	var ids: Array[int] = [_new("bowl"), _new("pot"), _new("board"), _new("plate")]
	var stock: Array[int] = []
	var total: float = 0.0
	for k: String in Ingredients.kinds:
		stock.append(_new(k, 200.0))
		total += 200.0
	for n: int in 300:
		var from: int = ids[sim.rng.randi() % 4]
		var to: int = ids[sim.rng.randi() % 4]
		if n % 3 == 0:
			sim.submit(1, &"cook", {"op": "add", "vessel": to, "item": stock[sim.rng.randi() % stock.size()], "amount": sim.rng.randf_range(1.0, 60.0)})
		else:
			sim.submit(1, &"cook", {"op": "pour", "vessel": from, "into": to, "share": sim.rng.randf()})
		var now: float = 0.0
		for id: int in stock:
			now += sim.item(id).amount if sim.item(id) else 0.0
		for id: int in ids:
			now += KitchenRules.weight(sim.item(id).state.vessel)
		if absf(now - total) > 0.001:
			check(false, "step %d: %f g became %f g" % [n, total, now])
			return
	check(stock.any(func(id: int) -> bool: return sim.item(id) == null), "some stacks were used up")


func test_saving_in_the_middle_changes_nothing() -> void:
	_start(9)
	var pot: int = _rice_on()
	run(sim, 7.3)
	var other: Sim = Sim.new()
	other.from_dict(bytes_to_var(var_to_bytes(sim.to_dict())))
	check(var_to_bytes(other.to_dict()) == var_to_bytes(sim.to_dict()), "same after loading")
	for s: Sim in [sim, other]:
		run(s, 9.0)
		s.submit(1, &"cook", {"op": "add", "vessel": pot, "item": s.make_item("onion", 50.0, Sim.in_bag(s.person(1))).id})
		s.submit(1, &"cook", {"op": "stir", "vessel": pot})
		run(s, 12.0)
		s.submit(1, &"use", {"object": STOVE, "set": 0})
		run(s, 400.0)
	check(var_to_bytes(other.to_dict()) == var_to_bytes(sim.to_dict()), "same after cooking on")


func test_any_tick_length_gives_the_same_dish() -> void:
	var foods: Array = []
	for tick: float in [0.1, 0.25, 0.5, 1.0]:
		_start(4)
		sim.tick_min = tick
		var pot: int = _rice_on()
		run(sim, 21.0)
		foods.append(_food(pot))
	for f: Dictionary in foods:
		same(f.name, "Plain rice", "name")
		close(f.taste, foods[0].taste, 0.001, "taste")
		close(f.grams, foods[0].grams, 0.001, "grams")
		close(f.temp_c, foods[0].temp_c, 0.001, "temperature")


func test_sixty_quiet_vessels_cost_almost_nothing() -> void:
	_start()
	for n: int in 60:
		var id: int = _new(["pot", "pan", "steam", "bowl", "plate", "board"][n % 6])
		if n % 2 == 0:
			_do(&"cook", {"op": "add", "vessel": id, "item": _new("rice", 50.0)})
	_rice_on()
	var food: SimSystem = sim.system(&"cooking")
	food.step(sim, 0.1)
	var started: int = Time.get_ticks_usec()
	for n: int in 200:
		food.step(sim, 0.1)
	var ms: float = (Time.get_ticks_usec() - started) / 200000.0
	print("        one tick with 60 quiet vessels and one pot cooking: %.4f ms" % ms)
	check(ms < 0.2, "a tick takes %.3f ms" % ms)


func test_cooking_with_a_strangers_food_is_noticed() -> void:
	_start()
	var bowl: int = _new("bowl")
	var ammas: int = sim.make_item("rice", 50.0, Sim.in_bag(me), "p:2").id
	var shops: int = sim.make_item("rice", 50.0, Sim.in_bag(me), "shop:market").id
	sim.person(2).pos = me.pos
	sim.person(2).place = me.place
	_do(&"cook", {"op": "add", "vessel": bowl, "item": ammas})
	check(not heard.any(func(e: Dictionary) -> bool: return e.type == &"theft"), "the family's rice is shared")
	_do(&"cook", {"op": "add", "vessel": bowl, "item": shops, "amount": 10.0})
	var seen: Array = heard.filter(func(e: Dictionary) -> bool: return e.type == &"theft")
	check(seen.size() == 1 and seen[0].data.seen_by == [2] and seen[0].data.owner == "shop:market", "seen by Amma")
