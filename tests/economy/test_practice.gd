extends TestCase
## Practice makes people a little better at their job, and a little better paid.

const Kit: GDScript = preload("res://tests/economy/kit.gd")
const Practice: GDScript = preload("res://sim/economy/practice.gd")


func _rules() -> Dictionary:
	return Data.dict("shops").practice


func _skill(sim: Sim, id: int) -> float:
	return sim.person(id).skills.get("farm_hand", 0.0)


func test_quick_at_first_then_slower() -> void:
	var sim: Sim = Kit.town()
	var at: Array[float] = [0.0]
	for day: int in 24:
		Kit.to_hour(sim, 7.0)
		Kit.at_work(sim, 5)
		Kit.to_hour(sim, 16.0)
		at.append(_skill(sim, 5))
	check(at[1] > 0.5, "a day of work shows: %.2f" % at[1])
	check(at[12] - at[0] > (at[24] - at[12]) * 1.1, "%.1f, then %.1f" % [at[12] - at[0], at[24] - at[12]])
	check(at[24] < 60.0, "nobody is a master after a month: %.1f" % at[24])
	var p: Person = sim.person(5)
	for n: int in 100:
		Practice.learn(p, "farm_hand", 60000.0)
	check(float(p.skills.farm_hand) <= 100.0 and float(p.skills.farm_hand) > 99.0, "never over 100")


func test_only_hours_really_worked_teach() -> void:
	var sim: Sim = Kit.town()
	Kit.to_hour(sim, 7.0)
	Kit.at_work(sim, 5)
	Kit.at_work(sim, 7)
	sim.step(60.0)
	var hour: float = _skill(sim, 7)
	Kit.stand(sim, 7, sim.map.centre("house_2"))
	sim.step(300.0)
	close(_skill(sim, 7), hour, 0.001, "going home teaches nothing")
	check(_skill(sim, 5) > hour * 4.0, "staying does")
	sim.emit_event(&"cooked", 6, {"vessel": 0, "name": "Rice", "taste": 90.0})
	same(sim.person(6).skills, {}, "nor does cooking at home")
	same(sim.person(5).skills.keys(), ["farm_hand"], "and it is this job they learn")


func test_the_same_for_a_player_and_an_npc() -> void:
	var sim: Sim = Kit.town()
	Kit.to_hour(sim, 7.0)
	Kit.at_work(sim, 5)
	Kit.stand(sim, 1, sim.map.centre("farm"))
	check(sim.submit(1, &"work", {}).ok, "she works beside him")
	sim.step(480.0)
	check(_skill(sim, 1) > 0.0, "she learns")
	same(_skill(sim, 1), _skill(sim, 5), "as fast as he does")


func test_it_fades_very_slowly_when_unused() -> void:
	var sim: Sim = Kit.town()
	var p: Person = sim.person(8)
	p.skills["farm_hand"] = 50.0
	sim.step(30.0 * 1440.0)
	check(_skill(sim, 8) < 50.0, "a month without it: %.1f" % _skill(sim, 8))
	check(_skill(sim, 8) > 40.0, "and most is still there: %.1f" % _skill(sim, 8))
	sim = Kit.town()
	sim.person(5).skills["farm_hand"] = 50.0
	for n: int in 5:
		Kit.work_day(sim, ["shopkeeper"])
		check(_skill(sim, 5) > 50.0, "but not for someone who uses it")
	Kit.to_hour(sim, 7.0)
	Kit.at_work(sim, 5)
	Kit.to_hour(sim, 16.0)
	var evening: float = _skill(sim, 5)
	Kit.to_hour(sim, 6.0)
	same(_skill(sim, 5), evening, "a day of work does not fade overnight")


