class_name NpcWork extends RefCounted
## Going to work, breaks, days off, and looking for a job.

static var _d: Dictionary = Data.dict("npc")


static func _job(p: Person) -> Dictionary:
	return Data.dict("jobs").get(p.job, {})


## One day in seven, not the same day for two people who keep one place open.
static func takes_day_off(sim: Sim, p: Person, day: int) -> bool:
	if p.job == "" or (day + p.id) % int(_d.day.off_every) != 0:
		return false
	for o: Person in sim.living():
		if o != p and o.job == p.job and (day + o.id) % int(_d.day.off_every) != 0:
			return true
	return false


static func shift_now(sim: Sim, p: Person, before_h: float = 0.0) -> bool:
	var j: Dictionary = _job(p)
	return not j.is_empty() and sim.clock.between(float(j.from) - before_h, float(j.to) - 0.1)


## The middle of a long shift, when somebody else can mind the place.
static func on_break(sim: Sim, p: Person) -> bool:
	var h: float = sim.clock.hour()
	if h < float(_d.work.break_from) or h > float(_d.work.break_to):
		return false
	var j: Dictionary = _job(p)
	if h - float(j.from) < float(_d.work.break_after_h):
		return false
	var mates: int = 0
	for o: Person in sim.living():
		if o != p and o.job == p.job:
			mates += 1
			if o.place == p.place and o.activity.get("verb", "") == "work":
				return true
	return mates == 0 or h > float(_d.work.break_to) - 1.0


static func options(_n: NpcSystem, sim: Sim, p: Person, m: Dictionary, all: Array[Dictionary]) -> void:
	var ill: float = NpcMind.illness(p)
	if p.job == "":
		_seek_option(sim, p, m, all, ill)
		return
	if m.off or ill >= float(_d.care.rest_from) or p.health < 45.0:
		return
	var j: Dictionary = _job(p)
	var walk_h: float = NpcWalk.metres(p, sim.map.centre(j.place)) * 1.25 / float(Data.dict("body").walk_m_per_min) / 60.0
	if not shift_now(sim, p, walk_h + float(_d.day.work_early_h) - float(m.late_h)):
		return
	var score: float = 75.0
	if p.activity.get("verb", "") == "work" and on_break(sim, p) and (float(p.needs.thirst) < 62.0 or float(p.needs.hunger) < 66.0):
		score = 46.0
	all.append({"do": "work", "score": score})


## In the middle of a shift with nothing the matter there is nothing to weigh up.
static func keeps_on(n: NpcSystem, sim: Sim, p: Person) -> bool:
	return p.activity.get("verb", "") == "work" and p.place == _job(p).get("place", "") and shift_now(sim, p) and n.funerals.is_empty() \
		and float(p.needs.hunger) > 35.0 and float(p.needs.thirst) > float(_d.needs.drink.soon) and float(p.needs.energy) > float(_d.day.nap_below) \
		and float(p.needs.hygiene) > float(_d.needs.wash.must) and p.conditions.is_empty() and p.health > 50.0 and not on_break(sim, p)


static func _seek_option(sim: Sim, p: Person, m: Dictionary, all: Array[Dictionary], ill: float) -> void:
	if p.age < 18.0 or p.age >= 60.0 or ill > 10.0 or p.health < 75.0 or not sim.clock.between(7.0, 12.0):
		return
	if not _best_opening(sim, p, m).is_empty():
		var need: float = clampf((float(_d.money.needs_job_below) - p.money) / 20.0, 0.0, 30.0)
		all.append({"do": "seek", "score": 40.0 + need})


