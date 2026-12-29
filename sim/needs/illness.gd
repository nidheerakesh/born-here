extends RefCounted
## Illnesses and wounds: how they start, how they run, what shows. Every number
## is in data/illness.json.
##
## On top of the shape in docs/contracts.md a condition carries: why, luck (this
## bout is a little milder or harsher), band (last severity step told to the
## world) and treated_until.

const Body: GDScript = preload("res://sim/needs/body.gd")

static var _n: Dictionary = Data.dict("needs")
static var _ill: Dictionary = Data.dict("illness")


# --- Starting ---

static func harm(sim: Sim, p: Person, s: Dictionary, id: String, severity: float, why: String, now: float) -> void:
	var all: Dictionary = _ill
	assert(all.conditions.has(id), "Unknown illness " + id)
	var old: Dictionary = having(p, id)
	if not old.is_empty():
		# A second burn on top of the first makes it worse, but does not add up in full.
		var most: float = maxf(old.severity, severity)
		_change(sim, p, old, most + float(all.repeat_adds) * minf(old.severity, severity), now)
		return
	if id == "cold":
		s.cold_until = now + float(all.conditions.cold.again_after_days) * Clock.per_day()
	var c: Dictionary = {"id": id, "severity": clampf(severity, 0.0, 100.0), "since": now, "signs": [], "seen_since": -1.0}
	c.why = why
	c.luck = sim.rng.randf_range(1.0 - float(all.luck), 1.0 + float(all.luck))
	c.band = _band(c.severity)
	c.treated_until = -1.0
	p.conditions.append(c)
	_show(p, c, now)
	sim.emit_event(&"fell_ill", p.id, {"condition": id, "severity": c.severity, "why": why})


## Fills in a condition written by hand in data/people.json. It has already
## lasted a while, so its first rise is over.
static func adopt(sim: Sim, p: Person, c: Dictionary) -> void:
	var all: Dictionary = _ill
	var kind: Dictionary = all.conditions[c.id]
	c.severity = float(c.severity)
	c.since = float(c.get("since", sim.clock.t - float(kind.get("rise_days", 0.0)) * Clock.per_day()))
	c.why = c.get("why", "")
	c.luck = sim.rng.randf_range(1.0 - float(all.luck), 1.0 + float(all.luck))
	c.band = _band(c.severity)
	c.treated_until = -1.0
	c.seen_since = -1.0
	_show(p, c, sim.clock.t)


static func having(p: Person, id: String) -> Dictionary:
	for c: Dictionary in p.conditions:
		if c.id == id:
			return c
	return {}


# --- Running ---

static func pass_time(sim: Sim, p: Person, s: Dictionary, now: float, hours: float) -> void:
	_arrive(sim, p, s, now)
	_from_tiredness(sim, p, s, now, hours)
	_from_store(sim, p, s, "starvation", now)
	_from_store(sim, p, s, "dehydration", now)
	if fmod(now, 60.0) < hours * 60.0:
		_catch_cold(sim, p, s, now)
	if p.conditions.is_empty():
		return
	var all: Dictionary = _ill.conditions
	var care: Dictionary = _care(p, s)
	for c: Dictionary in p.conditions.duplicate():
		var kind: Dictionary = all[c.id]
		for need: String in kind.drain:
			Body.add(p, need, -float(kind.drain[need]) * float(c.severity) / 100.0 * hours)
		if not kind.has("reserve"):
			_change(sim, p, c, c.severity + per_day(p, c, kind, care, now) * hours / 24.0, now)
			_turn(sim, p, s, c, kind, now)


## How many points a day this condition is changing by. Below zero is healing.
static func per_day(p: Person, c: Dictionary, kind: Dictionary, care: Dictionary, now: float) -> float:
	var good: float = 0.0
	for k: String in kind.care:
		good += float(kind.care[k]) * float(care[k])
	var frail: float = Body.frailty(p)
	var by: float = float(kind.worsen_per_day) * (1.0 - good) * frail * float(c.luck) - float(kind.heal_per_day) * good / frail
	if now - float(c.since) < float(kind.rise_days) * Clock.per_day():
		by = maxf(by, float(kind.rise_per_day))
	if now < float(c.treated_until):
		by -= float(kind.treat_per_day)
	return by


## How well each thing a sick body wants is met, 0 to 1.
static func _care(p: Person, s: Dictionary) -> Dictionary:
	var full: Dictionary = _ill.care_full
	var g: Dictionary = _n.gentle
	return {
		"water": minf(float(p.needs.thirst) / float(full.water), 1.0),
		"food": minf(float(p.needs.hunger) / float(full.food), 1.0),
		"rest": minf(float(p.needs.energy) / float(full.rest), 1.0),
		"clean": minf(float(p.needs.hygiene) / float(full.clean), 1.0),
		"gentle": clampf((float(s.gentle) - float(g.none_at)) / (float(g.best_at) - float(g.none_at)), 0.0, 1.0),
	}


