class_name NpcTalk extends RefCounted
## Conversation: answers to whoever speaks, and neighbours talking to each
## other. News moves from one head to another only here, by being said aloud to
## somebody who stands near.

static var _d: Dictionary = Data.dict("npc").talk


# --- Saying things ---

static func speak(sim: Sim, p: Person, text: String, to: int = 0) -> bool:
	if text == "":
		return false
	var args: Dictionary = {"text": text.left(NpcSpeech.MOST)}
	if to > 0:
		args["to"] = to
	return sim.submit(p.id, &"say", args).ok


## A line to nobody in particular, or to `to`.
static func murmur(n: NpcSystem, sim: Sim, p: Person, group: String, to: int = 0, vars: Dictionary = {}) -> void:
	var you: Person = sim.person(to)
	speak(sim, p, NpcWords.pick(n, sim, p, group, {"you": you.name if you != null else "friend"}.merged(vars)), to)


## A line that comes a moment later, as people need a moment.
static func soon(n: NpcSystem, sim: Sim, p: Person, to: Person, group: String) -> void:
	if p == null or to == null or not n.minded(p):
		return
	for r: Dictionary in n.replies:
		if int(r.by) == p.id and r.get("group", "") == group:
			return
	n.replies.append({"at": sim.clock.t + _moment(sim), "by": p.id, "to": to.id, "group": group})


static func thank(n: NpcSystem, sim: Sim, p: Person, to: Person, group: String) -> void:
	if n.minded(p) and (p.home != to.home or sim.rng.randf() < 0.4):
		soon(n, sim, p, to, group)


static func _moment(sim: Sim) -> float:
	return sim.rng.randf_range(float(_d.reply_min[0]), float(_d.reply_min[1]))


# --- Hearing ---

static func heard(n: NpcSystem, sim: Sim, e: Dictionary) -> void:
	var from: Person = sim.person(e.actor)
	if from == null or not n.chat_of(from.id).is_empty():
		return
	if n.minded(from) and not from.is_player:
		return  # neighbours answer each other in go_on
	var to: Person = _meant_for(n, sim, from, int(e.data.get("to", 0)))
	if to == null:
		return
	var m: Dictionary = n.mind(to)
	m.waiting.erase(from.id)
	if to.activity.get("verb", "") == "sleep":
		_wake_up(n, sim, to, from, m)
		return
	if not to.is_awake():
		return
	var read: Dictionary = NpcReader.read(sim, from, to, e.data.text)
	_take_in(n, sim, to, from, read)
	var past: Array = m.spoken.get(from.id, [])
	past = past.filter(func(t: float) -> bool: return sim.clock.t - t < float(_d.one_speaker_min))
	if past.size() >= int(_d.one_speaker_most):
		return
	past.append(sim.clock.t)
	m.spoken[from.id] = past
	for r: Dictionary in n.replies:
		if int(r.by) == to.id and int(r.to) == from.id and r.has("read"):
			r.read = read
			r.text = e.data.text
			return
	var reply: Dictionary = {"at": sim.clock.t + _moment(sim), "by": to.id, "to": from.id, "read": read, "text": e.data.text}
	if n.ai.on and n.ai.wants_line(sim, to, from, reply):
		reply.at = sim.clock.t + float(Data.dict("ai").stale_min.line)
	n.replies.append(reply)


## The one spoken to, or the nearest who can hear.
static func _meant_for(n: NpcSystem, sim: Sim, from: Person, to: int) -> Person:
	if to > 0:
		var o: Person = sim.person(to)
		return o if o != null and o.alive and n.minded(o) else null
	var best: Person = null
	var least: float = float(_d.meet_m)
	for o: Person in sim.living():
		if o != from and n.minded(o) and o.place == from.place and NpcWalk.metres(from, o.pos) < least:
			least = NpcWalk.metres(from, o.pos)
			best = o
	return best


