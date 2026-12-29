extends RefCounted
## Paying to be treated. The clinic is open only while someone who works there
## is really there at work: no doctor is assumed. Whoever asks pays. The one
## treated is the sickest of them and the people of their home standing with them.

const Body: GDScript = preload("res://sim/needs/body.gd")

static var _ill: Dictionary = Data.dict("illness")


static func visit(sim: Sim, needs: SimSystem, actor: Person) -> Dictionary:
	var d: Dictionary = _ill.clinic
	if actor.place != String(d.place):
		return SimSystem.fail("not_here")
	if not is_open(sim):
		return SimSystem.fail("closed")
	var patient: Person = _sickest(sim, actor, d)
	if patient == null:
		return SimSystem.fail("not_needed")
	if not sim.pay(actor.key(), d.account, int(d.fee), "treatment"):
		return SimSystem.fail("no_money")

	var s: Dictionary = needs.call("inner", patient)
	var worst: String = ""
	var most: float = -1.0
	for c: Dictionary in patient.conditions:
		if c.severity > most:
			most = c.severity
			worst = c.id
		c.treated_until = sim.clock.t + float(d.days) * Clock.per_day()
		c.severity = maxf(float(c.severity) - float(d.at_once), float(_ill.trace))
	patient.needs.thirst = maxf(float(patient.needs.thirst), float(d.fluids))
	s.water = maxf(float(s.water), float(d.fluids))
	patient.needs.hunger = maxf(float(patient.needs.hunger), float(d.meal))
	s.food = minf(float(s.food) + float(d.store_food), 100.0)
	sim.emit_event(&"treated", patient.id, {"condition": worst, "fee": int(d.fee), "paid_by": actor.id})
	return SimSystem.done({"patient": patient.id, "condition": worst, "fee": int(d.fee)})


static func is_open(sim: Sim) -> bool:
	var d: Dictionary = _ill.clinic
	if not sim.clock.between(float(d.open), float(d.close)):
		return false
	for p: Person in sim.people.values():
		if p.alive and p.place == String(d.place) and p.activity.get("verb", "") == "work" and p.job != "" and Data.dict("jobs")[p.job].place == d.place:
			return true
	return false


static func _sickest(sim: Sim, actor: Person, d: Dictionary) -> Person:
	var out: Person = null
	var most: float = 0.0
	for p: Person in sim.people.values():
		if not p.alive or (p != actor and (p.home != actor.home or p.place != actor.place or not sim.near(actor, p.pos, float(d.with_m)))):
			continue
		for c: Dictionary in p.conditions:
			if c.severity > most and _worth_treating(sim, c, d):
				most = c.severity
				out = p
	return out


## Not needed while an earlier treatment still has most of its time to run.
static func _worth_treating(sim: Sim, c: Dictionary, d: Dictionary) -> bool:
	return c.severity >= float(d.least_severity) and float(c.treated_until) - sim.clock.t < (float(d.days) - float(d.again_before_days)) * Clock.per_day()
