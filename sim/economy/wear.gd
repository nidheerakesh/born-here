extends RefCounted
## Kitchen things wear out with use. `state.wear` runs up from 0. At 1 the thing
## breaks once it is empty, and a pot that is still used past that bursts, food and all.

const Stacks: GDScript = preload("res://sim/economy/stacks.gd")

## Ids of things about to break.
var breaking: Array[int] = []


static func rules() -> Dictionary:
	return Data.dict("shops").wear


## 1 for a new thing, 0 for a worn out one.
static func left(i: Item) -> float:
	return 1.0 - clampf(float(i.state.get("wear", 0.0)), 0.0, 1.0)


## A meal was made: the pot it was in, and the knife, board and spoon at hand.
func cooked(sim: Sim, e: Dictionary) -> void:
	_use(sim, sim.item(e.data.get("vessel", -1)))
	var p: Person = sim.person(e.actor)
	if p != null:
		for kind: String in rules().cook_with:
			_use(sim, _at_hand(sim, p, [kind]))


## Eating at home uses a plate or a bowl.
func ate(sim: Sim, e: Dictionary) -> void:
	var p: Person = sim.person(e.actor)
	if p != null and p.place == p.home:
		_use(sim, _at_hand(sim, p, rules().eat_from))


## The first thing of these kinds that they may use here.
func _at_hand(sim: Sim, p: Person, kinds: Array) -> Item:
	for top: Item in sim.carried(p.id) + sim.lying_in(p.place):
		for i: Item in Stacks.with_contents(sim, top):
			if i.kind in kinds and i.id not in breaking and Stacks.may_have(sim, p, i.owner):
				return i
	return null


func _use(sim: Sim, i: Item) -> void:
	if i == null or not i.def().has("lasts"):
		return
	var by: float = sim.rng.randf_range(1.0 - float(rules().luck), 1.0 + float(rules().luck)) / float(i.def().lasts)
	i.state["wear"] = float(i.state.get("wear", 0.0)) + by
	if i.state.wear >= 1.0 and i.id not in breaking:
		breaking.append(i.id)


func minute(sim: Sim) -> void:
	for id: int in breaking.duplicate():
		var i: Item = sim.item(id)
		if i == null:
			breaking.erase(id)
		elif not Stacks.has_food(i) or i.state.wear >= float(rules().bursts_at):
			breaking.erase(id)
			sim.destroy_item(i, "broke")