static func _wake_up(n: NpcSystem, sim: Sim, p: Person, from: Person, m: Dictionary) -> void:
	var night: bool = sim.clock.between(22, 5)
	if NpcMemory.warmth(p, from.id) < (35.0 if night else 0.0) or float(p.needs.energy) < 30.0:
		return
	if sim.submit(p.id, &"sleep", {"wake": true}).ok:
		m.task = {}
		NpcMind.wait(sim, m, 12.0)
		soon(n, sim, p, from, "asleep")


## What was said leaves its mark, whatever the answer is.
static func _take_in(n: NpcSystem, sim: Sim, p: Person, from: Person, read: Dictionary) -> void:
	match read.kind:
		"insult":
			NpcMemory.add(sim, p, "insulted", from.id, p.id, "", 0.8 + NpcMind.trait_of(p, "temper") * 0.6)
			for w: Person in sim.witnesses(from):
				if w != p and sim.near(w, from.pos, 8.0):
					NpcMemory.add(sim, w, "insulted", from.id, p.id, "", 0.4)
		"praise": NpcMemory.add(sim, p, "praised", from.id, p.id)
		"sorry":
			var bad: Dictionary = NpcMemory.worst(sim, p, from.id)
			if not bad.is_empty() and not bad.get("sorry", false):
				bad.sorry = true
				bad.feeling = float(bad.feeling) * (0.8 - NpcMind.trait_of(p, "kind") * 0.35)
				NpcMemory.add(sim, p, "sorry", from.id, p.id)
		"person":
			var o: Person = sim.person(read.who)
			if read.ill and o != null and o != p and o.alive:
				var m: Dictionary = NpcMemory.add(sim, p, "ill", o.id, o.id)
				m.from = from.id
			if read.dead and o != null and o != p and not o.alive:  # nobody believes it of the living
				if NpcMemory.latest(p, "died", o.id).is_empty():
					NpcSenses.grieve(sim, p, o)
					NpcMemory.latest(p, "died", o.id).from = from.id
				NpcMemory.both_know(p, from, o.id)
				NpcMind.cool(sim, n.mind(p), "sorry_%d_%d" % [from.id, o.id], 30.0 * Clock.per_day())


static func saw_gesture(n: NpcSystem, sim: Sim, e: Dictionary) -> void:
	var from: Person = sim.person(e.actor)
	var to: Person = sim.person(e.data.get("to", 0))
	if from == null or to == null or not from.is_player or n.minded(from) or not n.minded(to) or not to.is_awake():
		return
	n.mind(to).waiting.erase(from.id)
	var kind: String = e.data.kind
	if kind not in ["wave", "bow", "hug", "nod"]:
		return
	var warm: float = NpcMemory.warmth(to, from.id)
	var back: String = "shake_head" if warm < -10.0 or kind == "hug" and warm < 5.0 else "nod" if kind == "hug" and warm < 35.0 else kind
	n.replies.append({"at": sim.clock.t + _moment(sim), "by": to.id, "to": from.id, "gesture": back})


# --- Answers ---

static func answer(n: NpcSystem, sim: Sim) -> void:
	for r: Dictionary in n.replies.duplicate():
		if sim.clock.t < float(r.at) and not r.has("line"):
			continue
		n.replies.erase(r)
		var p: Person = sim.person(r.by)
		var o: Person = sim.person(r.to)
		if p == null or o == null or not p.is_awake() or not o.alive:
			continue
		if r.has("gesture"):
			sim.submit(p.id, &"gesture", {"kind": r.gesture, "to": o.id})
			continue
		if r.has("group"):
			speak(sim, p, NpcWords.pick(n, sim, p, r.group, {"you": o.name}), o.id)
			continue
		var line: String = r.get("line", "")
		if line == "":
			line = _reply(n, sim, p, o, r.read)
		elif r.read.kind == "come":
			_come(n, sim, p, o, r.read)
		speak(sim, p, line, o.id)
		n.mind(p).greeted[o.id] = sim.clock.t


