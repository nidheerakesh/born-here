extends RefCounted
## Health, fainting and death. Health only ever falls through a condition that
## shows, and nobody dies before the warning time is over and they have fainted.

const Body: GDScript = preload("res://sim/needs/body.gd")
const Illness: GDScript = preload("res://sim/needs/illness.gd")
const Rescue: GDScript = preload("res://sim/needs/rescue.gd")
const Rest: GDScript = preload("res://sim/needs/rest.gd")

static var _n: Dictionary = Data.dict("needs")
static var _ill: Dictionary = Data.dict("illness")


static func pass_time(sim: Sim, p: Person, s: Dictionary, now: float, hours: float) -> void:
	if p.activity.get("verb", "") == "nursed":
		return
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
	var change: float = healing_per_day(p) - harm
	p.health = clampf(p.health + change * hours / 24.0, 0.0, 100.0)
	s.sinking = p.health < float(_n.faint.dying_below) and change < -float(_n.faint.dying_loses_per_day)

	_mark_collapse(p, s, g, now)
	if p.health > 0.0:
		_faint_if_weak(sim, p, s, now)
	elif _may_die(s, worst, g, now):
		if p.is_player:
			Rescue.nurse(sim, p, s, worst.id, now)
		else:
			die(sim, p, worst.id)
	else:
		p.health = float(g.hanging_on)
		if p.activity.get("verb", "") != "faint" and float(s.fainted_at) < float(s.grave_since):
			Rest.faint(sim, p, s, worst.get("id", "weak"), now)


## When the present collapse began. Someone who picks up and then falls again is
## in a new one, and the warning starts over.
static func _mark_collapse(p: Person, s: Dictionary, g: Dictionary, now: float) -> void:
	if float(s.grave_since) >= 0.0:
		s.grave_low = minf(float(s.grave_low), p.health)
		if p.health > float(g.over) or p.health > float(s.grave_low) + float(g.risen):
			s.grave_since = -1.0
	if float(s.grave_since) < 0.0 and p.health < float(g.below):
		s.grave_since = now
		s.grave_low = p.health


static func healing_per_day(p: Person) -> float:
	var h: Dictionary = _n.health
	var well: float = minf(float(p.needs.hunger) / float(h.food_enough), float(p.needs.thirst) / float(h.water_enough))
	well = minf(well, float(p.needs.energy) / float(h.energy_enough))
	return float(h.heal_per_day) * clampf(well, 0.0, 1.0) / Body.frailty(p)


## Mild illness does no lasting harm. Above that it grows faster than severity does.
static func harm_per_day(p: Person, c: Dictionary) -> float:
	var kind: Dictionary = _ill.conditions[c.id]
	var over: float = float(c.severity) - float(_ill.harm_from)
	if over <= 0.0 or p.health <= float(kind.get("weakens_to", -1.0)):
		return 0.0
	# Thirst and hunger stop doing harm as soon as they are met.
	var eased: float = minf(float(p.needs[kind.eased_by]) / float(kind.eased_at), 1.0) if kind.has("eased_by") else 0.0
	return (1.0 - eased) * float(kind.harm_per_day) * pow(over / (100.0 - float(_ill.harm_from)), float(_ill.harm_curve)) * Body.frailty(p)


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
		if Illness.having(p, "exhaustion").is_empty():
			Illness.harm(sim, p, s, "exhaustion", float(_n.energy.tired_severity), "tired", now)
		return
	if float(s.fainted_at) >= 0.0 and now - float(s.fainted_at) < float(f.dying_again_min if s.sinking else f.again_after_min):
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
