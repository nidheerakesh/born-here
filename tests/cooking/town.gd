class_name TestTown extends TestCase
## A new game with the player at the home stove, and short ways to do things there.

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


## What the player was told about their own cooking. The neighbours cook too.
func _told() -> Array:
	return heard.filter(func(e: Dictionary) -> bool: return e.type == &"cooked" and int(e.actor) == 1).map(func(e: Dictionary) -> String: return e.data.name)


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