## The built-in answer: what was said, who says it, how things stand between
## them, and how this person is.
static func _reply(n: NpcSystem, sim: Sim, p: Person, o: Person, read: Dictionary) -> String:
	var you: Dictionary = {"you": o.name}
	var warm: float = NpcMemory.warmth(p, o.id)
	var cold: float = float(Data.dict("npc").relations.cold)
	var bad: Dictionary = NpcMemory.worst(sim, p, o.id)
	if read.kind == "insult":
		return NpcWords.pick(n, sim, p, "insult.angry" if NpcMind.trait_of(p, "temper") > 0.35 or warm < 0.0 else "insult.calm", you)
	if read.kind == "sorry":
		return NpcWords.pick(n, sim, p, "sorry.hard" if warm < cold else "sorry.reply", you)
	if warm < cold or not bad.is_empty() and warm < 10.0:
		var why: String = "cold." + String(bad.what) if not bad.is_empty() and int(bad.from) == 0 and sim.rng.randf() < 0.65 else "cold"
		return NpcWords.pick(n, sim, p, why, you)
	var start: String = NpcWords.greeting(n, sim, p, o) + " " if read.hello and read.kind not in ["hello", "bye"] and _greets(n, sim, p, o) else ""
	match read.kind:
		"hello":
			var line: String = NpcWords.greeting(n, sim, p, o)
			var word: String = _of_them(n, sim, p, o)
			if word != "":
				return line + " " + word
			if NpcMind.illness(o) > 20.0 and sim.rng.randf() < 0.6:
				return line + " " + NpcWords.pick(n, sim, p, _ask_ill(o), you)
			return line + " " + NpcWords.pick(n, sim, p, "ask.how", you) if warm > 15.0 and sim.rng.randf() < 0.35 else NpcWords.with_tail(n, sim, p, line)
		"bye":
			return NpcWords.pick(n, sim, p, "bye.night" if sim.clock.between(20, 3) else "bye.family" if p.home == o.home else "bye", you)
		"how": return start + NpcWords.how(n, sim, p, o)
		"thanks": return NpcWords.pick(n, sim, p, "thanks.reply", you)
		"praise": return NpcWords.pick(n, sim, p, "praise.reply", you)
		"name": return NpcWords.pick(n, sim, p, "name", you)
		"want": return NpcWords.pick(n, sim, p, "want", you)
		"doing": return start + _doing(n, sim, p, o)
		"news": return start + _any_news(n, sim, p, o)
		"come": return _come(n, sim, p, o, read)
		"ask": return NpcWords.pick(n, sim, p, "ask.warm" if warm > 30.0 else "ask.some", you)
		"me": return NpcWords.pick(n, sim, p, "me.reply", you)
		"person": return start + _about(n, sim, p, o, read)
		"thing": return start + _thing(n, sim, p, o, read.thing)
		"yes", "no": return NpcWords.pick(n, sim, p, String(read.kind) + ".reply", you)
	return NpcWords.pick(n, sim, p, "unsure.question" if read.question else "unsure", you)


static func _greets(n: NpcSystem, sim: Sim, p: Person, o: Person) -> bool:
	return sim.clock.t - float(n.mind(p).greeted.get(o.id, -INF)) > float(_d.greet_again_h) * 60.0


static func _doing(n: NpcSystem, sim: Sim, p: Person, o: Person) -> String:
	var t: Dictionary = n.mind(p).task
	var vars: Dictionary = {"you": o.name}
	if not p.path.is_empty() and sim.map.place_at(p.path[-1]) != p.place:
		var to: String = sim.map.place_at(p.path[-1])
		if to == p.home:
			return NpcWords.pick(n, sim, p, "doing.walk.home", vars)
		vars["place"] = NpcWords.place_name(to)
		return NpcWords.pick(n, sim, p, "doing.walk", vars)
	var group: String = {"work": "work", "cook": "cook", "eat": "eat", "cafe": "eat", "shop": "shop", "fun": "fun", "rest": "rest", "sleep": "rest", "feed": "care", "water": "care", "bring": "care", "escort": "care", "funeral": "funeral", "mourn": "funeral"}.get(t.get("do", ""), "home")
	if group == "cook":
		vars["thing"] = t.get("dish", "something warm")
	elif group == "funeral":
		vars["who"] = sim.person(t.who).name
	return NpcWords.pick(n, sim, p, "doing." + group, vars)


