extends TestCase
## Thinking must be cheap: one tick in ten a second at most, many people.

const MOST_USEC: float = 60.0


## The same day is lived three times. It is the same work each time, so for every
## tick the quickest go is the true cost and the rest is the machine being busy.
func test_a_day_of_thinking_is_cheap() -> void:
	var ticks: int = roundi(Clock.per_day() * 10.0)
	var least: PackedInt32Array = PackedInt32Array()
	least.resize(ticks)
	least.fill(1 << 30)
	for go: int in 3:
		var sim: Sim = Sim.new_game(2)
		NpcKit.npc(sim).drive(1, true)
		for n: int in ticks:
			sim.clock.t = roundf((sim.clock.t + 0.1) * 1000.0) / 1000.0
			for name: StringName in sim.systems:
				var t: int = Time.get_ticks_usec()
				sim.systems[name].step(sim, 0.1)
				if name == &"npc":
					least[n] = mini(least[n], Time.get_ticks_usec() - t)
	var sum: int = 0
	var worst: int = 0
	for t: int in least:
		sum += t
		worst = maxi(worst, t)
	print("        a tick of thinking over a day: %.1f us on average, %d at worst" % [float(sum) / ticks, worst])
	check(float(sum) / ticks < MOST_USEC, "%.1f us a tick" % (float(sum) / ticks))
	check(worst < 8000, "and no single tick holds up the game: %d us" % worst)
