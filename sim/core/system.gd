class_name SimSystem extends RefCounted
## Every system extends this and is listed in data/systems.json.


## Verbs this system answers. Two systems may list the same verb: the first one
## that does not return not_mine() wins.
func verbs() -> Array[StringName]:
	return []


## Called once when a new game starts, after people and starting items exist.
func setup(_sim: Sim) -> void:
	pass


func apply(_sim: Sim, _actor: Person, _verb: StringName, _args: Dictionary) -> Dictionary:
	return not_mine()


func step(_sim: Sim, _game_min: float) -> void:
	pass


## Called for every event, right after it happens.
func on_event(_sim: Sim, _e: Dictionary) -> void:
	pass


## Anything the system remembers that is not on a Person or an Item.
func to_dict() -> Dictionary:
	return {}


func from_dict(_d: Dictionary) -> void:
	pass


static func done(data: Dictionary = {}) -> Dictionary:
	return {"ok": true, "why": "", "data": data}


static func fail(why: String, data: Dictionary = {}) -> Dictionary:
	return {"ok": false, "why": why, "data": data}


static func not_mine() -> Dictionary:
	return {"ok": false, "why": "not_mine", "data": {}}
