class_name NpcWatcher extends RefCounted
## Runs a town and keeps an eye on it: who stands still too long, who goes
## without what they could have, who stands inside a wall or another person.

const STILL_MIN: float = 180.0

var sim: NpcSpy
var npc: NpcSystem
var stuck: Array[String] = []
var starved: Array[String] = []
var walls: Array[String] = []
var deaths: Array[Dictionary] = []
var events: Dictionary = {}
var overlap: Dictionary = {}      # "a b": minutes on one spot
var overlap_most: float = 0.0
var overlap_who: String = ""
var staffed: Dictionary = {}      # shop: [hours open, hours staffed]
var staffed_days: Dictionary = {} # shop: {day: hours staffed}
var usec: float = 0.0
var ticks: int = 0

var _still: Dictionary = {}
var _want: Dictionary = {}
var _passed: float = 1.0


func _init(seed_value: int, player_lives: bool = true) -> void:
	sim = NpcSpy.town(seed_value)
	npc = sim.system(&"npc")
	npc.drive(1, player_lives)
	sim.event.connect(_on_event)


func _on_event(e: Dictionary) -> void:
	events[e.type] = int(events.get(e.type, 0)) + 1
	if e.type == &"entered" and not sim.person(e.actor).is_player and sim.map.places.has(e.place):
		if sim.person(e.actor).pos.distance_to(sim.map.door(e.place)) > 3.6:
			_note(walls, "%s came into %s at %s" % [sim.person(e.actor).name, e.place, sim.person(e.actor).pos])
	if e.type == &"died":
		var p: Person = sim.person(e.actor)
		deaths.append({"id": p.id, "name": p.name, "day": sim.clock.day(), "cause": e.data.get("cause", ""), "money": p.money, "needs": p.needs.duplicate()})


func days(count: float, tick: float = 1.0) -> void:
	minutes(count * Clock.per_day(), tick)


func minutes(count: float, tick: float = 1.0) -> void:
	sim.tick_min = tick
	var end: float = sim.clock.t + count
	while sim.clock.t < end - 0.001:
		sim.step(maxf(tick, 1.0))
		look(maxf(tick, 1.0))


func look(passed: float = 1.0) -> void:
	_passed = passed
	var all: Array[Person] = sim.living()
	for p: Person in all:
		if npc.minded(p):
			_look_still(p)
			_look_needs(p)
		if p.place != "street" and not NpcWalk.inside(sim, p.place, p.pos) and p.path.is_empty() and p.is_awake():
			_note(walls, "%s %s %s" % [p.name, p.place, p.pos])
	for a: int in all.size():
		var p: Person = all[a]
		if not p.path.is_empty() or not p.is_awake():
			continue
		for b: int in range(a + 1, all.size()):
			var o: Person = all[b]
			if absf(p.pos.x - o.pos.x) > 0.3 or absf(p.pos.z - o.pos.z) > 0.3 or not o.path.is_empty() or not o.is_awake():
				if overlap.has(p.id * 1000 + o.id):
					overlap.erase(p.id * 1000 + o.id)
				continue
			var k: int = p.id * 1000 + o.id
			overlap[k] = float(overlap.get(k, 0.0)) + passed
			if overlap[k] > overlap_most:
				overlap_most = overlap[k]
				overlap_who = "%s and %s in %s day %d %s: %s | %s" % [p.name, o.name, p.place, sim.clock.day(), NpcDiary.at(sim), npc.mind(p).task, npc.mind(o).task]
	if int(sim.clock.t) % 10 == 0:
		_look_shops()


func _look_still(p: Person) -> void:
	var s: Dictionary = _still.get(p.id, {"pos": Vector3.INF, "t": 0.0, "told": false})
	if not p.is_awake() or not p.activity.is_empty() or not p.path.is_empty() or s.pos.distance_to(p.pos) > 0.05:
		s = {"pos": p.pos, "t": sim.clock.t, "told": false}
	elif sim.clock.t - float(s.t) > STILL_MIN and not s.told:
		s.told = true
		_note(stuck, "%s day %d %s in %s doing %s" % [p.name, sim.clock.day(), NpcDiary.at(sim), p.place, npc.mind(p).task])
	_still[p.id] = s


## A need at the bottom for hours, though there is a way to meet it.
func _look_needs(p: Person) -> void:
	var bad: String = ""
	if p.is_awake() and float(p.needs.thirst) < 8.0:
		bad = "thirst"
	elif p.is_awake() and float(p.needs.hunger) < 8.0 and (p.money > 30 or not NpcHome.snack(sim, p).is_empty() or NpcHome.meal(npc, sim, p) != null):
		bad = "hunger"
	elif float(p.needs.energy) < 3.0 and p.is_awake():
		bad = "energy"
	elif p.is_awake() and float(p.needs.hygiene) < 4.0:
		bad = "hygiene"
	if bad == "":
		_want.erase(p.id)
		return
	_want[p.id] = float(_want.get(p.id, 0.0)) + _passed
	if _want[p.id] >= 240.0 and _want[p.id] < 240.0 + _passed:
		_note(starved, "%s day %d %s %s %d coins %s ill %d" % [p.name, sim.clock.day(), NpcDiary.at(sim), bad, p.money, npc.mind(p).task, NpcMind.illness(p)])


func _look_shops() -> void:
	var economy: SimSystem = sim.system(&"economy")
	for shop: String in ["shop:market", "shop:tea_stall"]:
		var row: Dictionary = Data.dict("shops").stores[shop]
		if not sim.clock.between(float(row.from), float(row.to)):
			continue
		if not staffed_days.has(shop):
			staffed_days[shop] = {}
		var day: int = sim.clock.day()
		staffed_days[shop][day] = float(staffed_days[shop].get(day, 0.0)) + (1.0 / 6.0 if economy.call("is_open", sim, shop) else 0.0)


func money() -> Dictionary:
	var out: Dictionary = {}
	for p: Person in sim.people.values():
		out[p.name] = p.money
	return out


static func _note(to: Array[String], line: String) -> void:
	if to.size() < 40:
		to.append(line)
