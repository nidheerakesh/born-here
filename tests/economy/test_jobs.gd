extends TestCase
## Work, wages, and losing a job.

const Kit: GDScript = preload("res://tests/economy/kit.gd")


func test_the_player_takes_a_job_by_working() -> void:
	var sim: Sim = Kit.town()
	var heard: Array[Dictionary] = Kit.listen(sim, ["paid"])
	same(sim.submit(1, &"work", {}).why, "no_job", "nothing to do at home")
	var p: Person = Kit.stand(sim, 1, sim.map.centre("farm"))
	same(sim.submit(1, &"work", {}).why, "closed", "before hours")
	same(p.job, "", "and not hired by asking early")
	Kit.to_hour(sim, 9.0)
	var notice: Array = sim.system(&"economy").call("vacancies", sim, "farm")
	same(notice.size(), 1, "one notice")
	var r: Dictionary = sim.submit(1, &"work", {})
	check(r.ok and r.data.hired, "hired: " + r.why)
	same(p.job, "farm_hand", "a farm hand")
	Kit.to_hour(sim, 12.0)
	same(p.money, 140, "not paid before the end")
	Kit.to_hour(sim, 15.0)
	same(p.money, 140 + 6 * int(notice[0].wage_per_hour), "paid for six hours")
	same(heard.size(), 1, "one payment")
	check(p.activity.is_empty(), "and free to go")
	Kit.to_hour(sim, 10.0)
	check(p.job == "farm_hand", "starting late on the first day is forgiven")


func test_only_real_work_is_paid() -> void:
	var sim: Sim = Kit.town()
	Kit.to_hour(sim, 7.0)
	var p: Person = sim.person(5)
	var had: int = p.money
	Kit.at_work(sim, 5)
	sim.step(60.0)
	sim.submit(5, &"move_to", {"place": "home"})
	sim.step(240.0)
	same(p.money, had, "walked off, and the shift is not over")
	Kit.to_hour(sim, 15.0)
	same(p.money, had + 28, "one hour is paid")


func test_stop_ends_the_shift_and_pays() -> void:
	var sim: Sim = Kit.town()
	Kit.to_hour(sim, 7.0)
	Kit.at_work(sim, 5)
	var had: int = sim.person(5).money
	sim.step(90.0)
	same(sim.submit(5, &"work", {"stop": true}).data.paid, 42, "an hour and a half")
	same(sim.person(5).money, had + 42, "in hand")
	same(sim.submit(5, &"work", {"stop": true}).data.paid, 0, "and not twice")
	same(sim.submit(1, &"work", {"stop": true}).why, "no_job", "nothing to stop")


func test_work_fails() -> void:
	var sim: Sim = Kit.town()
	Kit.to_hour(sim, 10.0)
	Kit.stand(sim, 3, sim.map.centre("farm"))
	same(sim.submit(3, &"work", {}).why, "not_here", "his job is at the market")
	sim.person(5).health = 10.0
	same(Kit.at_work(sim, 5).why, "too_ill", "in no state to work")
	sim.person(1).age = 9.0
	Kit.stand(sim, 1, sim.map.centre("farm"))
	same(sim.submit(1, &"work", {}).why, "no_job", "nobody hires a child")
	Kit.stand(sim, 8, sim.map.centre("clinic"))
	same(sim.submit(8, &"work", {}).why, "no_job", "the clinic has all the people it needs")


func test_the_field_is_farm_work() -> void:
	var sim: Sim = Kit.town()
	Kit.to_hour(sim, 8.0)
	Kit.stand(sim, 5, Vector3(60, 0, -5))
	check(sim.submit(5, &"use", {"object": "farm/field_1"}).ok, "digs")
	same(sim.person(5).activity.verb, "work", "at work")
	same(sim.submit(5, &"use", {"object": "farm/field_2"}).why, "too_far", "the other field")
	check(sim.submit(5, &"use", {"object": "farm/field_1", "set": 0}).ok, "stops")
	Kit.stand(sim, 3, Vector3(60, 0, -5))
	same(sim.submit(3, &"use", {"object": "farm/field_1"}).why, "cannot", "not his job")


func test_an_employer_without_money_owes() -> void:
	var sim: Sim = Kit.town()
	var heard: Array[Dictionary] = Kit.listen(sim, ["paid", "unpaid"])
	Kit.to_hour(sim, 9.0)
	sim.pay("org:clinic", Sim.OUTSIDE, sim.balance("org:clinic"), "test")
	Kit.at_work(sim, 4)
	var had: int = sim.person(4).money
	Kit.to_hour(sim, 17.0)
	same(heard.filter(func(e: Dictionary) -> bool: return e.actor == 4).map(func(e: Dictionary) -> StringName: return e.type), [&"unpaid"], "no wage")
	same(sim.person(4).money, had, "nothing came")
	sim.pay(Sim.OUTSIDE, "org:clinic", 2000, "test")
	Kit.to_hour(sim, 17.5)
	Kit.to_hour(sim, 17.0)
	same(sim.person(4).money, had + 256, "paid when there was money again")


func test_not_turning_up_loses_the_job() -> void:
	var sim: Sim = Kit.town()
	var heard: Array[Dictionary] = Kit.listen(sim, ["lost_job"])
	var none: Array = [5]
	Kit.work_day(sim, none)
	same(sim.person(5).job, "farm_hand", "one day is not the end")
	Kit.work_day(sim, none)
	Kit.work_day(sim, none)
	same(sim.person(5).job, "", "three are")
	same(heard.size(), 1, "one person")
	same(heard[0].data.why, "absent", "because he was not there")
	Kit.to_hour(sim, 8.0)
	Kit.stand(sim, 5, sim.map.centre("farm"))
	same(sim.submit(5, &"work", {}).why, "no_job", "they will not have him back at once")
	for n: int in 5:
		Kit.work_day(sim, none)
	check(sim.submit(5, &"work", {}).ok, "but in a week they might")


func test_bad_work_loses_the_job_and_illness_is_forgiven_longer() -> void:
	var sim: Sim = Kit.town()
	var heard: Array[Dictionary] = Kit.listen(sim, ["lost_job"])
	sim.person(5).needs.energy = 5.0
	sim.person(4).health = 20.0
	for n: int in 6:
		Kit.work_day(sim)
	same(sim.person(5).job, "", "asleep on his feet every day")
	same(heard[0].data.why, "poor_work", "and told why")
	same(sim.person(4).job, "clinic_assistant", "ill for six days")
	for n: int in 5:
		Kit.work_day(sim)
	same(heard[-1].data.why, "ill", "but not for ever")


func test_the_dead_leave_a_vacancy() -> void:
	var sim: Sim = Kit.town()
	sim.person(6).alive = false
	sim.emit_event(&"died", 6, {"cause": "test"})
	same(sim.system(&"economy").call("vacancies", sim, "tea_stall")[0].free, 2, "a cook is wanted")
	Kit.work_day(sim)
	check(true, "and the days go on")
