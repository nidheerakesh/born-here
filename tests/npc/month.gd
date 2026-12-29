class_name NpcMonth extends TestCase
## Thirty days of the whole town, model off. Each seed has a folder of its own,
## tests/npc_month_*, because folders run side by side.


func month(seed_value: int, days: int = 30) -> void:
	var w: NpcWatcher = NpcWatcher.new(seed_value)
	var start: int = _coins(w.sim)
	w.days(days)
	same(w.stuck, [] as Array[String], "nobody stands about for hours")
	same(w.starved, [] as Array[String], "nobody goes without what they could have")
	same(w.walls, [] as Array[String], "nobody walks through a wall or stops in one")
	same(w.deaths, [] as Array[Dictionary], "nobody dies who could have lived")
	check(w.overlap_most <= 45.0, "nobody stands inside another for long: %d min, %s" % [w.overlap_most, w.overlap_who])
	same(_coins(w.sim), start, "no coin is made or lost")
	var poorest: int = 100000
	var richest: int = 0
	for p: Person in w.sim.living():
		check(p.money >= 0, p.name + " is not below zero")
		check(p.health > 60.0, "%s is well: %.0f" % [p.name, p.health])
		check(p.memories.size() <= 36, "a short memory")
		check(p.job != "" or p.age >= 60.0, p.name + " has work")
		poorest = mini(poorest, p.money)
		richest = maxi(richest, p.money)
	check(richest < 5000, "nobody grows absurdly rich: %d" % richest)
	var kenji: int = w.sim.person(9).money
	check(kenji > w.sim.person(3).money, "the miser has more than Omar in the same job: %d, %d" % [kenji, w.sim.person(3).money])
	check(kenji > 3 * w.sim.person(7).money, "and far more than Jonah, who saves nothing: %d" % w.sim.person(7).money)
	for shop: String in w.staffed_days:
		var row: Dictionary = Data.dict("shops").stores[shop]
		var hours: float = float(row.to) - float(row.from)
		var good: int = 0
		for d: int in days:
			good += 1 if float(w.staffed_days[shop].get(d, 0.0)) >= hours * 0.7 else 0
		check(good >= days * 0.8, "%s was open most of its hours on %d of %d days" % [shop, good, days])
	check(int(w.events.get(&"cooked", 0)) > days * 3, "homes cook: %s" % w.events.get(&"cooked", 0))
	check(int(w.events.get(&"played", 0)) > days * 5, "and there is time for fun")
	print("        seed %d, %d days: %d to %d coins, %d dishes cooked, %d lines said, %d requests refused" % [seed_value, days, poorest, richest, w.events.get(&"cooked", 0), w.events.get(&"said", 0), _sum(w.sim.refused)])
	print("        " + str(w.money()))


func _sum(d: Dictionary) -> int:
	var sum: int = 0
	for k: Variant in d:
		sum += int(d[k])
	return sum


func _coins(sim: Sim) -> int:
	return _sum(sim.accounts)
