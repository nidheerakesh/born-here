extends RefCounted
## How needs fall as time passes, the stores behind them, and warmth.

static var _n: Dictionary = Data.dict("needs")
static var _ill: Dictionary = Data.dict("illness")


static func fresh() -> Dictionary:
	return {
		"food": 100.0, "water": 100.0,  # stores that empty over days, not hours
		"gentle": float(_n.gentle.rest_at),  # how kind recent food was
		"tired_hours": 0.0, "wet_until": 0.0,
		"stomach_g": 0.0, "scald_until": 0.0, "cold_until": 0.0,
		"grave_since": -1.0, "grave_low": 0.0, "fainted_at": -1.0, "sinking": false,
		"bill": 0.0,  # still owed to the clinic for being nursed
		"givers": {},  # who cheered them lately: {id: {times, t}}
		"news": [],  # deaths they have not heard of yet: {who, at}
		"coming": [],  # illnesses caught but not felt yet: {id, severity, why, at}
	}


static func add(p: Person, need: String, by: float) -> void:
	p.needs[need] = clampf(float(p.needs[need]) + by, 0.0, 100.0)


## Children and old people are frailer.
static func frailty(p: Person) -> float:
	var f: Dictionary = _n.frail
	return float(f.by) if p.age < float(f.child_under) or p.age >= float(f.elder_from) else 1.0


static func is_ill(p: Person) -> bool:
	return p.conditions.any(func(c: Dictionary) -> bool: return c.severity >= float(_ill.harm_from))


static func pass_time(sim: Sim, p: Person, s: Dictionary, now: float, hours: float) -> void:
	var n: Dictionary = _n
	var doing: String = p.activity.get("verb", "")
	var down: bool = doing in ["sleep", "faint", "nursed"]
	var effort: float = 1.0
	if doing == "work":
		effort = float(n.effort.work)
	elif not down and p.running and not p.path.is_empty():
		effort = float(n.effort.run)

	var hungry: Dictionary = n.hunger
	var thirsty: Dictionary = n.thirst
	# A sick or weak body that lies still needs less.
	var lean: float = float(hungry.ill_resting) if effort == 1.0 and p.path.is_empty() and (p.health < float(hungry.weak_below) or is_ill(p)) else 1.0
	add(p, "hunger", -float(hungry.asleep if down else hungry.per_hour) * effort * lean * hours)
	s.stomach_g = maxf(0.0, float(s.stomach_g) - float(hungry.empties_g_per_hour) * hours)
	add(p, "thirst", -float(thirsty.asleep if down else thirsty.per_hour) * effort * hours)
	add(p, "hygiene", -float(n.hygiene.asleep if down else n.hygiene.per_hour) * effort * hours)

	var tired: Dictionary = n.energy
	if down:
		add(p, "energy", float(tired.bed if p.activity.has("bed") else tired.floor) * hours)
	else:
		if float(p.needs.hunger) < float(tired.hungry_below):
			effort += float(tired.hungry_extra)
		# The tired do everything more slowly, so short nights wear people down but
		# do not empty them.
		effort *= lerpf(float(tired.slowest), 1.0, minf(float(p.needs.energy) / float(tired.slow_below), 1.0))
		add(p, "energy", -float(tired.per_hour) * effort * hours)

	_store(s, "food", float(p.needs.hunger), n.reserve.food, hours)
	_store(s, "water", float(p.needs.thirst), n.reserve.water, hours)
	s.gentle = lerpf(s.gentle, float(n.gentle.rest_at), minf(hours / float(n.gentle.drift_hours), 1.0))
	_warmth(sim, p, s, n.temp, now, hours)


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
	var t: float = lerpf(float(p.needs.temp_c), want, minf(hours / float(d.settle_hours), 1.0))
	p.needs.temp_c = clampf(t, float(d.least), float(d.most))
