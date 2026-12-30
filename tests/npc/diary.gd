class_name NpcDiary extends RefCounted
## Writes down what one person does, as short lines with the time.

var lines: Array[String] = []
var _sim: Sim
var _id: int
var _doing: String = ""
var _place: String = ""


func _init(sim: Sim, id: int) -> void:
	_sim = sim
	_id = id
	sim.event.connect(_on_event)


## Called every minute, to see what they have taken up.
func look() -> void:
	var p: Person = _sim.person(_id)
	var t: Dictionary = (_sim.system(&"npc") as NpcSystem).mind(p).task
	var now: String = "%s %s%s" % [t.get("do", ""), t.get("kind", ""), " " + _sim.person(t.who).name if int(t.get("who", 0)) > 0 else ""]
	if now != _doing and t.has("do"):
		_add("-- takes up: %s" % now.strip_edges())
	_doing = now
	if p.place != _place and p.place != "street":
		_add("is at %s" % NpcWords.place_name(p.place))
		_place = p.place


func _add(text: String) -> void:
	lines.append("%s  %s" % [at(_sim), text])


static func at(sim: Sim) -> String:
	return "%02d:%02d" % [int(sim.clock.hour()), int(sim.clock.minute_of_day()) % 60]


func _name(id: int) -> String:
	return _sim.person(id).name if _sim.person(id) != null else ""


func _on_event(e: Dictionary) -> void:
	var d: Dictionary = e.data
	if e.type == &"said" and int(d.get("to", 0)) == _id:
		_add("%s says: %s" % [_name(e.actor), d.text])
	if int(e.actor) != _id:
		return
	match e.type:
		&"said": _add("says%s: %s" % [" to " + _name(d.to) if int(d.to) > 0 else "", d.text])
		&"gestured": _add("%s%s" % [String(d.kind).replace("_", " "), " to " + _name(d.to) if int(d.to) > 0 else ""])
		&"bought": _add("buys %d %s for %s" % [d.get("amount", 0), NpcSenses.thing_name(d.kind), d.get("price", d.get("cost", "?"))])
		&"ate": _add("eats %s (%d kcal)" % [d.get("food", ""), d.get("kcal", 0)])
		&"drank": _add("drinks")
		&"cooked": _add("has cooked %s" % d.get("name", d.get("dish", d)))
		&"slept": _add("lies down")
		&"woke": _add("wakes up")
		&"paid", &"got_job", &"lost_job", &"treated", &"gave", &"caught", &"played", &"remembered", &"recovered", &"fell_ill", &"theft":
			_add("%s %s" % [String(e.type).replace("_", " "), d])
