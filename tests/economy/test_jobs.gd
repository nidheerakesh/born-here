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
	same(p.money, had + int(Data.dict("jobs").farm_hand.wage_per_hour), "one hour is paid")


func test_stop_ends_the_shift_and_pays() -> void:
	var sim: Sim = Kit.town()
	Kit.to_hour(sim, 7.0)
	Kit.at_work(sim, 5)
	var had: int = sim.person(5).money
	sim.step(90.0)
	same(sim.submit(5, &"work", {"stop": true}).data.paid, int(1.5 * Data.dict("jobs").farm_hand.wage_per_hour), "an hour and a half")
	same(sim.person(5).money, had + int(1.5 * Data.dict("jobs").farm_hand.wage_per_hour), "in hand")
	same(sim.submit(5, &"work", {"stop": true}).data.paid, 0, "and not twice")
	same(sim.submit(1, &"work", {"stop": true}).why, "no_job", "nothing to stop")


func test_work_fails() -> void:
	var sim: Sim = Kit.town()
	Kit.to_hour(sim, 10.0)
	Kit.stand(sim, 3, sim.map.centre("clinic"))
	same(sim.submit(3, &"work", {}).why, "not_here", "his job is at the market, and the clinic needs nobody")
	Kit.stand(sim, 3, sim.map.centre("house_1"))
	same(sim.submit(3, &"work", {}).why, "not_here", "not at home")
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
	Kit.stand(sim, 1, Vector3(60, 0, -5)).age = 9.0
	same(sim.submit(1, &"use", {"object": "farm/field_1"}).why, "cannot", "nobody hires a child")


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
	same(sim.person(4).money, had + 8 * int(Data.dict("jobs").clinic_assistant.wage_per_hour), "paid when there was money again")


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
	Kit.to_hour(sim, 7.0)
	Kit.stand(sim, 1, sim.map.centre("tea_stall"))
	same(sim.submit(1, &"work", {}).data.get("job"), "tea_stall_cook", "and can be found")


func test_working_elsewhere_changes_the_job() -> void:
	var sim: Sim = Kit.town()
	var heard: Array[Dictionary] = Kit.listen(sim, ["got_job", "lost_job", "paid"])
	Kit.to_hour(sim, 9.0)
	var p: Person = Kit.stand(sim, 1, Vector3(60, 0, -5))
	sim.submit(1, &"use", {"object": "farm/field_1"})
	same(heard[0].data, {"job": "farm_hand", "wage_per_hour": Data.dict("jobs").farm_hand.wage_per_hour}, "the world hears she was hired")
	sim.step(60.0)
	Kit.stand(sim, 1, sim.map.centre("tea_stall"))
	check(sim.submit(1, &"work", {}).data.hired, "taken on at the cafe")
	same(p.job, "tea_stall_cook", "one job at a time")
	same(p.money, 140 + int(Data.dict("jobs").farm_hand.wage_per_hour), "the farm paid its hour first")
	same(heard.map(func(e: Dictionary) -> String: return e.type), ["got_job", "paid", "got_job"], "and nobody was fired")
	Kit.to_hour(sim, 16.0)
	same(sim.submit(1, &"work", {}).why, "closed", "the stall is shut")
	Kit.stand(sim, 1, sim.map.centre("farm"))
	same(sim.submit(1, &"work", {}).why, "closed", "so is the farm")
	same(p.job, "tea_stall_cook", "and she has not left for nothing")


func test_only_the_time_at_work_counts() -> void:
	var sim: Sim = Kit.town()
	sim.tick_min = 0.1
	Kit.to_hour(sim, 7.0)
	Kit.stand(sim, 5, sim.map.centre("farm"))
	for n: int in 600:  # at work only for the last tenth of each minute
		if n % 10 == 9:
			sim.submit(5, &"work", {})
		elif not sim.person(5).activity.is_empty():
			sim.submit(5, &"move_to", {"pos": sim.person(5).pos})
		sim.step(0.1)
	close(sim.system(&"economy").jobs.unpaid_min[5], 6.0, 0.2, "six minutes of the hour")


func test_nobody_is_paid_for_walking_away() -> void:
	var sim: Sim = Kit.town()
	Kit.to_hour(sim, 8.0)
	var p: Person = Kit.stand(sim, 5, Vector3(76, 0, 12))
	sim.submit(5, &"move_to", {"place": "home"})
	check(sim.submit(5, &"work", {}).ok, "stops to work")
	check(p.path.is_empty(), "and stands still")
	sim.step(5.0)
	close(p.pos.distance_to(Vector3(76, 0, 12)), 0.0, 0.01, "still there")


func test_work_ends_when_ill_or_somewhere_else() -> void:
	var sim: Sim = Kit.town()
	Kit.to_hour(sim, 7.0)
	Kit.at_work(sim, 5)
	Kit.at_work(sim, 7)
	sim.step(60.0)
	sim.person(5).health = 10.0
	Kit.stand(sim, 7, sim.map.centre("house_2"))
	sim.tick_min = 0.1
	var before: float = sim.system(&"economy").jobs.unpaid_min[7]
	sim.step(0.5)
	close(sim.system(&"economy").jobs.unpaid_min[7], before, 0.0001, "not a moment is paid at home")
	sim.tick_min = 1.0
	sim.step(120.0)
	var min_worked: Dictionary = sim.system(&"economy").jobs.unpaid_min
	close(min_worked[5], 61.0, 1.0, "he fell ill after an hour")
	close(min_worked[7], 60.0, 1.0, "and he was gone after an hour")
	check(sim.person(5).activity.is_empty() and sim.person(7).activity.is_empty(), "neither is at work")


