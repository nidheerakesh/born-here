extends RefCounted
## Health, fainting and death. Health only ever falls through a condition that
## shows, and nobody dies before the warning time is over and they have fainted.

const Body: GDScript = preload("res://sim/needs/body.gd")
const Illness: GDScript = preload("res://sim/needs/illness.gd")
const Rest: GDScript = preload("res://sim/needs/rest.gd")

static var _n: Dictionary = Data.dict("needs")
static var _ill: Dictionary = Data.dict("illness")


static func pass_time(sim: Sim, p: Person, s: Dictionary, now: float, hours: float) -> void:
	var g: Dictionary = _n.grave
	var worst: Dictionary = {}
	var harm: float = 0.0
	var most: float = 0.0
	for c: Dictionary in p.conditions:
		var h: float = harm_per_day(p, c)
		harm += h
		if h > most:
			most = h
			worst = c
	p.health = clampf(p.health + (healing_per_day(p) - harm) * hours / 24.0, 0.0, 100.0)

	if p.health < float(g.below) and float(s.grave_since) < 0.0:
		s.grave_since = now
	elif p.health > float(g.over):
		s.grave_since = -1.0
	if p.health > 0.0:
		_faint_if_weak(sim, p, s, now)
	elif _may_die(s, worst, g, now):
		die(sim, p, worst.id)
	else:
		p.health = 1.0  # hanging on
		if p.activity.get("verb", "") != "faint" and float(s.fainted_at) < float(s.grave_since):
			Rest.faint(sim, p, s, worst.get("id", "weak"), now)


static func healing_per_day(p: Person) -> float:
	var h: Dictionary = _n.health
	var well: float = minf(float(p.needs.hunger) / float(h.food_enough), float(p.needs.thirst) / float(h.water_enough))
	well = minf(well, float(p.needs.energy) / float(h.energy_enough))
	return float(h.heal_per_day) * clampf(well, 0.0, 1.0) / Body.frailty(p)


## Mild illness does no lasting harm. Above that it grows faster than severity does.
static func harm_per_day(p: Person, c: Dictionary) -> float:
	var all: Dictionary = _ill
	var over: float = float(c.severity) - float(all.harm_from)
	if over <= 0.0:
		return 0.0
	return float(all.conditions[c.id].harm_per_day) * pow(over / (100.0 - float(all.harm_from)), float(all.harm_curve)) * Body.frailty(p)


static func _may_die(s: Dictionary, worst: Dictionary, g: Dictionary, now: float) -> bool:
	if worst.is_empty() or float(worst.seen_since) < 0.0 or float(s.grave_since) < 0.0:
		return false
	var warned: float = now - maxf(float(worst.seen_since), float(s.grave_since))
	return warned >= float(g.warning_min) and float(s.fainted_at) >= float(s.grave_since) and now - float(s.fainted_at) >= float(g.after_faint_min)


static func _faint_if_weak(sim: Sim, p: Person, s: Dictionary, now: float) -> void:
	if not p.is_awake():
		return
	var f: Dictionary = _n.faint
	if float(p.needs.energy) <= 0.0:
		Rest.faint(sim, p, s, "tired", now)
		Illness.harm(sim, p, s, "exhaustion", float(_n.energy.tired_severity), "tired", now)
		return
	if float(s.fainted_at) >= 0.0 and now - float(s.fainted_at) < float(f.again_after_min):
		return
	var why: String = "weak" if p.health < float(f.health_below) else ""
	for c: Dictionary in p.conditions:
		if "faint" in c.signs or (why == "weak" and not c.signs.is_empty()):
			why = c.id
	if why != "":
		Rest.faint(sim, p, s, why, now)


static func die(sim: Sim, p: Person, cause: String) -> void:
	p.health = 0.0
	p.alive = false
	p.path.clear()
	p.running = false
	p.activity = {}
	for i: Item in sim.carried(p.id):
		sim.move_item(i, Sim.at_place(p.place, p.pos))
	sim.emit_event(&"died", p.id, {"cause": cause})
