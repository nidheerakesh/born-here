extends TestCase
## Thinking must be cheap: one tick in ten a second at most, many people.

const MOST_USEC: float = 60.0


func test_a_day_of_thinking_is_cheap() -> void:
	var best: float = INF
	var each: String = ""
	for go: int in 3:  # the machine may be busy with other things
		var sim: Sim = Sim.new_game(2)
		NpcKit.npc(sim).drive(1, true)
		var spent: int = 0
		var worst: int = 0
		var ticks: int = roundi(Clock.per_day() * 10.0)
		for n: int in ticks:
			sim.clock.t = roundf((sim.clock.t + 0.1) * 1000.0) / 1000.0
			for name: StringName in sim.systems:
				if name != &"npc":
					sim.systems[name].step(sim, 0.1)
					continue
				var t: int = Time.get_ticks_usec()
				sim.systems[name].step(sim, 0.1)
				t = Time.get_ticks_usec() - t
				spent += t
				worst = maxi(worst, t)
		each += "  %.1f us on average, %d at worst" % [float(spent) / ticks, worst]
		best = minf(best, float(spent) / ticks)
		if best < MOST_USEC:
			break
	print("        a tick of thinking over a day:" + each)
	check(best < MOST_USEC, "%.1f us a tick" % best)