static func _any_news(n: NpcSystem, sim: Sim, p: Person, o: Person) -> String:
	var m: Dictionary = NpcMemory.news_for(sim, p, o)
	if m.is_empty():
		return NpcWords.pick(n, sim, p, "news.none", {"you": o.name})
	NpcMemory.mark_told(m, o.id)
	NpcMemory.hear(sim, o, m, p.id)
	return NpcWords.news(n, sim, p, m, o)


static func _about(n: NpcSystem, sim: Sim, p: Person, o: Person, read: Dictionary) -> String:
	var who: Person = sim.person(read.who)
	var vars: Dictionary = {"you": o.name, "who": who.name, "place": NpcWords.place_name(who.home)}
	if read.dead and who != p and who != o:
		if who.alive:
			return NpcWords.pick(n, sim, p, "unsure", vars)
		return NpcWords.pick(n, sim, p, "comfort" if who.home == o.home or NpcMemory.is_family(o, who.id) else "news.reply.death", vars)
	if read.ill:
		return NpcWords.pick(n, sim, p, "news.reply.ill", vars)
	if who == o:
		return NpcWords.pick(n, sim, p, "person.self", vars)
	if who == p:
		return NpcWords.pick(n, sim, p, "person.me", vars)
	if not NpcMemory.latest(p, "died", who.id).is_empty():
		return NpcWords.pick(n, sim, p, "person.dead", vars)
	# Something they know about them, if they know something.
	var best: Dictionary = {}
	for m: Dictionary in p.memories:
		if int(m.who) == who.id and absf(NpcMemory.now(sim, m)) > absf(NpcMemory.now(sim, best) if not best.is_empty() else 7.0):
			best = m
	if not best.is_empty() and sim.rng.randf() < 0.75:
		NpcMemory.hear(sim, o, best, p.id)
		return NpcWords.news(n, sim, p, best, o)
	var warm: float = NpcMemory.warmth(p, who.id)
	if NpcMemory.is_family(p, who.id):
		vars["kin"] = p.relations[who.id].kind
		return NpcWords.pick(n, sim, p, "person.family", vars)
	if who.job != "" and sim.rng.randf() < 0.35:
		vars["place"] = NpcWords.place_name(Data.dict("jobs")[who.job].place)
		return NpcWords.pick(n, sim, p, "person.work", vars)
	return NpcWords.pick(n, sim, p, "person.like" if warm > 25.0 else "person.dislike" if warm < -4.0 else "person.plain", vars)


static func _thing(n: NpcSystem, sim: Sim, p: Person, o: Person, thing: String) -> String:
	var dishes: Array = n.home_of(p.home).dishes
	var last: String = dishes[-1].name if not dishes.is_empty() else "bread and tea"
	return NpcWords.pick(n, sim, p, "thing." + thing, {"you": o.name, "thing": last})


## Whether they come along is up to them: who asks, and what they are in the middle of.
static func _come(n: NpcSystem, sim: Sim, p: Person, o: Person, read: Dictionary) -> String:
	var you: Dictionary = {"you": o.name}
	if p.health < 12.0:
		return NpcWords.pick(n, sim, p, "come.weak", you)
	var close: bool = NpcMemory.warmth(p, o.id) >= float(_d.come_warmth)
	var m: Dictionary = n.mind(p)
	if not close or m.task.get("do", "") in ["work", "cook", "funeral", "escort"]:
		return NpcWords.pick(n, sim, p, "come.no", you)
	var place: String = "clinic" if read.thing == "clinic" else ""
	m.task = {"do": "along", "with": o.id, "place": place, "score": 80.0, "since": sim.clock.t, "until": sim.clock.t + float(_d.come_min) + (40.0 if place != "" else 0.0)}
	m.hold = 0.0
	return NpcWords.pick(n, sim, p, "come.yes", you)


# --- Meeting ---

static func _talks(n: NpcSystem, p: Person) -> bool:
	return p.is_awake() and p.path.is_empty() and n.chat_of(p.id).is_empty() and n.mind(p).task.get("do", "") not in ["funeral", "feed", "water", "clinic"]