## Some illnesses turn into others: a neglected cold, a dirty wound.
static func _turn(sim: Sim, p: Person, s: Dictionary, c: Dictionary, kind: Dictionary, now: float) -> void:
	var to: Dictionary = kind.get("becomes", {})
	if to.is_empty() or c.severity < float(to.at) or c.get("turned", false):
		return
	if float(p.needs.hygiene) > float(to.get("dirty_below", 100.0)):
		return
	c.turned = true
	if having(p, to.id).is_empty():
		harm(sim, p, s, to.id, float(to.severity), c.id, now)


# --- Causes ---

static func _arrive(sim: Sim, p: Person, s: Dictionary, now: float) -> void:
	var coming: Array = s.coming
	for n: int in range(coming.size() - 1, -1, -1):
		var c: Dictionary = coming[n]
		if now >= float(c.at):
			coming.remove_at(n)
			harm(sim, p, s, c.id, c.severity, c.why, now)


static func _from_tiredness(sim: Sim, p: Person, s: Dictionary, now: float, hours: float) -> void:
	var d: Dictionary = _n.energy
	if float(p.needs.energy) >= float(d.tired_below):
		s.tired_hours = maxf(0.0, float(s.tired_hours) - hours)
	elif p.is_awake():
		s.tired_hours = float(s.tired_hours) + hours
		if s.tired_hours >= float(d.tired_hours):
			s.tired_hours = 0.0
			harm(sim, p, s, "exhaustion", float(d.tired_severity), "tired", now)


## Starvation and dehydration are simply how empty the stores are.
static func _from_store(sim: Sim, p: Person, s: Dictionary, id: String, now: float) -> void:
	var kind: Dictionary = _ill.conditions[id]
	var severity: float = clampf((1.0 - float(s[kind.reserve]) / float(kind.from)) * 100.0, 0.0, 100.0)
	var c: Dictionary = having(p, id)
	if not c.is_empty():
		_change(sim, p, c, severity, now)
	elif severity > 0.0:
		harm(sim, p, s, id, severity, "hunger" if id == "starvation" else "thirst", now)


static func _catch_cold(sim: Sim, p: Person, s: Dictionary, now: float) -> void:
	var d: Dictionary = _ill.catch_cold
	if now < float(s.cold_until) or not having(p, "cold").is_empty() or not having(p, "fever").is_empty():
		return
	var chance: float = float(d.per_hour)
	var why: String = "chance"
	if float(p.needs.energy) < float(d.tired_below):
		chance += float(d.tired)
		why = "tired"
	if now < float(s.wet_until):
		chance += float(d.wet)
		why = "wet"
	if float(p.needs.temp_c) < float(d.chill_below):
		chance += float(d.chill)
		why = "chill"
	var near: int = 0
	for o: Person in sim.people.values():
		if o != p and o.alive and not o.conditions.is_empty() and o.place == p.place and coughs(o) and sim.near(p, o.pos, float(d.cough_m)):
			near += 1
	if near > 0:
		chance += float(d.cough) * minf(near, float(d.coughs_most))
		why = "near a cough"
	if float(p.needs.hygiene) < float(d.dirty_below):
		chance *= float(d.dirty)
	if sim.rng.randf() < chance:
		harm(sim, p, s, "cold", float(d.severity), why, now)


static func coughs(p: Person) -> bool:
	for c: Dictionary in p.conditions:
		if "cough" in c.signs:
			return true
	return false


# --- What shows ---

static func _change(sim: Sim, p: Person, c: Dictionary, severity: float, now: float) -> void:
	c.severity = clampf(severity, 0.0, 100.0)
	if c.severity <= 0.0:
		p.conditions.erase(c)
		sim.emit_event(&"recovered", p.id, {"condition": c.id})
		return
	_show(p, c, now)
	var d: Dictionary = _ill
	var slack: float = float(d.band_slack)
	var was: int = c.band
	if _band(c.severity - slack) > was:
		c.band = _band(c.severity)
		sim.emit_event(&"got_worse", p.id, {"condition": c.id, "severity": c.severity})
	elif _band(c.severity + slack) < was:
		c.band = _band(c.severity)
		sim.emit_event(&"got_better", p.id, {"condition": c.id, "severity": c.severity})


static func _band(severity: float) -> int:
	return int(maxf(severity, 0.0) / float(_ill.band))


static func _show(p: Person, c: Dictionary, now: float) -> void:
	var signs: Array = []
	for row: Array in _ill.conditions[c.id].signs:
		if c.severity >= float(row[0]):
			signs.append(row[1])
	# Anyone this weak looks it, whatever they have.
	if p.health < float(_n.grave.below) and "pale" not in signs:
		signs.append("pale")
	c.signs = signs
	if signs.is_empty():
		c.seen_since = -1.0
	elif float(c.seen_since) < 0.0:
		c.seen_since = now
