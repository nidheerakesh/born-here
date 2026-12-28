extends TestCase
## Ten thousand random transfers by everyone. Nothing may appear, vanish or be
## in two places, and money may only move.

const Kit: GDScript = preload("res://tests/economy/kit.gd")

var _made: Dictionary = {}
var _tally: Dictionary = {}
var _money: Dictionary = {}


func test_ten_thousand_random_transfers() -> void:
	var sim: Sim = Kit.town(11)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20
	var start: Dictionary = Kit.amounts(sim)
	sim.event.connect(func(e: Dictionary) -> void:
		if e.type == &"item_made" or e.type == &"item_gone":
			var sign: float = 1.0 if e.type == &"item_made" else -1.0
			_made[e.data.kind] = float(_made.get(e.data.kind, 0.0)) + sign * float(e.data.amount))
	for p: Person in sim.living():
		sim.pay(Sim.OUTSIDE, p.key(), 3000, "test")
	Kit.to_hour(sim, 9.0)
	var spots: Array[Vector3] = [Vector3(8, 0, 17), Vector3(14, 0, 17), Vector3(20.5, 0, 17), Vector3(-39, 0, -17.5), Vector3(-15.5, 0, -16.5), Vector3(36, 0, 12)]
	for n: int in 10000:
		var p: Person = sim.person(rng.randi_range(1, 11))
		if rng.randf() < 0.15:
			Kit.stand(sim, p.id, spots[rng.randi() % spots.size()])
			if p.job != "":
				sim.submit(p.id, &"work", {})
		_random_move(sim, p, rng)
		if n % 50 == 0:
			sim.step(2.0)
			_everything_adds_up(sim, start)
	_everything_adds_up(sim, start)
	for verb: String in ["take", "put", "give", "buy", "sell"]:
		check(int(_tally.get(verb, 0)) >= 100, "%s worked %d times" % [verb, _tally.get(verb, 0)])


func _random_move(sim: Sim, p: Person, rng: RandomNumberGenerator) -> void:
	var near: Array[Item] = []
	for i: Item in sim.lying_in(p.place):
		if sim.can_reach(p, i):
			near.append(i)
			near.append_array(sim.contents(i.id))
	var mine: Array[Item] = sim.carried(p.id)
	for i: Item in mine.duplicate():
		mine.append_array(sim.contents(i.id))
	var verb: StringName = [&"take", &"buy", &"put", &"put", &"give", &"give", &"sell", &"sell"][rng.randi() % 8]
	var from: Array[Item] = near if verb in [&"take", &"buy"] else mine
	if from.is_empty():
		return
	var i: Item = from[rng.randi() % from.size()]
	var args: Dictionary = {"item": i.id}
	if rng.randf() < 0.7:
		args["amount"] = rng.randf_range(0.5, minf(i.amount * 1.2, 800.0))
	match verb:
		&"take": args["slot"] = ["hands", "bag"][rng.randi() % 2]
		&"put":
			if rng.randf() < 0.6 and not near.is_empty():
				args["into"] = near[rng.randi() % near.size()].id
			else:
				args["pos"] = p.pos + Vector3(rng.randf_range(-1, 1), 0, 0)
		&"give":
			var others: Array[Person] = sim.living().filter(func(o: Person) -> bool: return o != p and o.place == p.place)
			if others.is_empty():
				return
			args["to"] = others[rng.randi() % others.size()].id
			Kit.stand(sim, args.to, p.pos)
		&"sell": args["shop"] = "shop:market"
	var before: Dictionary = Kit.amounts(sim) if rng.randf() < 0.05 else {}
	if sim.submit(p.id, verb, args).ok:
		_tally[String(verb)] = int(_tally.get(String(verb), 0)) + 1
	if not before.is_empty():
		_same_amounts(before, Kit.amounts(sim), String(verb))


func _same_amounts(want: Dictionary, got: Dictionary, what: String) -> void:
	for kind: String in want:
		if absf(float(want[kind]) - float(got.get(kind, 0.0))) > 0.01:
			check(false, "%s changed the amount of %s: %s to %s" % [what, kind, want[kind], got.get(kind, 0.0)])
	check(got.keys().all(func(k: String) -> bool: return want.has(k)), what + " made nothing new")


func _everything_adds_up(sim: Sim, start: Dictionary) -> void:
	var want: Dictionary = start.duplicate()
	for kind: String in _made:
		want[kind] = float(want.get(kind, 0.0)) + float(_made[kind])
	_same_amounts(want, Kit.amounts(sim), "the record")
	same(Kit.money_total(sim), 0, "all accounts together")
	if not _money.is_empty():
		check(sim.ledger.size() < Sim.LEDGER_KEEP, "the ledger still holds everything since the last look")
		for row: Dictionary in sim.ledger:
			_money[row.from] = int(_money.get(row.from, 0)) - int(row.amount)
			_money[row.to] = int(_money.get(row.to, 0)) + int(row.amount)
		for key: String in sim.accounts:
			same(sim.balance(key), int(_money.get(key, 0)), "the ledger explains the money of " + key)
	_money = sim.accounts.duplicate()
	sim.ledger.clear()
	var seen: Dictionary = {}
	for place: String in sim.map.places.keys() + ["street"]:
		_count(sim, sim.lying_in(place), seen)
	for p: Person in sim.people.values():
		_count(sim, sim.carried(p.id), seen)
		var slots: int = 0
		for i: Item in sim.carried(p.id, "hands"):
			slots += int(i.def().get("hands", 1))
		check(slots <= 2, "%s holds %d hands full" % [p.name, slots])
	check(seen.values().all(func(n: int) -> bool: return n == 1), "nothing is in two places")
	same(seen.size(), sim.items.size(), "everything is somewhere")
	check(sim.items.values().all(func(i: Item) -> bool: return i.amount > 0.0), "no empty stacks")


func _count(sim: Sim, things: Array[Item], seen: Dictionary) -> void:
	for i: Item in things:
		seen[i.id] = int(seen.get(i.id, 0)) + 1
		_count(sim, sim.contents(i.id), seen)
