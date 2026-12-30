class_name NpcKit extends RefCounted
## Small helpers for the tests of the neighbours.


static func npc(sim: Sim) -> NpcSystem:
	return sim.system(&"npc")


## Puts somebody somewhere, idle and awake, and keeps the mind from wandering off.
static func stand(sim: Sim, id: int, place: String, off: Vector3 = Vector3.ZERO, hold_min: float = 0.0) -> Person:
	var p: Person = sim.person(id)
	p.pos = sim.map.centre(place) + off
	p.pos.y = 0.0
	p.place = sim.map.place_at(p.pos)
	p.path.clear()
	p.activity = {}
	if npc(sim).minded(p):
		hold(sim, p, hold_min)
	return p


static func hold(sim: Sim, p: Person, minutes: float) -> void:
	var m: Dictionary = npc(sim).mind(p)
	m.task = {}
	m.hold = sim.clock.t + minutes
	m.day = sim.clock.day()
	m.bed_at = sim.clock.t + minutes + 600.0
	m.wake_at = m.bed_at + 480.0


## Everybody else goes far away and stays put.
static func alone(sim: Sim, ids: Array, minutes: float = 600.0) -> void:
	var n: int = 0
	for p: Person in sim.living():
		if p.id not in ids:
			stand(sim, p.id, "cemetery", Vector3((n % 4) * 1.2 - 2.0, 0.0, (n / 4) * 1.2), minutes)
			n += 1


static func well(p: Person) -> void:
	p.conditions.clear()
	p.health = 100.0
	for need: String in ["hunger", "thirst", "energy", "hygiene", "mood"]:
		p.needs[need] = 85.0 if need != "mood" else 60.0


static func to_hour(sim: Sim, hour: float) -> void:
	var gap: float = hour * 60.0 - sim.clock.minute_of_day()
	sim.step(gap if gap > 0.0 else gap + Clock.per_day())


static func listen(sim: Sim, types: Array) -> Array[Dictionary]:
	var heard: Array[Dictionary] = []
	sim.event.connect(func(e: Dictionary) -> void:
		if String(e.type) in types:
			heard.append(e))
	return heard


## What `id` has said since, as plain text.
static func words(heard: Array[Dictionary], id: int) -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in heard:
		if e.type == &"said" and int(e.actor) == id:
			out.append(e.data.text)
	return out


static func copy(a: Sim) -> Sim:
	var b: Sim = Sim.new()
	b.from_dict(bytes_to_var(var_to_bytes(a.to_dict())))
	b.tick_min = a.tick_min
	return b


## Is this line one of the group's, with its gaps filled?
static func from_group(line: String, group: String) -> bool:
	for t: String in Data.dict("lines").say[group]:
		var rule: String = "(?i)"
		var rest: String = t
		while rest.contains("{"):
			rule += _plain(rest.get_slice("{", 0)) + ".+"
			rest = rest.substr(rest.find("}") + 1)
		if RegEx.create_from_string(rule + _plain(rest)).search(line) != null:
			return true
	return false


static func _plain(s: String) -> String:
	for c: String in ["\\", ".", "?", "+", "*", "(", ")", "[", "]"]:
		s = s.replace(c, "\\" + c)
	return s
