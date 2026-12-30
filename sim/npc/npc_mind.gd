class_name NpcMind extends RefCounted
## One moment in one mind: go on with what they were doing, or choose what to do
## next by what the body, the day and the people around them call for.
##
## A task is {do, score, since, ...}. Each kind has one function, which returns
## true while there is more to do.

static var _d: Dictionary = Data.dict("npc")


static func fresh() -> Dictionary:
	return {
		"task": {}, "hold": 0.0, "look_at": 0.0, "cool": {}, "day": -1, "bed_at": 0.0, "wake_at": 0.0, "off": false, "late_h": 0.0,
		"said": [], "talked": {}, "greeted": {}, "invite": {}, "fun_done": 0.0, "plan": [], "eaten": 0.0, "recalled": 0, "spoken": {}, "waiting": {},
	}


static func think(n: NpcSystem, sim: Sim, p: Person) -> void:
	var m: Dictionary = n.mind(p)
	var now: float = sim.clock.t
	match p.activity.get("verb", ""):
		"faint", "nursed":
			m.task = {}
			return
		"sleep":
			NpcBody.asleep(n, sim, p, m)
			return
	if now > float(m.wake_at) - float(_d.day.early_most_min) and now < float(m.wake_at) and float(p.needs.energy) > 98.0:
		m.wake_at = now  # slept out, so the day begins early
	if int(m.day) < 0 or now > float(m.wake_at) + 60.0 and int(m.day) != sim.clock.day() and sim.clock.hour() > 4.0:
		plan_day(n, sim, p, m)
	if not p.path.is_empty():
		if int(now) % 2 == 0:
			NpcTalk.pass_by(n, sim, p, m)
		return
	if int(now) % 3 == p.id % 3:
		NpcTalk.meet(n, sim, p, m)
	if now < float(m.hold):
		return
	if m.task.is_empty() or now >= float(m.look_at):
		_look_up(n, sim, p, m)
	if m.task.is_empty():
		return
	if not _go_on(n, sim, p, m, m.task):
		end(sim, p, m)


