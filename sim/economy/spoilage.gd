extends RefCounted
## Food goes off. `state.fresh` runs from 1 down to 0, and then `state.spoiled`
## is true. Each thing is looked at once an hour of game time, at its own minute.

const Stacks: GDScript = preload("res://sim/economy/stacks.gd")


static func minute(sim: Sim, m: int) -> void:
	var turn: int = m % 60
	var due: Array[Item] = []
	for id: int in sim.items:
		if id % 60 == turn:
			due.append(sim.items[id])
	for i: Item in due:
		if i.def().has("keeps_days"):
			_age(sim, i)


static func _age(sim: Sim, i: Item) -> void:
	if i.state.get("spoiled", false):
		i.state["rot_h"] = float(i.state.get("rot_h", 0.0)) + 1.0
		if i.state.rot_h >= float(Data.dict("shops").spoil.rots_away_days) * 24.0:
			sim.destroy_item(i, "rotted")
		return
	i.state["fresh"] = maxf(0.0, Stacks.fresh(i) - 1.0 / (float(i.def().keeps_days) * 24.0))
	if i.state.fresh <= 0.0001:
		i.state["fresh"] = 0.0
		i.state["spoiled"] = true
