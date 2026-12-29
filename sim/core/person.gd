class_name Person extends RefCounted
## One human, player or NPC. The rules are the same for both, but for one thing:
## a player who would have died is nursed instead (sim/needs/rescue.gd).

var id: int
var name: String
var age: float
var sex: String
var home: String
var job: String
var place: String = "street"
var pos: Vector3
var facing: float
var needs: Dictionary = {"hunger": 80.0, "thirst": 80.0, "energy": 80.0, "hygiene": 80.0, "mood": 65.0, "temp_c": 36.8}
var health: float = 100.0
var conditions: Array[Dictionary] = []
var traits: Dictionary = {}
var skills: Dictionary = {}
var relations: Dictionary = {}
var memories: Array[Dictionary] = []
var is_player: bool = false
var alive: bool = true
## What the body is doing: {verb, since, ...}. Empty means free.
var activity: Dictionary = {}
## Waypoints still to walk, and whether running.
var path: Array[Vector3] = []
var running: bool = false
## Money lives in the Sim accounts. This is a view of it.
var money: int:
	get: return _sim.balance(key()) if _sim else 0

var _sim: Sim

const FIELDS: Array[String] = ["id", "name", "age", "sex", "home", "job", "place", "pos", "facing", "needs", "health", "traits", "skills", "relations", "is_player", "alive", "activity", "running"]


func key() -> String:
	return "p:%d" % id


func is_child() -> bool:
	return age < 18.0


func is_awake() -> bool:
	return alive and activity.get("verb", "") not in ["sleep", "faint", "nursed"]


func to_dict() -> Dictionary:
	var d: Dictionary = {}
	for f: String in FIELDS:
		var v: Variant = get(f)
		d[f] = v.duplicate(true) if v is Dictionary else v
	d["conditions"] = conditions.duplicate(true)
	d["memories"] = memories.duplicate(true)
	d["path"] = path.duplicate()
	return d


static func from_dict(sim: Sim, d: Dictionary) -> Person:
	var p: Person = Person.new()
	p._sim = sim
	for f: String in FIELDS:
		if d.has(f):
			var v: Variant = d[f]
			p.set(f, v.duplicate(true) if v is Dictionary else v)
	p.conditions.assign((d.get("conditions", []) as Array).duplicate(true))
	p.memories.assign((d.get("memories", []) as Array).duplicate(true))
	p.path.assign(d.get("path", []) as Array)
	return p
