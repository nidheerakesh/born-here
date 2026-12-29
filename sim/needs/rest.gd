extends RefCounted
## Sleeping, fainting and waking.

static var _n: Dictionary = Data.dict("needs")


static func sleep(sim: Sim, p: Person, args: Dictionary) -> Dictionary:
	if args.get("wake", false):
		if p.activity.get("verb", "") != "sleep":
			return SimSystem.fail("cannot")  # already up, or fainted
		_wake(sim, p, sim.clock.t)
		return SimSystem.done()
	if not p.is_awake():
		return SimSystem.fail("asleep")
	var lie: Dictionary = {"verb": "sleep", "since": sim.clock.t}
	if args.has("object"):
		var bed: String = args.object
		if sim.map.fixtures.get(bed, {}).get("kind", "") != "bed":
			return SimSystem.fail("cannot")
		if not sim.can_reach_fixture(p, bed):
			return SimSystem.fail("too_far")
		if sleeper(sim, bed) != null:
			return SimSystem.fail("in_use")
		lie.bed = bed
	p.activity = lie
	p.path.clear()
	sim.emit_event(&"slept", p.id)
	return SimSystem.done()


## Who is in this bed, or null.
static func sleeper(sim: Sim, bed: String) -> Person:
	for p: Person in sim.people.values():
		if p.alive and p.activity.get("bed", "") == bed:
			return p
	return null


static func faint(sim: Sim, p: Person, s: Dictionary, cause: String, now: float) -> void:
	var f: Dictionary = _n.faint
	var minutes: float = float(f.dying_minutes if s.sinking else f.minutes)
	var lie: Dictionary = {"verb": "faint", "since": now, "cause": cause, "until": now + minutes}
	if p.activity.has("bed"):
		lie.bed = p.activity.bed
	p.activity = lie
	p.path.clear()
	s.fainted_at = now
	sim.emit_event(&"fainted", p.id, {"cause": cause})


## People wake by themselves when rested, when hunger or thirst will not let them
## sleep, or when a faint has passed.
static func pass_time(sim: Sim, p: Person, s: Dictionary, now: float, _hours: float) -> void:
	match p.activity.get("verb", ""):
		"sleep":
			if float(p.needs.energy) >= 100.0 or _kept_awake(p, now):
				_wake(sim, p, now)
		"faint":
			if now >= float(p.activity.get("until", now)):
				p.needs.energy = maxf(float(p.needs.energy), float(_n.faint.energy_after))
				_wake(sim, p, now)


static func _kept_awake(p: Person, now: float) -> bool:
	var w: Dictionary = _n.wake
	if float(p.needs.energy) < float(w.energy) or now - float(p.activity.since) < float(w.after_min):
		return false
	return float(p.needs.hunger) < float(w.hunger_below) or float(p.needs.thirst) < float(w.thirst_below)


static func _wake(sim: Sim, p: Person, now: float) -> void:
	var slept: float = now - float(p.activity.since)
	p.activity = {}
	sim.emit_event(&"woke", p.id, {"slept_min": slept})