## Standing near somebody for a while leads to a word or two.
static func meet(n: NpcSystem, sim: Sim, p: Person, m: Dictionary) -> void:
	_check_ignored(n, sim, p, m)
	for o: Person in sim.people.values():
		if o == p or not o.alive or o.place != p.place or absf(o.pos.x - p.pos.x) > float(_d.meet_m) or absf(o.pos.z - p.pos.z) > float(_d.meet_m) or not o.is_awake():
			continue
		if not _talks(n, p):
			return
		if not n.minded(o):
			_see_player(n, sim, p, o, m)
			continue
		if not _talks(n, o) or p.id > o.id and sim.rng.randf() < 0.5:
			continue
		var social: float = NpcMind.trait_of(p, "social")
		var wait: float = float(_d.again_min) * (1.7 - social) * (1.5 if p.home == o.home else 1.0)
		if sim.clock.t - float(m.talked.get(o.id, -INF)) < wait or sim.rng.randf() > 0.15 + 0.55 * social:
			continue
		NpcSenses.look(sim, p, o)
		if NpcMemory.warmth(p, o.id) < float(Data.dict("npc").relations.cold):
			if NpcWork.is_thief(sim, p, o.id):
				_watch(n, sim, p, o, m)
			continue
		m.talked[o.id] = sim.clock.t
		n.mind(o).talked[p.id] = sim.clock.t
		n.chats.append({"a": p.id, "b": o.id, "at": sim.clock.t + 0.2, "who": p.id, "n": 0, "most": sim.rng.randi_range(int(_d.turns[0]), int(_d.turns[1])), "last": "", "done": []})
		return


static func _watch(n: NpcSystem, sim: Sim, p: Person, o: Person, m: Dictionary) -> void:
	if NpcMind.ready(sim, m, "watch_%d" % o.id):
		NpcMind.cool(sim, m, "watch_%d" % o.id, 100.0)
		soon(n, sim, p, o, "watch")


## A neighbour says hello to a player, or keeps an eye on one.
static func _see_player(n: NpcSystem, sim: Sim, p: Person, o: Person, m: Dictionary) -> void:
	NpcSenses.look(sim, p, o)
	if NpcWork.is_thief(sim, p, o.id):
		_watch(n, sim, p, o, m)
		return
	if not _greets(n, sim, p, o) or NpcMemory.warmth(p, o.id) < 0.0 or sim.rng.randf() > 0.3 + 0.6 * NpcMind.trait_of(p, "social"):
		return
	m.greeted[o.id] = sim.clock.t
	var line: String = NpcWords.greeting(n, sim, p, o)
	var word: String = _of_them(n, sim, p, o)
	if word != "":
		line += " " + word
	elif NpcMind.illness(o) > 20.0:
		line += " " + NpcWords.pick(n, sim, p, _ask_ill(o), {"you": o.name})
	if speak(sim, p, line, o.id):
		m.waiting[o.id] = sim.clock.t + float(_d.ignored_min)


## What they have on their mind about the person before them: a loss they heard of,
## or something good that this person did. Each is said once. "" for nothing.
static func _of_them(n: NpcSystem, sim: Sim, p: Person, o: Person) -> String:
	if p.home == o.home:
		return ""
	var m: Dictionary = n.mind(p)
	var dead: Person = NpcVisit.known_loss(sim, p, o)
	if dead != null and NpcMind.ready(sim, m, "sorry_%d_%d" % [o.id, dead.id]):
		NpcMind.cool(sim, m, "sorry_%d_%d" % [o.id, dead.id], 30.0 * Clock.per_day())
		NpcMemory.both_know(p, o, dead.id)
		return NpcWords.pick(n, sim, p, "comfort", {"you": o.name, "who": dead.name})
	var deed: Dictionary = NpcMemory.good_deed(sim, p, o.id)
	if deed.is_empty() or int(deed.about) == o.id or not NpcMind.ready(sim, m, "deed_%d" % o.id):
		return ""
	NpcMind.cool(sim, m, "deed_%d" % o.id, float(Data.dict("npc").memory.news_days) * Clock.per_day())
	return NpcWords.pick(n, sim, p, "greet.deed", {"you": o.name, "about": sim.person(deed.about).name})


