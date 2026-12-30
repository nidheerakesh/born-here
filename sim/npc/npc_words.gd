class_name NpcWords extends RefCounted
## Picks and fills a line from data/lines.json. Nobody says the same line twice
## in a row, and nobody repeats what was just said near them. Lines state facts
## and feelings. They never tell anyone what to do, and `no_advice` checks that
## for lines that come from outside too.

static var _l: Dictionary = Data.dict("lines")
static var _t: Dictionary = Data.dict("npc").talk
static var _advice: Array[RegEx] = []


static func pick(n: NpcSystem, sim: Sim, p: Person, group: String, vars: Dictionary = {}) -> String:
	return _from(n, sim, p, _l.say.get(group, []), vars)


static func tail(n: NpcSystem, sim: Sim, p: Person, group: String, vars: Dictionary = {}) -> String:
	return _from(n, sim, p, _l.tails.get(group, []), vars)


static func _from(n: NpcSystem, sim: Sim, p: Person, lines: Array, vars: Dictionary) -> String:
	if lines.is_empty():
		return ""
	var mine: Array = n.mind(p).said
	var fresh: Array = lines.filter(func(s: String) -> bool: return s not in mine and s not in n.lately)
	if fresh.is_empty():  # all of them are known by now: the one said longest ago
		var oldest: int = lines.map(func(s: String) -> int: return mine.rfind(s)).min()
		fresh = lines.filter(func(s: String) -> bool: return mine.rfind(s) == oldest)
	var line: String = fresh[sim.rng.randi_range(0, fresh.size() - 1)]
	mine.append(line)
	if mine.size() > int(_t.remember_lines):
		mine.pop_front()
	n.lately.append(line)
	if n.lately.size() > int(_t.town_lines):
		n.lately.pop_front()
	return _fill(sim, p, line, vars)


static func _fill(sim: Sim, p: Person, line: String, vars: Dictionary) -> String:
	if not line.contains("{"):
		return line
	var goal: Dictionary = p.traits.get("goal", {})
	var likes: Array = p.traits.get("likes", ["sit"])
	var all: Dictionary = {
		"me": p.name, "you": "friend", "home": _l.places.get(p.home, "town"), "goal": goal.get("for", "a quiet life"),
		"like": _l.likes.get(likes[0] if not likes.is_empty() else "sit", "a quiet bench"), "time": time_words(sim), "thing": "something", "who": "somebody", "about": "somebody", "place": "town", "smell": _l.smells.get(p.place, "soap"),
	}
	all.merge(vars, true)
	var out: String = line.format(all)
	return out.left(1).to_upper() + out.substr(1)


static func place_name(place: String) -> String:
	return _l.places.get(place, "town")


static func time_words(sim: Sim) -> String:
	var names: Array[String] = ["midnight", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "noon"]
	var h: float = sim.clock.hour()
	var half: bool = fmod(h, 1.0) >= 0.5
	var at: int = int(h) % 24
	var word: String = names[at if at <= 12 else at - 12]
	var part: String = "" if at in [0, 12] else " in the morning" if at < 12 else " in the afternoon" if at < 18 else " in the evening"
	return ("half past " + ("twelve" if at in [0, 12] else word) if half else word) + part


## The words that make a line advice. The same check guards lines from a model.
static func no_advice(text: String) -> bool:
	if _advice.is_empty():
		for rule: String in _l.advice:
			_advice.append(RegEx.create_from_string(rule))
	var low: String = text.to_lower().replace("’", "'")
	for r: RegEx in _advice:
		if r.search(low) != null:
			return false
	for mark: String in ["!", "?", ";", ":", ",", "\n"]:
		low = low.replace(mark, ".")
	for part: String in low.split(".", false):
		var words: PackedStringArray = part.strip_edges().split(" ", false)
		var at: int = 0
		while at < words.size() - 1 and words[at] in _l.advice_lead:  # "well, then go home"
			at += 1
		if not words.is_empty() and words[at] in _l.advice_first:
			return false
	return true


# --- How somebody is ---

## What weighs most on them now, as part of a line's name: "ill", "hungry", ...
static func state(sim: Sim, p: Person) -> String:
	if float(NpcMemory.grief(sim, p).get("weight", 0.0)) >= float(Data.dict("npc").memory.grief_speaks):
		return "grief"
	for c: Dictionary in p.conditions:
		if float(c.severity) < 12.0:
			continue
		if c.id in ["burn", "cut"]:
			return "hurt"
		if "cough" in c.signs and float(c.severity) < 30.0:
			return "cough"
		return "ill"
	if float(p.needs.hunger) < 30.0:
		return "hungry"
	if float(p.needs.thirst) < 22.0:
		return "thirsty"
	if float(p.needs.energy) < 26.0:
		return "tired"
	if float(p.needs.mood) < 42.0:
		return "low"
	if float(p.needs.hygiene) < 18.0:
		return "dirty"
	if p.money < 40 and not p.is_child():
		return "poor"
	return "good" if float(p.needs.mood) > 70.0 else "plain"


