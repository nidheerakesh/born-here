extends RefCounted
## People get better at a job by doing it. `skills[job]` runs from 0 to 100,
## quick at first and slower later, and fades a little on days without it.
## Nobody is told. It only shows in the work and in the pay.


static func rules() -> Dictionary:
	return Data.dict("shops").practice


static func learn(p: Person, job: String, worked_min: float) -> void:
	var skill: float = p.skills.get(job, 0.0)
	p.skills[job] = 100.0 - (100.0 - skill) * exp(-float(rules().per_hour) * worked_min / 60.0)


## 0 to 1.
static func share(p: Person, job: String) -> float:
	return float(p.skills.get(job, 0.0)) / 100.0


## What an hour of theirs is worth to the employer, in coins.
static func wage(p: Person, job: String) -> float:
	return float(Data.dict("jobs")[job].wage_per_hour) * (1.0 + float(rules().wage_most) * share(p, job))


## How much more a practised person gets done in the same time.
static func pace(p: Person, job: String) -> float:
	return 1.0 + float(rules().work_most) * share(p, job)


## At the end of a day the jobs they did not do that day fade.
static func fade(p: Person, done_today: Dictionary) -> void:
	for job: String in p.skills:
		if Data.dict("jobs").has(job) and not done_today.has(job):
			p.skills[job] = float(p.skills[job]) * (1.0 - float(rules().fades_per_day))
