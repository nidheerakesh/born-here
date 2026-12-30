extends HandsCase
## A thousand movements of a careless hand, twice, with fixed seeds. What is seen always weighs what is there.

const MOVES: int = 1000


func test_random_hands_first() -> void:
	_careless(11)


func test_random_hands_second() -> void:
	_careless(12)


func _careless(seed_value: int) -> void:
	_kitchen(seed_value)
	sim.tick_min = 0.1
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	for k: String in ["egg", "onion", "potato", "tomato", "oil", "milk", "flour", "sugar", "chilli", "fish", "lentils", "choc"]:
		_has(k, 300.0)
	for k: String in ["pot", "pan", "board", "plate", "bowl"]:
		_carry(_shelf_item(k), {"on": "stove"} if k == "pan" else {"on": "counter", "at": bench.plan.spot(rng.randf_range(0.4, 1.7), rng.randf_range(-0.2, 0.2))})
	var did: Dictionary = {}
	bench.did.connect(func(what: String, _about: Dictionary) -> void: did[what] = int(did.get(what, 0)) + 1)
	for n: int in MOVES:
		_one_move(rng)
		if rng.randf() < 0.3:
			run(sim, rng.randf_range(0.1, 1.5))
		bench.sync()
		_weighs("move %d" % n)
		if failures.size() > 3:
			return
	for what: String in ["grab", "drop", "pour", "stir", "chop", "set", "knob"]:
		check(did.has(what), "the hand did %s: %s" % [what, did])
	same(sim.carried(1, "hands").size(), 1 if bench.held.has("item") else 0, "hands hold what the kitchen says")


func _one_move(rng: RandomNumberGenerator) -> void:
	var vessels: Array = bench.food.keys()
	var v: int = vessels[rng.randi() % vessels.size()]
	var local: Vector3 = Vector3(rng.randf_range(-0.06, 0.06), 0.06, rng.randf_range(-0.06, 0.06))
	if not bench.held.is_empty():
		var t: Dictionary = _to(v, local)
		if bench.held.is in ["vessel", "stuff"] and rng.randf() < 0.75:
			for n: int in rng.randi_range(1, 6):
				bench.tilt(rng.randf_range(30.0, 110.0), t, 0.16)
			return
		match rng.randi() % 6:
			0: t = {"on": "counter", "at": bench.plan.spot(rng.randf_range(-0.5, 1.8), rng.randf_range(-0.3, 0.3))}
			1: t = {"on": "stove"}
			2: t = {"on": "shelf"}
			3: t = {"on": "none"}
		bench.release(t)
		return
	var pieces: Array = bench.food[v].pieces
	match rng.randi() % 9:
		0, 1, 2:
			if not pieces.is_empty():
				bench.grab(_piece(v, rng.randi() % pieces.size()))
		3, 4:
			var all: Array = bench.spots.keys()
			bench.grab({"on": "thing", "item": all[rng.randi() % all.size()]})
		5: bench.stir(v, 1.0, 1.0)
		6:
			if not pieces.is_empty():
				bench.chop(_piece(v, rng.randi() % pieces.size()))
		7: bench.turn_knob(rng.randi_range(0, 3))
		8: bench.press(_piece(v, 0) if not pieces.is_empty() else {})