func test_falling_ill_at_work_is_no_worse_than_staying_home_ill() -> void:
	var sim: Sim = Kit.town()
	Kit.to_hour(sim, 7.0)
	Kit.at_work(sim, 5)
	sim.person(7).health = 20.0
	sim.step(120.0)
	sim.person(5).health = 20.0
	Kit.to_hour(sim, 14.8)
	sim.person(5).health = 45.0  # a little better by closing time
	sim.person(7).health = 45.0
	Kit.to_hour(sim, 15.5)
	var staff: Dictionary = sim.system(&"economy").jobs.staff
	check(staff[5].standing >= staff[7].standing, "%s against %s" % [staff[5].standing, staff[7].standing])
	same(staff[7].standing, 60.0 + float(Data.dict("shops").work.absent_ill), "and being ill is mostly forgiven")


func test_tired_hands_grow_less() -> void:
	var made: Array[float] = []
	for energy: float in [90.0, 20.0]:
		var sim: Sim = Kit.town()
		sim.person(5).needs.energy = energy
		var grown: Array[Dictionary] = Kit.listen(sim, ["item_made"])
		Kit.to_hour(sim, 7.0)
		Kit.at_work(sim, 5)
		sim.step(480.0)
		var sum: float = 0.0
		for e: Dictionary in grown:
			sum += e.data.amount if e.data.why == "made" else 0.0
		made.append(sum)
	check(made[1] < made[0] * 0.7, "%d g against %d g" % [made[1], made[0]])


func test_old_wages_reach_someone_who_lost_the_job() -> void:
	var sim: Sim = Kit.town()
	Kit.to_hour(sim, 9.0)
	var till: int = sim.balance("org:clinic")
	sim.pay("org:clinic", Sim.OUTSIDE, till, "test")
	Kit.at_work(sim, 4)
	sim.step(60.0)
	var unpaid: Array[Dictionary] = Kit.listen(sim, ["unpaid"])
	for n: int in 5:
		sim.submit(4, &"work", {"stop": true})
	same(unpaid.size(), 1, "asking five times is told once")
	sim.system(&"economy").jobs._lose(sim, sim.person(4), sim.clock.day(), "absent")
	sim.pay(Sim.OUTSIDE, "org:clinic", till, "test")
	var had: int = sim.person(4).money
	Kit.to_hour(sim, 17.0)
	same(sim.person(4).money - had, int(Data.dict("jobs").clinic_assistant.wage_per_hour), "paid once the clinic had money")


func test_death_settles_everything() -> void:
	var sim: Sim = Kit.town()
	Kit.to_hour(sim, 7.0)
	Kit.at_work(sim, 5)
	sim.step(120.0)
	var pan: Item = Kit.find(sim, "pan", "p:5")
	var rice: Item = Kit.give_new(sim, 5, "rice", 300.0)
	var money: Array[int] = [sim.person(5).money, sim.person(6).money, sim.person(7).money]
	var wage: int = 2 * int(Data.dict("jobs").farm_hand.wage_per_hour)
	sim.person(5).alive = false
	sim.emit_event(&"died", 5, {"cause": "test"})
	same(sim.balance("p:5"), 0, "the dead keep nothing")
	same(sim.person(6).money + sim.person(7).money, money[0] + money[1] + money[2] + wage, "his money and last wage are at home")
	same(sim.person(6).money - money[1], sim.person(7).money - money[2], "in equal parts")
	check(pan.owner in ["p:6", "p:7"] and rice.owner == pan.owner, "so are his things")
	same(rice.where.in, "place", "he let go of what he held")


func test_death_with_nobody_at_home() -> void:
	var sim: Sim = Kit.town()
	for id: int in [10, 11]:
		sim.person(id).alive = false
		sim.emit_event(&"died", id, {"cause": "test"})
	same(sim.balance("p:10") + sim.balance("p:11"), 0, "nothing is stuck in their accounts")
	check(sim.items.values().all(func(i: Item) -> bool: return i.owner not in ["p:10", "p:11"]), "their things are nobody's")
	same(Kit.money_total(sim), 0, "and it all adds up")
	var heard: Array[Dictionary] = Kit.listen(sim, ["theft"])
	Kit.stand(sim, 1, Vector3(-15.5, 0, 12))
	var shelf: Item = sim.lying_in("house_4")[0]
	check(sim.submit(1, &"take", {"item": sim.contents(shelf.id)[0].id}).ok, "anyone may take them")
	same(heard.size(), 0, "from nobody")


func test_what_the_dead_are_owed_goes_to_their_home() -> void:
	var sim: Sim = Kit.town()
	Kit.to_hour(sim, 7.0)
	Kit.at_work(sim, 5)
	sim.step(60.0)
	sim.pay("org:farm", Sim.OUTSIDE, sim.balance("org:farm"), "test")
	sim.person(5).alive = false
	sim.emit_event(&"died", 5, {"cause": "test"})
	var owed: Dictionary = sim.system(&"economy").jobs.owed
	check(not owed.has(5), "not to the dead")
	same(owed[6], {"org:farm": int(Data.dict("jobs").farm_hand.wage_per_hour)}, "but to the family")
