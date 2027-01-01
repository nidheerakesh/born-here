class_name HandsCase extends TestTown
## A new game with somebody at the home stove, and the hands of the kitchen without any picture.

var bench: Bench
var said: Array[String] = []


func _kitchen(seed_value: int = 5) -> void:
	_start(seed_value)
	_hands()


func _hands() -> void:
	var s: Sim = sim
	bench = Bench.new(s, 1, func(verb: StringName, args: Dictionary) -> Dictionary: return s.submit(1, verb, args))
	said = []
	bench.told.connect(func(t: String) -> void: said.append(t))
	me.pos = sim.map.fixtures[STOVE].pos + Vector3(0.62, 0, 0.5)
	bench.open(STOVE)


func _shelf_item(kind: String) -> int:
	for i: Item in sim.contents(bench._shelf().id):
		if i.kind == kind:
			return i.id
	return 0


func _has(kind: String, amount: float) -> int:
	var id: int = sim.make_item(kind, amount, Sim.in_bag(me), me.key()).id
	bench.sync()
	return id


func _to(vessel: int, local: Vector3 = Vector3(0, 0.05, 0)) -> Dictionary:
	return {"on": "vessel", "item": vessel, "local": local, "at": bench.spots.get(vessel, Vector3.ZERO)}


## Lifts one thing and lets go of it over a target.
func _carry(item: int, t: Dictionary) -> bool:
	check(bench.grab({"on": "thing", "item": item}), "grab %s: %s" % [item, said])
	return bench.release(t)


func _piece(vessel: int, n: int = 0) -> Dictionary:
	return {"on": "piece", "item": vessel, "piece": bench.food[vessel].pieces[n], "local": bench.food[vessel].pieces[n].at}


## Holds a bag tilted over a vessel until about `grams` have gone in.
func _pour_in(item: int, vessel: int, grams: float) -> void:
	check(bench.grab({"on": "thing", "item": item}), "grab to pour: %s" % [said])
	var before: float = KitchenRules.weight(sim.item(vessel).state.vessel)
	for n: int in 400:
		if KitchenRules.weight(sim.item(vessel).state.vessel) - before >= grams or bench.held.is_empty():
			break
		bench.tilt(50.0, _to(vessel), 0.16)
	if not bench.held.is_empty():
		bench.release({"on": "counter", "at": bench.plan.spot(1.0)})


func _pan_on() -> int:
	var pan: int = _shelf_item("pan")
	check(_carry(pan, {"on": "stove"}), "pan on the stove: %s" % [said])
	return pan


## Everything shown weighs what the simulation says.
func _weighs(what: String) -> void:
	for id: int in bench.food:
		var v: Dictionary = sim.item(id).state.get("vessel", {})
		var f: Dictionary = _food(id)
		var want: float = f.grams if not f.is_empty() else KitchenRules.weight(v) if not v.is_empty() else 0.0
		var got: float = bench.food[id].grams()
		if absf(got - want) > 0.001 + want * 0.00001:
			check(false, "%s: %s shows %s g, the rules say %s g" % [what, sim.item(id).kind, got, want])
	checks += 1