func test_a_skilled_hand_earns_and_makes_a_little_more() -> void:
	var pay: Array[int] = []
	var made: Array[float] = []
	for skill: float in [0.0, 100.0]:
		var sim: Sim = Kit.town()
		sim.person(5).skills["farm_hand"] = skill
		var heard: Array[Dictionary] = Kit.listen(sim, ["paid", "item_made"])
		Kit.to_hour(sim, 7.0)
		check(is_equal_approx(sim.submit(Kit.stand(sim, 5, sim.map.centre("farm")).id, &"work", {}).data.wage_per_hour, Practice.wage(sim.person(5), "farm_hand")), "the wage is told as it is")
		Kit.to_hour(sim, 15.5)
		var sum: float = 0.0
		for e: Dictionary in heard:
			if e.type == &"item_made" and e.data.why == "made":
				sum += e.data.amount
			elif e.type == &"paid":
				pay.append(e.data.amount)
		made.append(sum)
	var most: float = 1.0 + float(_rules().wage_most)
	check(most <= 1.25, "never more than a quarter")
	close(pay[1], pay[0] * most, pay[0] * 0.01 + 1.0, "pay %d against %d" % [pay[1], pay[0]])
	close(made[1], made[0] * (1.0 + float(_rules().work_most)), made[0] * 0.05, "made %d against %d" % [made[1], made[0]])


func test_practice_is_never_announced() -> void:
	var sim: Sim = Kit.town()
	var types: Dictionary = {}
	sim.event.connect(func(e: Dictionary) -> void: types[String(e.type)] = true)
	Kit.to_hour(sim, 7.0)
	Kit.at_work(sim, 5)
	sim.step(240.0)
	check(_skill(sim, 5) > 0.0, "he learned")
	for t: String in types:
		check(not t.contains("skill") and not t.contains("level"), "nobody is told: " + t)


# --- Being nursed ---

func _nursed(sim: Sim, id: int, hours: float) -> void:
	var p: Person = Kit.stand(sim, id, sim.map.centre("clinic"))
	p.activity = {"verb": "nursed", "since": sim.clock.t, "until": sim.clock.t + hours * 60.0, "cause": "fever"}
	sim.emit_event(&"rescued", id, {"cause": "fever", "bill": 240, "owed": 240})


func test_a_nursed_person_is_ill_and_not_absent() -> void:
	for part: Array in [[8.0, 24.0], [2.0, 6.0]]:  # a whole day, and only the first hour of a shift
		var sim: Sim = Kit.town()
		sim.step(1440.0)
		Kit.to_hour(sim, part[0])
		var staff: Dictionary = sim.system(&"economy").jobs.staff
		sim.system(&"economy").jobs._record(sim.person(5))
		var before: float = staff[5].standing
		_nursed(sim, 5, part[1])
		sim.step(part[1] * 60.0)
		sim.person(5).activity = {}
		Kit.to_hour(sim, 15.5)
		var days: int = 1 if part[1] < 24.0 else 2
		same(staff[5].standing, before + days * float(Data.dict("shops").work.absent_ill), "forgiven, nursed for %d hours" % part[1])
		same(sim.person(5).job, "farm_hand", "and still employed")


func test_nobody_steals_a_pot_by_being_carried_to_the_clinic() -> void:
	var sim: Sim = Kit.town()
	var heard: Array[Dictionary] = Kit.listen(sim, ["theft"])
	Kit.at_work(sim, 6)
	Kit.stand(sim, 6, Vector3(33.5, 0, 13))
	var pan: Item = Kit.find(sim, "pan", "shop:tea_stall")
	check(sim.submit(6, &"take", {"item": pan.id}).ok, "the cook holds the pan")
	_nursed(sim, 6, 24.0)
	same(pan.where.in, "place", "it is left behind")
	same(sim.item_place(pan), "tea_stall", "where it belongs")
	same(heard.size(), 0, "and that is no theft")


func test_rent_runs_on_while_nursed() -> void:
	var sim: Sim = Kit.town()
	sim.step(5.0 * 1440.0 + 60.0)
	_nursed(sim, 1, 48.0)
	sim.step(1440.0 + 180.0)
	same(sim.system(&"economy").rent_owed("home"), int(Data.dict("shops").rent.homes.home), "the rent is due all the same")