static func _ask_ill(o: Person) -> String:
	return "ask.cough" if o.conditions.any(func(c: Dictionary) -> bool: return "cough" in c.signs) else "ask.ill"


## Said hello and got nothing back, though the other stood right there. A player may be
## typing, busy or simply quiet, so nobody holds silence against them.
static func _check_ignored(_n: NpcSystem, sim: Sim, p: Person, m: Dictionary) -> void:
	for id: int in m.waiting.keys():
		if sim.clock.t < float(m.waiting[id]):
			continue
		m.waiting.erase(id)
		var o: Person = sim.person(id)
		if o != null and not o.is_player and o.is_awake() and o.place == p.place and sim.near(p, o.pos, float(_d.meet_m)):
			NpcMemory.add(sim, p, "ignored", id, p.id)


## A wave or a word to somebody who comes the other way.
static func pass_by(n: NpcSystem, sim: Sim, p: Person, m: Dictionary) -> void:
	for o: Person in sim.people.values():
		if o == p or not o.alive or o.place != p.place or absf(o.pos.x - p.pos.x) > 5.0 or absf(o.pos.z - p.pos.z) > 5.0 or not o.is_awake() or p.home == o.home:
			continue
		if not _greets(n, sim, p, o):
			continue
		m.greeted[o.id] = sim.clock.t
		if NpcMemory.warmth(p, o.id) < -10.0:
			continue
		if NpcMemory.warmth(p, o.id) > 15.0 and sim.rng.randf() < 0.5:
			speak(sim, p, NpcWords.greeting(n, sim, p, o), o.id)
		else:
			sim.submit(p.id, &"gesture", {"kind": "wave", "to": o.id})
		return


## Telling those near where one is off to. Those with time may come.
static func invite(n: NpcSystem, sim: Sim, p: Person, kind: String, place: String) -> void:
	var near: Array[Person] = []
	for o: Person in sim.living():
		if o != p and o.is_awake() and o.place == p.place and sim.near(p, o.pos, float(_d.meet_m) + 2.0) and NpcMemory.warmth(p, o.id) > 5.0:
			near.append(o)
	if near.is_empty() or place == p.place or place == p.home:
		return
	speak(sim, p, NpcWords.pick(n, sim, p, "invite", {"you": near[0].name, "place": NpcWords.place_name(place), "thing": Data.dict("lines").doing[kind]}), near[0].id)
	for o: Person in near:
		if n.minded(o) and NpcMemory.warmth(o, p.id) > 0.0:
			n.mind(o).invite = {"kind": kind, "place": place, "by": p.id, "until": sim.clock.t + float(Data.dict("npc").fun.invite_min)}


# --- A conversation between two neighbours ---

static func go_on(n: NpcSystem, sim: Sim) -> void:
	var due: Array[Dictionary] = []
	for c: Dictionary in n.chats:
		if sim.clock.t >= float(c.at):
			due.append(c)
	for c: Dictionary in due:
		var a: Person = sim.person(c.a)
		var b: Person = sim.person(c.b)
		if not a.is_awake() or not b.is_awake() or a.place != b.place or not sim.near(a, b.pos, float(_d.meet_m) + 2.0):
			n.chats.erase(c)
			continue
		var p: Person = sim.person(c.who)
		var o: Person = b if p == a else a
		c.n = int(c.n) + 1
		c.at = sim.clock.t + sim.rng.randf_range(float(_d.turn_min[0]), float(_d.turn_min[1]))
		_turn(n, sim, c, p, o)
		if c.last == "bye" or int(c.n) > int(c.most) + 3:
			n.chats.erase(c)
			NpcMemory.warm(sim, a, b.id, 0.8)
			NpcMemory.warm(sim, b, a.id, 0.8)


