extends NeedsLab
## Amma at the start of the story, left alone, with water only, and cared for.

const SEEDS: int = 6


## Lives up to `days` days and returns one row a day: {health, severity, signs}.
func life(seed_value: int, how: String, days: int) -> Dictionary:
	var sim: Sim = world(seed_value)
	only(sim, [1, 2])
	var amma: Person = sim.person(2)
	var out: Dictionary = {"rows": [], "died": -1.0, "cause": ""}
	sim.event.connect(func(e: Dictionary) -> void:
		if e.type == &"died" and e.actor == 2:
			out.died = (e.t - 390.0) / DAY
			out.cause = e.data.cause)
	for d: int in days:
		if not amma.alive:
			break
		match how:
			"nothing": run(sim, DAY)
			"water":
				put_at(sim, 2, "home/tap")
				for h: int in 24:
					if h % 4 == 0:
						if amma.activity.get("verb", "") == "sleep":
							sim.submit(2, &"sleep", {"wake": true})
						sim.submit(2, &"drink", {"object": "home/tap"})
					elif amma.is_awake() and (h > 13 or h in [6, 7]):
						sim.submit(2, &"sleep", {})
					run(sim, 60.0)
			"kanji": cared_day(sim, 2, 1, KANJI)
			"fiery": cared_day(sim, 2, 1, FIERY)
		var signs: Array = []
		var ills: Array = []
		for c: Dictionary in amma.conditions:
			ills.append("%s %d" % [c.id, roundi(c.severity)])
			for s: String in c.signs:
				if s not in signs:
					signs.append(s)
		out.rows.append({"health": amma.health, "fever": severity(amma, "fever"), "signs": signs, "ills": ills})
	return out


func show_life(how: String, l: Dictionary) -> void:
	print("    Amma, %s:" % how)
	for n: int in l.rows.size():
		var r: Dictionary = l.rows[n]
		print("      day %d  health %3d  %s  %s" % [n + 1, roundi(r.health), ", ".join(r.ills), ", ".join(r.signs)])
	if l.died >= 0.0:
		print("      dies of %s after %.1f days" % [l.cause, l.died])


func test_with_no_help_at_all_she_dies_of_thirst_after_days() -> void:
	show_life("left with nothing", life(1, "nothing", 8))
	for n: int in range(1, SEEDS + 1):
		var l: Dictionary = life(n, "nothing", 8)
		check(l.died > 1.8 and l.died < 5.0, "seed %d: died after %s days" % [n, l.died])
		check(l.rows[0].health < 62.0, "worse on the first day")
		for d: int in range(1, l.rows.size()):
			check(l.rows[d].health < l.rows[d - 1].health, "seed %d: worse on day %d" % [n, d + 1])


func test_with_water_only_she_gets_worse_day_by_day() -> void:
	show_life("water and rest only", life(1, "water", 14))
	for n: int in range(1, SEEDS + 1):
		var l: Dictionary = life(n, "water", 14)
		check(l.died > 3.5 and l.died < 12.0, "seed %d: died after %s days" % [n, l.died])
		check(l.rows[2].health < l.rows[0].health - 5.0 and l.rows[2].fever > 45.0, "seed %d: clearly worse by day 3" % n)


func test_with_care_she_slowly_gets_well() -> void:
	show_life("kanji, water and rest", life(1, "kanji", 7))
	for n: int in range(1, SEEDS + 1):
		var l: Dictionary = life(n, "kanji", 8)
		check(l.died < 0.0, "seed %d: lives" % n)
		check(l.rows[0].fever > 15.0, "seed %d: not cured in a day" % n)
		check(l.rows[1].fever < 32.0, "seed %d: better by day 2, fever %s" % [n, l.rows[1].fever])
		check(l.rows[5].fever == 0.0, "seed %d: over it by day 6, fever %s" % [n, l.rows[5].fever])
		check(l.rows[7].health > 80.0, "seed %d: strong again, %s" % [n, l.rows[7].health])


func test_gentle_food_helps_clearly_more_than_fiery_food() -> void:
	show_life("fiery fried food, water and rest", life(1, "fiery", 7))
	for n: int in range(1, SEEDS + 1):
		var a: Dictionary = life(n, "kanji", 3).rows[2]
		var b: Dictionary = life(n, "fiery", 3).rows[2]
		check(a.fever < b.fever - 12.0, "seed %d: fever %s against %s" % [n, a.fever, b.fever])
		check(a.health > b.health + 2.0, "seed %d: health %s against %s" % [n, a.health, b.health])
