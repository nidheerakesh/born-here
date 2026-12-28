extends RefCounted
## Taking a job, the hours really worked, wages, and losing the job.

## {person_id: {job, standing, min, good, hired}}. `min` and `good` are for today.
var staff: Dictionary = {}
## Wages earned but not paid yet: {person_id: {payer: rupees}}.
var owed: Dictionary = {}
## Minutes of work not yet turned into wages: {person_id: minutes}.
var unpaid_min: Dictionary = {}
## Good work done since the start, in minutes, by job. Supply turns it into goods.
var effort: Dictionary = {}
## The day someone lost a job: {person_id: {job: day}}.
var fired: Dictionary = {}


static func rules() -> Dictionary:
	return Data.dict("shops").work


static func all() -> Dictionary:
	return Data.dict("jobs")


func work(sim: Sim, p: Person, stop: bool) -> Dictionary:
	if stop:
		if p.job == "":
			return SimSystem.fail("no_job")
		if p.activity.get("verb", "") == "work":
			p.activity = {}
		return SimSystem.done({"job": p.job, "paid": _pay(sim, p, all()[p.job])})
	var job: String = p.job if p.job != "" else _opening_for(sim, p)
	if job == "":
		return SimSystem.fail("no_job")
	var j: Dictionary = all()[job]
	if p.place != j.place:
		return SimSystem.fail("not_here")
	if not sim.clock.between(float(j.from), float(j.to)):
		return SimSystem.fail("closed")
	if too_ill(p):
		return SimSystem.fail("too_ill")
	var hired: bool = p.job == ""
	if hired:
		p.job = job
		staff[p.id] = _new_record(job, sim.clock.day())
	if p.activity.get("verb", "") != "work":
		p.activity = {"verb": "work", "since": sim.clock.t, "job": job}
	return SimSystem.done({"job": job, "hired": hired, "wage_per_hour": j.wage_per_hour})