static func _turn(n: NpcSystem, sim: Sim, c: Dictionary, p: Person, o: Person) -> void:
	var you: Dictionary = {"you": o.name}
	var line: String = ""
	var next: String = "react"
	var stay: bool = false  # the same one goes on
	match c.last:
		"greet":
			n.mind(p).greeted[o.id] = sim.clock.t
			line = NpcWords.greeting(n, sim, p, o)
		"how":
			line = NpcWords.how(n, sim, p, o)
			if NpcWords.state(sim, p) == "grief":
				NpcMemory.both_know(p, o, NpcMemory.grief(sim, p).who)
		"topic": line = NpcWords.pick(n, sim, p, "small.reply", you)
		"joke":
			sim.submit(p.id, &"gesture", {"kind": "laugh", "to": o.id})
			line = NpcWords.pick(n, sim, p, "small.reply", you)
		"comfort":
			line = NpcWords.pick(n, sim, p, "comfort.reply", you)
			if sim.near(p, o.pos, 1.9):
				sim.submit(o.id, &"gesture", {"kind": "hug", "to": p.id})
		"news.death", "news.ill", "news.bad", "news.good", "news.plain", "news.known":
			line = NpcWords.pick(n, sim, p, "news.reply." + String(c.last).trim_prefix("news."), you)
		_:
			var move: Array = _move(n, sim, c, p, o)
			line = move[0]
			next = move[1]
	if next == "react":
		stay = true
	speak(sim, p, line, o.id)
	c.last = next
	c.who = p.id if stay else o.id


## Something new to say: [line, what it is].
static func _move(n: NpcSystem, sim: Sim, c: Dictionary, p: Person, o: Person) -> Array:
	var you: Dictionary = {"you": o.name}
	var done: Array = c.done
	if int(c.n) == 1 and _greets(n, sim, p, o):
		n.mind(p).greeted[o.id] = sim.clock.t
		return [NpcWords.greeting(n, sim, p, o), "greet"]
	if int(c.n) >= int(c.most):
		return [NpcWords.pick(n, sim, p, "bye.family" if p.home == o.home else "bye", you), "bye"] if p.home != o.home else ["", "bye"]
	if "comfort" not in done:
		done.append("comfort")
		var sad: Dictionary = NpcMemory.grief(sim, o)
		if not sad.is_empty() and float(sad.weight) > 25.0 and not NpcMemory.latest(p, "died", sad.who).is_empty():
			NpcMemory.both_know(p, o, sad.who)
			return [NpcWords.pick(n, sim, p, "comfort", {"you": o.name, "who": sim.person(sad.who).name}), "comfort"]
		if NpcMind.illness(o) > 25.0:
			return [NpcWords.pick(n, sim, p, "comfort.ill", you), "comfort"]
	var asked: String = "how_%d" % o.id
	if NpcMind.ready(sim, n.mind(p), asked) and (p.home != o.home or NpcMind.illness(o) > 15.0) and sim.rng.randf() < 0.6:
		NpcMind.cool(sim, n.mind(p), asked, float(_d.ask_again_h) * 60.0)
		return [NpcWords.pick(n, sim, p, "ask.how", you), "how"]
	if "news%d" % p.id not in done:
		var m: Dictionary = NpcMemory.news_for(sim, p, o)
		if not m.is_empty():
			if absf(NpcMemory.now(sim, m)) < 30.0:
				done.append("news%d" % p.id)
			NpcMemory.mark_told(m, o.id)
			var knew: bool = NpcMemory.hear(sim, o, m, p.id).is_empty()
			var line: String = NpcWords.news(n, sim, p, m, o)
			var kind: String = "news.death" if m.what == "died" else "news.ill" if m.what == "ill" else "news.bad" if float(m.feeling) < 0.0 and m.what in ["robbed", "stole", "insulted"] else "news.good" if m.what in ["fed", "saved", "cured", "helped", "visited"] else "news.plain"
			return [line, "news.known" if knew else kind]
	if sim.rng.randf() < 0.18:
		return [NpcWords.pick(n, sim, p, "joke", you), "joke"]
	var group: String = "small"
	var roll: float = sim.rng.randf()
	if roll < 0.18:
		group = "small.goal"
	elif roll < 0.4 and p.job != "":
		group = "small.work"
	elif roll < 0.52 and sim.clock.between(17, 22):
		group = "small.evening"
	return [NpcWords.pick(n, sim, p, group, you), "topic"]
