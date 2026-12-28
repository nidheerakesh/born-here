extends RefCounted
## How needs fall as time passes, the stores behind them, warmth and mood.

static var _n: Dictionary = Data.dict("needs")
static var _ill: Dictionary = Data.dict("illness")


static func fresh() -> Dictionary:
	return {
		"food": 100.0, "water": 100.0,  # stores that empty over days, not hours
		"gentle": float(_n.gentle.rest_at),  # how kind recent food was
		"tired_hours": 0.0, "wet_until": 0.0,
		"grave_since": -1.0, "fainted_at": -1.0, "cold_until": 0.0,
		"coming": [],  # illnesses caught but not felt yet: {id, severity, why, at}
	}


static func add(p: Person, need: String, by: float) -> void:
	p.needs[need] = clampf(float(p.needs[need]) + by, 0.0, 100.0)


## Children and old people are frailer.
static func frailty(p: Person) -> float:
	var f: Dictionary = _n.frail
	return float(f.by) if p.age < float(f.child_under) or p.age >= float(f.elder_from) else 1.0


static func pass_time(sim: Sim, p: Person, s: Dictionary, now: float, hours: float) -> void:
	var n: Dictionary = _n
	var doing: String = p.activity.get("verb", "")
	var down: bool = doing == "sleep" or doing == "faint"
	var effort: float = 1.0
	if doing == "work":
		effort = float(n.effort.work)
	elif not down and p.running and not p.path.is_empty():
		effort = float(n.effort.run)

	var hungry: Dictionary = n.hunger
	var thirsty: Dictionary = n.thirst
	add(p, "hunger", -float(hungry.asleep if down else hungry.per_hour) * effort * hours)
	add(p, "thirst", -float(thirsty.asleep if down else thirsty.per_hour) * effort * hours)
	add(p, "hygiene", -float(n.hygiene.asleep if down else n.hygiene.per_hour) * effort * hours)

	var tired: Dictionary = n.energy
	if down:
		add(p, "energy", float(tired.bed if p.activity.has("bed") else tired.floor) * hours)
	else:
		if float(p.needs.hunger) < float(tired.hungry_below):
			effort += float(tired.hungry_extra)
		add(p, "energy", -float(tired.per_hour) * effort * hours)

	_store(s, "food", float(p.needs.hunger), n.reserve.food, hours)
	_store(s, "water", float(p.needs.thirst), n.reserve.water, hours)
	s.gentle = lerpf(s.gentle, float(n.gentle.rest_at), minf(hours / float(n.gentle.drift_hours), 1.0))
	_warmth(sim, p, s, n.temp, now, hours)
	_mood(p, n.mood, hours)


## A missed meal costs nothing at once. It draws on the store, and harm comes
## from an empty store.
static func _store(s: Dictionary, which: String, need: float, d: Dictionary, hours: float) -> void:
	var by: float = 0.0
	if need < float(d.falls_below):
		by = -float(d.falls_per_day) * (1.0 - need / float(d.falls_below))
	elif need > float(d.fills_above):
		by = float(d.fills_per_day)
	s[which] = clampf(float(s[which]) + by * hours / 24.0, 0.0, 100.0)


static func _warmth(sim: Sim, p: Person, s: Dictionary, d: Dictionary, now: float, hours: float) -> void:
	var want: float = float(d.normal)
	if p.place in d.outdoors and sim.clock.between(float(d.cold_from), float(d.cold_to)):
		want += float(d.night_outdoors)
	if now < float(s.wet_until):
		want += float(d.wet)
	var all: Dictionary = _ill.conditions
	for c: Dictionary in p.conditions:
		want += float(all[c.id].temp) * float(c.severity)
	p.needs.temp_c = lerpf(float(p.needs.temp_c), want, minf(hours / float(d.settle_hours), 1.0))


static func _mood(p: Person, m: Dictionary, hours: float) -> void:
	var want: float = float(m.base)
	for need: String in ["hunger", "thirst", "energy", "hygiene"]:
		var low: float = float(m[need].below)
		if float(p.needs[need]) < low:
			want -= float(m[need].cost) * (1.0 - float(p.needs[need]) / low)
	for c: Dictionary in p.conditions:
		want -= float(m.ill) * float(c.severity)
	p.needs.mood = clampf(lerpf(float(p.needs.mood), want, minf(hours / float(m.settle_hours), 1.0)), 0.0, 100.0)


## What happens to people moves their mood.
static func feel(sim: Sim, e: Dictionary) -> void:
	var m: Dictionary = _n.mood
	var by: Dictionary = m.events
	var d: Dictionary = e.data
	match e.type:
		&"gave", &"gestured":
			var kind: String = "gave" if e.type == &"gave" else str(d.get("kind", ""))
			_lift(sim, int(d.get("to", 0)), float(by.get(kind, 0.0)))
		&"theft":
			var owner: String = str(d.get("owner", ""))
			if owner.begins_with("p:"):
				_lift(sim, int(owner.trim_prefix("p:")), float(by.theft))
		&"unpaid", &"lost_job", &"treated":
			_lift(sim, int(e.actor), float(by[String(e.type)]))
		&"died":
			for p: Person in sim.living():
				var tie: Dictionary = p.relations.get(e.actor, {})
				var warmth: float = float(tie.get("warmth", 0.0))
				if warmth > float(m.grief_warmth):
					add(p, "mood", -warmth * float(m.grief))


static func _lift(sim: Sim, id: int, by: float) -> void:
	var p: Person = sim.person(id)
	if p != null and p.alive:
		add(p, "mood", by)
