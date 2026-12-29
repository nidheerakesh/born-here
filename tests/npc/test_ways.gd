extends TestCase
## People are different, and one can see it. One week, looked at from many sides.

static var _w: NpcWatcher
static var _up: Dictionary = {}      # id: [hours they got up]
static var _said: Dictionary = {}    # id: [lines]
static var _played: Dictionary = {}  # kind: times
static var _company: int = 0


func _week() -> void:
	if _w != null:
		return
	_w = NpcWatcher.new(31, true)
	_w.sim.event.connect(func(e: Dictionary) -> void:
		var id: int = e.actor
		if e.type == &"woke" and _w.sim.clock.between(4, 12):
			_up.get_or_add(id, []).append(_w.sim.clock.hour())
		elif e.type == &"said":
			_said.get_or_add(id, []).append(e.data.text)
		elif e.type == &"played":
			_played[e.data.kind] = int(_played.get(e.data.kind, 0)) + 1
			_company += 0 if e.data["with"].is_empty() else 1)
	_w.days(8.0)


func _mean(a: Array) -> float:
	var sum: float = 0.0
	for x: float in a:
		sum += x
	return sum / maxi(a.size(), 1)


func test_the_late_riser_and_the_early_ones() -> void:
	_week()
	var jonah: float = _mean(_up[7])
	check(jonah > _mean(_up[5]) + 0.3, "Jonah %.1f, his father %.1f" % [jonah, _mean(_up[5])])
	check(jonah > _mean(_up[6]) + 0.3, "his mother %.1f" % _mean(_up[6]))


func test_days_are_not_all_the_same_nor_in_step() -> void:
	_week()
	for id: int in _up:
		var a: Array = _up[id]
		check(a.size() < 3 or a.max() - a.min() > 0.05, "%s always gets up at %.2f" % [_w.sim.person(id).name, a[0]])
	var first: Dictionary = {}
	for id: int in _up:
		first[snappedf(_up[id][1], 0.05)] = true
	check(first.size() >= 6, "they get up at %d different times" % first.size())


func test_the_miser_keeps_his_money() -> void:
	_week()
	var kenji: int = _w.sim.person(9).money
	check(kenji > _w.sim.person(3).money, "Kenji %d, Omar in the same job %d" % [kenji, _w.sim.person(3).money])
	check(kenji > 3 * _w.sim.person(7).money, "Jonah, who saves nothing, %d" % _w.sim.person(7).money)


func test_the_gossip_carries_news() -> void:
	_week()
	var most: int = 0
	var who: int = 0
	for p: Person in _w.sim.living():
		var told: int = 0
		for m: Dictionary in p.memories:
			told += (m.told as Array).size() if int(m.about) != p.id else 0
		if p.id == 9:
			most = told
		elif p.id == 6:
			who = told
	check(who > most, "Grace passed on %d, Kenji %d" % [who, most])
	check(_said[6].size() > _said[9].size(), "and she talks more: %d to %d" % [_said[6].size(), _said[9].size()])


func test_they_have_fun() -> void:
	_week()
	for kind: String in Data.dict("npc").fun.kinds:
		check(int(_played.get(kind, 0)) > 0, "somebody did this: " + kind)
	check(_company > 10, "often together: %d times" % _company)
	var mood: float = 0.0
	for p: Person in _w.sim.living():
		mood += float(p.needs.mood) / _w.sim.living().size()
	check(mood > 50.0 and mood < 90.0, "life is fairly good: %.0f" % mood)


func test_talk_has_many_words() -> void:
	_week()
	var all: Dictionary = {}
	var count: int = 0
	for id: int in _said:
		var last: String = ""
		for line: String in _said[id]:
			all[line] = true
			count += 1
			check(line != last or line.length() < 12, "%s said twice: %s" % [_w.sim.person(id).name, line])
			last = line
			check(NpcWords.no_advice(line), "advice: " + line)
	check(all.size() > 450, "%d different lines out of %d" % [all.size(), count])
