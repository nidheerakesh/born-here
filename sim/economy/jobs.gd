extends RefCounted
## Taking a job, the hours really worked, wages, and losing the job.

const Practice: GDScript = preload("res://sim/economy/practice.gd")

## {person_id: {job, standing, min, good, ill, nursed, pace, hired}}. Minutes at work, the
## same weighed by how well it went, and minutes of the shift too ill to work are
## for today. `pace` is how well they work right now.
var staff: Dictionary = {}
## Wages earned but not paid yet: {person_id: {payer: coins}}.
var owed: Dictionary = {}
## Minutes of work not yet turned into wages: {person_id: minutes}.
var unpaid_min: Dictionary = {}
## Good work done since the start, in minutes, by job. Supply turns it into goods.
var effort: Dictionary = {}
## The day someone lost a job: {person_id: {job: day}}.
var fired: Dictionary = {}
## The jobs each person did today: {person_id: {job: true}}. They do not fade.
var practised: Dictionary = {}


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
	var job: String = p.job
	if job == "" or p.place != all()[job].place:
		job = _opening_for(sim, p)
	if job == "":
		return SimSystem.fail("no_job" if p.job == "" else "not_here")
	var j: Dictionary = all()[job]
	if not sim.clock.between(float(j.from), float(j.to)):
		return SimSystem.fail("closed")
	if too_ill(p):
		return SimSystem.fail("too_ill")
	var hired: bool = p.job != job
	if hired:
		if p.job != "":
			_pay(sim, p, all()[p.job])
			leave(p)
		p.job = job
		staff[p.id] = _new_record(job, sim.clock.day())
		sim.emit_event(&"got_job", p.id, {"job": job, "wage_per_hour": Practice.wage(p, job)})
	p.path.clear()  # nobody is paid while walking away
	if p.activity.get("verb", "") != "work":
		p.activity = {"verb": "work", "since": sim.clock.t, "job": job}
	_record(p).pace = quality(p) * Practice.pace(p, job)
	return SimSystem.done({"job": job, "hired": hired, "wage_per_hour": Practice.wage(p, job)})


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
	if p.activity.get("verb", "") == "nursed":
		return true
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
	return minf(minf(e, h), lerpf(float(r.starved_pace), 1.0, f))


## Counts the time really worked in this tick.
func tick(sim: Sim, game_min: float) -> void:
	var now: float = sim.clock.minute_of_day()
	for p: Person in sim.people.values():
		if p.activity.get("verb", "") != "work" or not p.alive or p.job == "":
			continue
		var j: Dictionary = all()[p.job]
		var t: float = minf(now, float(j.to) * 60.0) - maxf(now - game_min, float(j.from) * 60.0)
		if t <= 0.0 or p.place != j.place:
			continue
		var s: Dictionary = _record(p)
		var good: float = t * float(s.pace)
		s.min += t
		s.good += good
		unpaid_min[p.id] = float(unpaid_min.get(p.id, 0.0)) + t
		effort[p.job] = float(effort.get(p.job, 0.0)) + good
		Practice.learn(p, p.job, t)
		if not practised.has(p.id):
			practised[p.id] = {}
		practised[p.id][p.job] = true


## Looks at how everyone at work is doing, then ends the shifts that end now.
func minute(sim: Sim, m: int) -> void:
	var now: int = m % int(Clock.per_day())
	for p: Person in sim.living():
		if p.job == "":
			continue
		var j: Dictionary = all()[p.job]
		var on_shift: bool = now > float(j.from) * 60.0 and now <= float(j.to) * 60.0
		var ill: bool = on_shift and too_ill(p)
		if ill:
			_record(p).ill += 1.0
			_record(p).nursed = _record(p).nursed or p.activity.get("verb", "") == "nursed"
		if p.activity.get("verb", "") == "work":
			if on_shift and not ill and p.place == j.place:
				_record(p).pace = quality(p) * Practice.pace(p, p.job)
			else:
				p.activity = {}
	if now == 0:
		for p: Person in sim.living():
			Practice.fade(p, practised.get(p.id, {}))
		practised.clear()
	for job: String in all():
		if now == roundi(float(all()[job].to) * 60.0):
			_close(sim, job, m / int(Clock.per_day()))


func _new_record(job: String, day: int) -> Dictionary:
	return {"job": job, "standing": float(rules().standing_start), "min": 0.0, "good": 0.0, "ill": 0.0, "nursed": false, "pace": 1.0, "hired": day}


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


## Pays whole coins for the minutes worked, and any wages still owed.
func _pay(sim: Sim, p: Person, j: Dictionary) -> int:
	var due: int = 0
	var earned: int = 0
	if p.job != "" and all()[p.job] == j:
		var rate: float = Practice.wage(p, p.job) / 60.0
		earned = floori(float(unpaid_min.get(p.id, 0.0)) * rate + 0.0001)
		unpaid_min[p.id] = maxf(0.0, float(unpaid_min.get(p.id, 0.0)) - earned / rate)
	due = earned + int(owed.get(p.id, {}).get(j.payer, 0))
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
	if earned > 0:  # asking again for the same money is not news
		sim.emit_event(&"unpaid", p.id, {"amount": due, "why": "wage", "from": j.payer, "to": p.key()})
	return 0


## How the day went decides whether they keep the job.
func _judge(sim: Sim, p: Person, j: Dictionary, day: int) -> void:
	var r: Dictionary = rules()
	var s: Dictionary = _record(p)
	var full: float = (float(j.to) - float(j.from)) * 60.0
	var part: float = float(s.min) / full
	var good: float = float(s.good) / maxf(float(s.min), 1.0)
	var was_ill: bool = float(s.ill) > 0.0
	# Waking up at the clinic excuses the whole day, however short the rest of the shift.
	var excused: bool = s.nursed or (was_ill and part + float(s.ill) / full >= float(r.enough_of_shift))
	s.min = 0.0
	s.good = 0.0
	s.ill = 0.0
	s.nursed = false
	var why: String = ""
	if part < float(r.came_at_all):
		why = "absent"
	elif part < float(r.enough_of_shift):
		why = "half_shift"
	elif good < float(r.poor_below):
		why = "poor"
	if (excused and why in ["absent", "half_shift"]) or (was_ill and why == "poor"):
		why = "absent_ill"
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


## Wages up to the last hour are paid first. What the employer cannot pay is
## owed to the heir instead. The place at work is free for someone else.
func died(sim: Sim, p: Person, heir: Person) -> void:
	if p.job != "":
		_pay(sim, p, all()[p.job])
	for job: String in all():
		if owed.get(p.id, {}).has(all()[job].payer):
			_pay(sim, p, all()[job])
	if owed.has(p.id) and heir != null:
		var theirs: Dictionary = owed.get(heir.id, {})
		for payer: String in owed[p.id]:
			theirs[payer] = int(theirs.get(payer, 0)) + int(owed[p.id][payer])
		owed[heir.id] = theirs
	owed.erase(p.id)
	leave(p)