## Free places to work here: [{job, name, wage_per_hour, from, to, free}].
func vacancies(sim: Sim, place: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for job: String in all():
		var j: Dictionary = all()[job]
		if j.place != place:
			continue
		var free: int = int(j.positions)
		for p: Person in sim.living():
			free -= 1 if p.job == job else 0
		if free > 0:
			out.append({"job": job, "name": j.name, "wage_per_hour": j.wage_per_hour, "from": j.from, "to": j.to, "free": free})
	return out


func _opening_for(sim: Sim, p: Person) -> String:
	if p.age < float(rules().min_age):
		return ""
	for v: Dictionary in vacancies(sim, p.place):
		var day: int = fired.get(p.id, {}).get(v.job, -1000)
		if sim.clock.day() - day >= int(rules().rehire_days):
			return v.job
	return ""


static func too_ill(p: Person) -> bool:
	if p.health < float(rules().too_ill_health):
		return true
	for c: Dictionary in p.conditions:
		if float(c.get("severity", 0.0)) >= float(rules().too_ill_severity):
			return true
	return false


## 0 to 1. Tired, hungry or ill people get less done.
static func quality(p: Person) -> float:
	var r: Dictionary = rules()
	var e: float = clampf(float(p.needs.get("energy", 100.0)) / float(r.good_energy), 0.0, 1.0)
	var h: float = clampf(p.health / float(r.good_health), 0.0, 1.0)
	var f: float = clampf(float(p.needs.get("hunger", 100.0)) / float(r.good_hunger), 0.0, 1.0)
	return minf(minf(e, h), 0.5 + 0.5 * f)


## Counts the minute that just passed, then ends the shifts that end now.
func minute(sim: Sim, m: int) -> void:
	var now: int = m % int(Clock.per_day())
	for p: Person in sim.living():
		if p.activity.get("verb", "") != "work":
			continue
		var j: Dictionary = all().get(p.job, {})
		if j.is_empty() or p.place != j.place or now <= float(j.from) * 60.0 or now > float(j.to) * 60.0 or too_ill(p):
			p.activity = {}
			continue
		var s: Dictionary = _record(p)
		var q: float = quality(p)
		s.min += 1
		s.good += q
		unpaid_min[p.id] = int(unpaid_min.get(p.id, 0)) + 1
		effort[p.job] = float(effort.get(p.job, 0.0)) + q
	for job: String in all():
		if now == roundi(float(all()[job].to) * 60.0):
			_close(sim, job, m / int(Clock.per_day()))


func _new_record(job: String, day: int) -> Dictionary:
	return {"job": job, "standing": float(rules().standing_start), "min": 0, "good": 0.0, "hired": day}


func _record(p: Person) -> Dictionary:
	if not staff.has(p.id) or staff[p.id].job != p.job:
		staff[p.id] = _new_record(p.job, -1)
	return staff[p.id]


func _close(sim: Sim, job: String, day: int) -> void:
	var j: Dictionary = all()[job]
	for id: int in owed.keys():
		if owed[id].has(j.payer) and sim.person(id).alive and sim.person(id).job != job:
			_pay(sim, sim.person(id), j)
	for p: Person in sim.living():
		if p.job != job:
			continue
		if p.activity.get("verb", "") == "work":
			p.activity = {}
		_pay(sim, p, j)
		_judge(sim, p, j, day)


## Pays whole rupees for the minutes worked, and any wages still owed.
func _pay(sim: Sim, p: Person, j: Dictionary) -> int:
	var due: int = 0
	if p.job != "" and all()[p.job] == j:
		var earned: int = floori(float(unpaid_min.get(p.id, 0)) * float(j.wage_per_hour) / 60.0)
		unpaid_min[p.id] = maxi(0, int(unpaid_min.get(p.id, 0)) - ceili(earned * 60.0 / float(j.wage_per_hour)))
		due = earned
	due += int(owed.get(p.id, {}).get(j.payer, 0))
	if due <= 0:
		return 0
	if sim.pay(j.payer, p.key(), due, "wage"):
		if owed.has(p.id):
			owed[p.id].erase(j.payer)
			if owed[p.id].is_empty():
				owed.erase(p.id)
		sim.emit_event(&"paid", p.id, {"amount": due, "why": "wage", "from": j.payer, "to": p.key()})
		return due
	if not owed.has(p.id):
		owed[p.id] = {}
	owed[p.id][j.payer] = due
	sim.emit_event(&"unpaid", p.id, {"amount": due, "why": "wage", "from": j.payer, "to": p.key()})
	return 0


## How the day went decides whether they keep the job.
func _judge(sim: Sim, p: Person, j: Dictionary, day: int) -> void:
	var r: Dictionary = rules()
	var s: Dictionary = _record(p)
	var part: float = float(s.min) / ((float(j.to) - float(j.from)) * 60.0)
	var good: float = float(s.good) / maxf(float(s.min), 1.0)
	s.min = 0
	s.good = 0.0
	var why: String = ""
	if part < float(r.came_at_all):
		why = "absent_ill" if too_ill(p) else "absent"
	elif part < float(r.enough_of_shift):
		why = "half_shift"
	elif good < float(r.poor_below):
		why = "poor"
	if s.hired == day and why in ["absent", "half_shift"]:
		return  # started late on the first day
	s.standing = minf(100.0, float(s.standing) + float(r[why if why != "" else "present"]))
	if s.standing <= 0.0:
		_lose(sim, p, day, {"absent": "absent", "absent_ill": "ill", "half_shift": "absent"}.get(why, "poor_work"))


func _lose(sim: Sim, p: Person, day: int, why: String) -> void:
	var job: String = p.job
	if not fired.has(p.id):
		fired[p.id] = {}
	fired[p.id][job] = day
	leave(p)
	sim.emit_event(&"lost_job", p.id, {"amount": 0, "why": why, "job": job})


func leave(p: Person) -> void:
	p.job = ""
	staff.erase(p.id)
	unpaid_min.erase(p.id)
	if p.activity.get("verb", "") == "work":
		p.activity = {}


## The dead leave their place to someone else.
func died(p: Person) -> void:
	leave(p)
	owed.erase(p.id)