static func _go_on(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	match t.do:
		"home": return NpcBody.potter(n, sim, p, m, t)
		"stroll": return NpcBody.stroll(n, sim, p, m, t)
		"sleep": return NpcBody.sleep(n, sim, p, m, t)
		"rest": return NpcBody.rest(n, sim, p, m, t)
		"drink": return NpcBody.drink(n, sim, p, m, t)
		"wash": return NpcBody.wash(n, sim, p, m, t)
		"eat": return NpcMeal.eat(n, sim, p, m, t)
		"scraps": return NpcMeal.scraps(sim, p, m)
		"cook": return NpcCook.cook(n, sim, p, m, t)
		"stove": return NpcCook.stove_off(n, sim, p, m, t)
		"shop": return NpcShop.shop(n, sim, p, m, t)
		"stow": return NpcShop.stow(n, sim, p, m, t)
		"cafe": return NpcShop.cafe(n, sim, p, m, t)
		"work": return NpcWork.work(n, sim, p, m, t)
		"seek": return NpcWork.seek(n, sim, p, m, t)
		"clinic": return NpcCare.clinic(n, sim, p, m, t)
		"escort": return NpcCare.escort(n, sim, p, m, t)
		"along": return NpcCare.along(n, sim, p, m, t)
		"feed": return NpcCare.feed(n, sim, p, m, t)
		"water": return NpcCare.water(n, sim, p, m, t)
		"bring": return NpcVisit.bring(n, sim, p, m, t)
		"visit": return NpcVisit.visit(n, sim, p, m, t)
		"fun": return NpcFun.fun(n, sim, p, m, t)
		"funeral": return NpcFuneral.attend(n, sim, p, m, t)
		"mourn": return NpcFuneral.mourn(n, sim, p, m, t)
	return false


static func wait(sim: Sim, m: Dictionary, minutes: float) -> void:
	m.hold = sim.clock.t + minutes


static func end(sim: Sim, _p: Person, m: Dictionary) -> void:
	m.task = {}
	m.look_at = 0.0
	wait(sim, m, sim.rng.randf_range(0.0, 2.0))


## Not again for a while.
static func cool(sim: Sim, m: Dictionary, what: String, minutes: float) -> void:
	m.cool[what] = sim.clock.t + minutes


static func ready(sim: Sim, m: Dictionary, what: String) -> bool:
	return sim.clock.t >= float(m.cool.get(what, 0.0))


static func trait_of(p: Person, what: String) -> float:
	return float(p.traits.get(what, 0.5))


## How ill someone is: their worst condition. Going hungry is no reason to stay
## in bed: it is a reason to look for food.
static func illness(p: Person) -> float:
	var worst: float = 0.0
	for c: Dictionary in p.conditions:
		if c.id not in ["starvation", "dehydration"]:
			worst = maxf(worst, float(c.severity))
	return worst


static func is_child_of_mine(p: Person, o: Person) -> bool:
	return p.relations.get(o.id, {}).get("kind", "") in ["son", "daughter", "child", "grandson", "granddaughter"]


# --- The day ---

## When to get up and go to bed, and whether to stay away from work. Never quite
## the same as yesterday, and never quite the same as the others.
static func plan_day(n: NpcSystem, sim: Sim, p: Person, m: Dictionary) -> void:
	var d: Dictionary = _d.day
	var day: int = sim.clock.day()
	m.day = day
	var late: float = trait_of(p, "late")
	var bed: float = float(d.bed) + late * float(d.late_bed_h) + sim.rng.randf_range(-1.0, 1.0) * float(d.jitter_h)
	var wake: float = float(d.wake) + late * float(d.late_wake_h) + sim.rng.randf_range(-1.0, 1.0) * float(d.jitter_h)
	m.off = NpcWork.takes_day_off(sim, p, day)
	m.late_h = maxf(0.0, late * float(d.late_work_h) + sim.rng.randf_range(-0.3, 0.2)) if p.job != "" else 0.0
	if p.job != "" and not NpcWork.takes_day_off(sim, p, day + 1):
		wake = minf(wake, float(Data.dict("jobs")[p.job].from) - float(d.morning_h) + late * float(d.late_slack_h) + sim.rng.randf_range(-0.2, 0.2))
	bed = minf(bed, wake + 24.0 - float(d.sleep_h))
	var today: float = day * Clock.per_day()
	m.bed_at = today + bed * 60.0
	m.wake_at = today + Clock.per_day() + wake * 60.0
	m.recalled = 0
	m.plan = []
	m.hold = 0.0
	NpcMemory.new_day(sim, p)
	if n.ai.on:
		n.ai.new_day(n, sim, p)


# --- Choosing ---

## Every so often they look up from what they do. Something much more pressing wins.
static func _look_up(n: NpcSystem, sim: Sim, p: Person, m: Dictionary) -> void:
	m.look_at = sim.clock.t + float(_d.recheck_min)
	var busy: Dictionary = m.task
	if busy.get("do", "") in ["cook", "stow", "funeral", "stove", "escort", "along"] or busy.get("do", "") == "work" and NpcWork.keeps_on(n, sim, p):
		return
	var all: Array[Dictionary] = _options(n, sim, p, m)
	var best: Dictionary = _best(sim, m, all)
	if busy.get("do", "") == "work":  # how much it matters changes through the shift
		busy.score = 0.0
		for o: Dictionary in all:
			if o.do == "work":
				busy.score = float(o.score)
	if busy.is_empty() or best.do != busy.do and float(best.score) > float(busy.score) + float(_d.switch_by):
		if busy.get("do", "") == "eat" and p.activity.is_empty() and NpcMeal.holds_food(sim, p) != null:
			return  # nobody walks off with a full bowl
		m.task = best
		m.task.since = sim.clock.t
	elif best.do == busy.do and busy.do != "work":
		busy.score = maxf(float(best.score), float(busy.score))


static func _options(n: NpcSystem, sim: Sim, p: Person, m: Dictionary) -> Array[Dictionary]:
	n.seen.clear()
	var all: Array[Dictionary] = [{"do": "home", "score": 8.0}]
	NpcBody.options(n, sim, p, m, all)
	NpcMeal.options(n, sim, p, m, all)
	NpcCare.options(n, sim, p, m, all)
	NpcWork.options(n, sim, p, m, all)
	NpcFuneral.options(n, sim, p, m, all)
	if illness(p) < float(_d.care.rest_from):
		NpcCook.options(n, sim, p, m, all)
		NpcShop.options(n, sim, p, m, all)
		NpcVisit.options(n, sim, p, m, all)
		if p.activity.get("verb", "") != "work":
			NpcFun.options(n, sim, p, m, all)
	return all


static func _best(sim: Sim, m: Dictionary, all: Array[Dictionary]) -> Dictionary:
	var best: Dictionary = all[0]
	for o: Dictionary in all:
		if not ready(sim, m, o.do):
			continue
		if not m.plan.is_empty():
			o.score += _planned(sim, m, o)
		if o.score > best.score:
			best = o
	return best


## What was planned for this hour weighs a little more.
static func _planned(sim: Sim, m: Dictionary, o: Dictionary) -> float:
	for w: Dictionary in m.plan:
		if w.do == o.do and absf(sim.clock.hour() - float(w.hour)) < 1.5 and (not w.has("kind") or w.kind == o.get("kind", w.kind)) and (not w.has("who") or w.who == o.get("who", w.who)):
			return float(Data.dict("ai").plan_push)
	return 0.0


static func noise(sim: Sim) -> float:
	return sim.rng.randf_range(-1.0, 1.0) * float(_d.noise)
