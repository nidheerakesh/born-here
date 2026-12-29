extends SimSystem
## The body: needs, illness, sleep, the clinic and death. This file answers the
## verbs and keeps time. The rules are in the other files of this folder.
##
## Each person is brought up to date once every step_min game minutes, at their
## own moment, so a tick never has everybody's work in it and the result does
## not depend on the length of a tick.

const Body: GDScript = preload("res://sim/needs/body.gd")
const Illness: GDScript = preload("res://sim/needs/illness.gd")
const Food: GDScript = preload("res://sim/needs/food.gd")
const Rest: GDScript = preload("res://sim/needs/rest.gd")
const Clinic: GDScript = preload("res://sim/needs/clinic.gd")
const Mood: GDScript = preload("res://sim/needs/mood.gd")
const Rescue: GDScript = preload("res://sim/needs/rescue.gd")
const Vital: GDScript = preload("res://sim/needs/vital.gd")
## Time is counted in tenths of a minute here, the shortest tick there is.
const TENTHS: float = 10.0

static var _n: Dictionary = Data.dict("needs")

## What bodies remember that is not on a Person, by person id.
var _inner: Dictionary = {}
var _every: int = roundi(float(_n.step_min) * TENTHS)


func verbs() -> Array[StringName]:
	return [&"eat", &"drink", &"use", &"sleep", &"visit_clinic"]


func setup(sim: Sim) -> void:
	for p: Person in sim.living():
		for c: Dictionary in p.conditions:
			Illness.adopt(sim, p, c)


# --- For other systems ---

## Makes someone ill or hurt. Kinds are in data/illness.json, severity is 0 to 100.
func harm(sim: Sim, p: Person, id: String, severity: float, why: String) -> void:
	if p != null and p.alive and severity > 0.0:
		Illness.harm(sim, p, inner(p), id, severity, why, sim.clock.t)


## Hidden state of a body: stores of food and water, the stomach, and so on.
func inner(p: Person) -> Dictionary:
	if not _inner.has(p.id):
		_inner[p.id] = Body.fresh()
	return _inner[p.id]


# --- The system ---

func apply(sim: Sim, actor: Person, verb: StringName, args: Dictionary) -> Dictionary:
	match verb:
		&"eat": return Food.eat(sim, self, actor, args)
		&"drink": return Food.drink(sim, self, actor, args)
		&"use": return _wash(sim, actor, args)
		&"sleep": return Rest.sleep(sim, actor, args)
		&"visit_clinic": return Clinic.visit(sim, self, actor)
	return not_mine()


func step(sim: Sim, game_min: float) -> void:
	var end: int = _tenth(sim.clock.t)
	var from: int = _tenth(sim.clock.t - game_min)
	while from < end:
		var span: int = mini(end - from, _every)
		var due: Array[Vector2i] = []
		for id: int in sim.people:
			var wait: int = posmod(id * 7 - from - 1, _every)
			if wait < span:
				due.append(Vector2i(wait, id))
		if due.size() > 1:
			due.sort()
		for d: Vector2i in due:
			var p: Person = sim.people[d.y]
			if p.alive:
				_live(sim, p, float(from + 1 + d.x) / TENTHS)
		from += span


## Rounds the same way for the end of one tick and the start of the next, also
## when a tick ends half way between two tenths.
func _tenth(t: float) -> int:
	return roundi(t * TENTHS + 0.001)


func on_event(sim: Sim, e: Dictionary) -> void:
	Mood.feel(sim, self, e)
	if e.type == &"paid" and e.data.get("why", "") == "wage":
		var p: Person = sim.person(e.actor)
		if p != null and float(inner(p).bill) > 0.0:
			Rescue.on_paid(sim, p, inner(p), int(e.data.amount))


func to_dict() -> Dictionary:
	return {"inner": _inner.duplicate(true)}


func from_dict(d: Dictionary) -> void:
	_inner = (d.get("inner", {}) as Dictionary).duplicate(true)


func _live(sim: Sim, p: Person, now: float) -> void:
	var s: Dictionary = inner(p)
	var hours: float = float(_every) / TENTHS / 60.0
	Body.pass_time(sim, p, s, now, hours)
	Mood.pass_time(sim, self, p, s, now, hours)
	Illness.pass_time(sim, p, s, now, hours)
	Vital.pass_time(sim, p, s, now, hours)
	Rest.pass_time(sim, p, s, now, hours)
	Rescue.pass_time(sim, p, s, now)


func _wash(sim: Sim, actor: Person, args: Dictionary) -> Dictionary:
	if args.has("item") or sim.map.fixtures.get(String(args.object), {}).get("kind", "") != "tap":
		return not_mine()
	if not sim.can_reach_fixture(actor, args.object):
		return fail("too_far")
	Body.add(actor, "hygiene", float(_n.hygiene.wash))
	inner(actor).wet_until = sim.clock.t + float(_n.temp.wet_min)
	return done()