static func how(n: NpcSystem, sim: Sim, p: Person, you: Person) -> String:
	return pick(n, sim, p, "how." + state(sim, p), {"you": you.name, "who": grief_name(sim, p)})


static func grief_name(sim: Sim, p: Person) -> String:
	var g: Dictionary = NpcMemory.grief(sim, p)
	return sim.person(g.who).name if not g.is_empty() else "somebody"


## A second short sentence that shows how they are or what is around them.
static func with_tail(n: NpcSystem, sim: Sim, p: Person, line: String) -> String:
	if sim.rng.randf() > float(_t.tail) or line.length() > 120:
		return line
	var s: String = state(sim, p)
	var group: String = {"grief": "grief", "ill": "ill", "cough": "ill", "hungry": "hungry", "tired": "tired", "low": "low"}.get(s, "")
	if group == "":
		if p.activity.get("verb", "") == "work":
			group = "work"
		elif _l.smells.has(p.place):
			group = "place"
		elif sim.clock.between(4, 9):
			group = "morning"
		elif sim.clock.between(18, 23):
			group = "evening"
		elif s == "good":
			group = "good"
	var more: String = tail(n, sim, p, group, {"who": grief_name(sim, p)}) if group != "" else ""
	return line + " " + more if more != "" else line


static func greeting(n: NpcSystem, sim: Sim, p: Person, o: Person) -> String:
	var warm: float = NpcMemory.warmth(p, o.id)
	var group: String = "greet.day"
	if not NpcMemory.worst(sim, p, o.id).is_empty() and warm < 12.0 or warm < float(Data.dict("npc").relations.cold):
		return pick(n, sim, p, "greet.cold", {"you": o.name})
	if not p.relations.has(o.id):
		NpcMemory.tie(p, o.id)
		if not NpcMemory.latest(o, "moved_in", o.id).is_empty():
			NpcMemory.add(sim, p, "moved_in", o.id, o.id, o.home)
		return pick(n, sim, p, "greet.first", {"you": o.name})
	if NpcMemory.owes(sim, p, o.id) > 25.0 and not NpcMemory.is_family(p, o.id) and sim.rng.randf() < 0.6:
		group = "greet.owe"
	elif NpcMemory.is_family(p, o.id) and p.home == o.home:
		group = "greet.family" if p.place == p.home else "greet.warm"
	elif warm >= float(Data.dict("npc").relations.warm) and sim.rng.randf() < 0.7:
		group = "greet.warm"
	elif sim.clock.between(4, 11):
		group = "greet.morning"
	elif sim.clock.between(17, 22):
		group = "greet.evening"
	elif sim.clock.between(22, 4):
		group = "greet.night"
	return pick(n, sim, p, group, {"you": o.name})


# --- News ---

## A memory as a sentence, told by `p`.
static func news(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, you: Person) -> String:
	var mine: bool = int(m.about) == p.id
	var group: String = "news." + String(m.what) + (".me" if mine and _l.say.has("news." + String(m.what) + ".me") else "")
	var who: Person = sim.person(m.who)
	var about: Person = sim.person(m.about)
	var thing: String = String(m.thing) if m.thing != "" else "something"
	var place: String = thing
	if m.what in ["got_job", "lost_job"]:
		place = place_name(Data.dict("jobs").get(m.thing, {}).get("place", ""))
	elif m.what == "moved_in":
		place = place_name(m.thing)
	elif m.what not in ["fun", "cured"]:
		thing = _some(thing)
	var line: String = pick(n, sim, p, group, {"you": you.name, "who": _name(p, who), "about": _name(p, about), "thing": thing, "place": place})
	if int(m.from) != 0 and sim.person(m.from) != null and sim.rng.randf() < 0.75:
		return pick(n, sim, p, "news.heard", {"from": _name(p, sim.person(m.from)), "news": line})
	return line


static func _name(p: Person, o: Person) -> String:
	if o == null:
		return "the shop"
	return "I" if o == p else o.name


static func _some(thing: String) -> String:
	if thing == "something" or thing.ends_with("s"):
		return thing
	return ("an " if thing.left(1) in ["a", "e", "i", "o", "u"] else "a ") + thing if thing in ["pot", "pan", "bowl", "plate", "board", "spoon", "knife", "basket", "samosa", "cup of tea", "steamer", "cinnamon bun", "banana", "egg"] else "some " + thing