## The notice they like best among the places with room for one more.
static func _best_opening(sim: Sim, _p: Person, m: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var most: float = 0.0
	for place: String in ["market", "tea_stall", "farm", "clinic"]:
		for v: Dictionary in sim.system(&"economy").call("vacancies", sim, place):
			var worth: float = float(v.wage_per_hour) + (40.0 if m.get("wish", "") == v.job else 0.0) + (12.0 if _nobody_works(sim, v.job) else 0.0)
			if worth > most and NpcMind.ready(sim, m, "job_" + place):
				most = worth
				best = v.merged({"place": place})
	return best


static func _nobody_works(sim: Sim, job: String) -> bool:
	for p: Person in sim.living():
		if p.job == job:
			return false
	return true


static func seek(_n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	if not t.has("place"):
		var v: Dictionary = _best_opening(sim, p, m)
		if v.is_empty():
			return false
		t.place = v.place
		t.spot = _post(sim, p, v.place)
	if not NpcWalk.go(sim, p, t.spot):
		return true
	var r: Dictionary = sim.submit(p.id, &"work", {})
	if r.ok:
		m.late_h = 0.0
		return false
	if r.why == "closed" and int(t.get("waited", 0)) < 8:
		t.waited = int(t.get("waited", 0)) + 1
		NpcMind.wait(sim, m, 10.0)
		return true
	NpcMind.cool(sim, m, "job_" + String(t.place), 3.0 * Clock.per_day())
	return false


## A place to stand at work: at the stalls, in the field, by the desk.
static func _post(sim: Sim, p: Person, place: String) -> Vector3:
	var spots: Array[Vector3] = []
	for f: String in sim.map.fixtures:
		if sim.map.fixtures[f].place == place and sim.map.fixtures[f].kind in ["stall", "field", "desk", "stove", "counter"]:
			spots.append(sim.map.fixtures[f].pos)
	if spots.is_empty():
		return NpcWalk.wander_spot(sim, p, place)
	var at: Vector3 = spots[sim.rng.randi_range(0, spots.size() - 1)]
	return NpcWalk.spot(sim, p, at, 0.0 if place in ["tea_stall", "clinic"] else sim.rng.randf_range(1.0, 1.7))


static func work(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	var j: Dictionary = _job(p)
	if j.is_empty() or not shift_now(sim, p, 1.5):
		return false
	var working: bool = p.activity.get("verb", "") == "work"
	if p.place == j.place and _will_not_serve(n, sim, p, m, working):
		return true
	if working and sim.clock.t < float(t.get("move_at", 0.0)):
		NpcMind.wait(sim, m, 3.0)
		return true
	if not t.has("spot") or working:
		t.spot = _post(sim, p, j.place)
		var s: Array = _d.work.stretch_min
		t.move_at = sim.clock.t + sim.rng.randf_range(float(s[0]), float(s[1]))
		t.shift_at = sim.clock.t
	if not NpcWalk.go(sim, p, t.spot):
		return true
	var r: Dictionary = sim.submit(p.id, &"work", {})
	if r.ok:
		if not working and int(m.get("came", -1)) != sim.clock.day():
			m.came = sim.clock.day()
			if sim.clock.hour() > float(j.from) + 0.4:
				NpcTalk.murmur(n, sim, p, "own.late")
		NpcMind.wait(sim, m, 3.0)
		return true
	if r.why == "closed":
		NpcMind.wait(sim, m, 4.0)
		return sim.clock.hour() < float(j.from)
	NpcMind.cool(sim, m, "work", 120.0)
	return false


## Somebody they know to be a thief stands at the stalls: they fold their arms
## and stop serving until he is gone, or until they have had enough of it.
static func _will_not_serve(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, working: bool) -> bool:
	if _job(p).payer not in ["shop:market", "shop:tea_stall"]:
		return false
	if m.has("refusing"):
		var thief: Person = sim.person(m.refusing)
		if sim.clock.t < float(m.refuse_until) and thief != null and thief.place == p.place and sim.near(p, thief.pos, float(_d.work.refuse_m) + 2.0):
			NpcMind.wait(sim, m, 1.0)
			return true
		NpcMind.cool(sim, m, "serve_%d" % int(m.refusing), 45.0 if sim.clock.t >= float(m.refuse_until) else 5.0)
		m.erase("refusing")
		return false
	if not working:
		return false
	for o: Person in sim.living():
		if o == p or o.place != p.place or not sim.near(p, o.pos, float(_d.work.refuse_m)) or not NpcMind.ready(sim, m, "serve_%d" % o.id):
			continue
		if not is_thief(sim, p, o.id):
			continue
		m.refusing = o.id
		m.refuse_until = sim.clock.t + float(_d.work.refuse_min)
		sim.submit(p.id, &"work", {"stop": true})
		NpcTalk.soon(n, sim, p, o, "refuse.sale")
		sim.submit(p.id, &"gesture", {"kind": "shake_head", "to": o.id})
		NpcMind.wait(sim, m, 1.0)
		return true
	return false


## What this person knows, not what is true.
static func is_thief(sim: Sim, p: Person, who: int) -> bool:
	var bad: Dictionary = NpcMemory.worst(sim, p, who)
	return not bad.is_empty() and bad.what != "insulted" and NpcMemory.now(sim, bad) < float(_d.work.refuse_feeling)
