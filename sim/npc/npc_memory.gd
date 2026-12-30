class_name NpcMemory extends RefCounted
## What people remember and how they feel about each other. Works the same for
## players and neighbours. Only those who saw or were told have a memory.
##
## A memory: {t, what, who, feeling, about, from, hop, key, thing, told: [ids]}
##   who      the one who did it, or whom it is about (ill, died)
##   about    the one it was done to
##   from     who told them, 0 when they were there themselves
##   key      the same for everybody who knows of this one thing
## How strong it is now is worked out when somebody asks, so nothing ticks.

static var _d: Dictionary = Data.dict("npc").memory
static var _r: Dictionary = Data.dict("npc").relations


static func key(sim: Sim, what: String, who: int, about: int) -> String:
	return "%s:%d:%d:%d" % [what, who, about, sim.clock.day()]


## Someone was there. `by` makes it weigh more or less than usual.
static func add(sim: Sim, p: Person, what: String, who: int, about: int, thing: String = "", by: float = 1.0) -> Dictionary:
	var kind: Dictionary = _d.kinds[what]
	var k: String = key(sim, what, who, about)
	var m: Dictionary = having(p, k)
	if m.is_empty() and what == "ill":
		m = latest(p, what, who)  # the same illness, still going on
		if not m.is_empty():
			m.key = k
			m.told = []
	var feeling: float = clampf(float(kind.feeling) * by, -100.0, 100.0)
	if not m.is_empty():
		if int(m.from) != 0:  # heard first, now seen
			m.from = 0
			m.hop = 0
			warm(sim, p, who, float(kind.warmth) * by * 0.5)
		elif what in ["fed", "helped"]:
			feeling *= 0.4  # the third bowl on one day is still kind
			warm(sim, p, who, float(kind.warmth) * by * 0.3)
			m.feeling = clampf(float(m.feeling) + feeling * 0.3, -100.0, 100.0)
			m.t = sim.clock.t
			return m
		m.feeling = feeling if absf(feeling) > absf(float(m.feeling)) else m.feeling
		m.t = sim.clock.t
		return m
	m = {"t": sim.clock.t, "what": what, "who": who, "feeling": feeling, "about": about, "from": 0, "hop": 0, "key": k, "thing": thing, "told": []}
	_keep(sim, p, m)
	if who != p.id:
		warm(sim, p, who, float(kind.warmth) * by)
	return m


## Someone was told. It weighs less, and least from people they do not trust.
static func hear(sim: Sim, p: Person, news: Dictionary, teller: int) -> Dictionary:
	if not having(p, news.key).is_empty() or int(news.hop) >= int(_d.hops_most):
		return {}
	if news.what == "ill" and sim.clock.t - float(latest(p, "ill", news.who).get("t", -INF)) < Clock.per_day():
		return {}
	var trust: float = float(_d.hear_share) * clampf(0.75 + warmth(p, teller) / 200.0, 0.3, 1.1)
	if int(news.about) != p.id and int(news.about) > 0:
		trust *= clampf(0.8 + warmth(p, news.about) / 150.0, 0.5, 1.3)
	var m: Dictionary = {"t": float(news.t), "what": news.what, "who": news.who, "feeling": float(news.feeling) * trust, "about": news.about, "from": teller, "hop": int(news.hop) + 1, "key": news.key, "thing": news.thing, "told": [teller]}
	if news.what == "died":
		m.feeling = -maxf(warmth(p, news.who) * float(_d.grief_per_warmth), 8.0)
	_keep(sim, p, m)
	if int(news.who) != p.id:
		warm(sim, p, news.who, float(_d.kinds[news.what].warmth) * trust * (0.6 if int(news.about) != p.id else 1.0))
	return m


static func having(p: Person, k: String) -> Dictionary:
	for m: Dictionary in p.memories:
		if m.key == k:
			return m
	return {}


## The latest memory of this kind about someone, or {}.
static func latest(p: Person, what: String, who: int) -> Dictionary:
	for n: int in range(p.memories.size() - 1, -1, -1):
		var m: Dictionary = p.memories[n]
		if m.what == what and int(m.who) == who:
			return m
	return {}


## The feeling that is left by now. Strong ones fade more slowly.
static func now(sim: Sim, m: Dictionary) -> float:
	var days: float = float(_d.kinds[m.what].days)
	if absf(float(m.feeling)) >= float(_d.strong):
		days *= float(_d.strong_slower)
	return float(m.feeling) * pow(0.5, (sim.clock.t - float(m.t)) / Clock.per_day() / days)


## What they feel they owe someone, or hold against them, from what was done to
## them and to those they love. Below zero is a grudge.
static func owes(sim: Sim, p: Person, to: int) -> float:
	var sum: float = 0.0
	for m: Dictionary in p.memories:
		if int(m.who) == to and int(m.about) == p.id and m.what not in ["ill", "died", "got_job", "lost_job", "moved_in"]:
			sum += now(sim, m)
	return sum


## The worst thing they know this person did: {} or a memory.
static func worst(sim: Sim, p: Person, of: int) -> Dictionary:
	var out: Dictionary = {}
	var low: float = -8.0
	for m: Dictionary in p.memories:
		if int(m.who) == of and m.what in ["robbed", "stole", "insulted"]:
			var f: float = now(sim, m)
			if f < low:
				low = f
				out = m
	return out


## The dead they still grieve for: {who, weight}, or {}.
static func grief(sim: Sim, p: Person) -> Dictionary:
	var out: Dictionary = {}
	for m: Dictionary in p.memories:
		if m.what == "died":
			var f: float = -now(sim, m)
			if f >= 14.0 and f > float(out.get("weight", 0.0)):
				out = {"who": int(m.who), "weight": f}
	return out


# --- Warmth ---

static func tie(p: Person, to: int) -> Dictionary:
	if not p.relations.has(to):
		p.relations[to] = {"kind": "neighbour", "warmth": float(_r.start)}
	return p.relations[to]


static func warmth(p: Person, to: int) -> float:
	var t: Dictionary = p.relations.get(to, {})
	return float(t.get("warmth", _r.start))


static func is_family(p: Person, to: int) -> bool:
	return p.relations.get(to, {}).get("kind", "") in _r.family


static func warm(sim: Sim, p: Person, to: int, by: float) -> void:
	if to == p.id or to <= 0 or sim.person(to) == null or by == 0.0:
		return
	var t: Dictionary = tie(p, to)
	var w: float = float(t.warmth)
	# The nearer to the end of the scale, the less one more thing moves it.
	var room: float = (100.0 - w) / 100.0 if by > 0.0 else (100.0 + w) / 100.0
	t.warmth = clampf(w + by * minf(room * 1.2, 1.0), -100.0, 100.0)
	if t.kind == "neighbour" and float(t.warmth) >= float(_r.friend_from):
		t.kind = "friend"


## Once a day: feelings settle a little, and what has faded is forgotten.
static func new_day(sim: Sim, p: Person) -> void:
	for id: int in p.relations:
		var t: Dictionary = p.relations[id]
		var rest: float = float(_r.rest.family) if t.kind in _r.family else float(_r.rest.get(t.kind, _r.rest.neighbour))
		t.warmth = lerpf(float(t.warmth), rest, float(_r.drift_per_day))
	for n: int in range(p.memories.size() - 1, -1, -1):
		if absf(now(sim, p.memories[n])) < float(_d.gone_below):
			p.memories.remove_at(n)


static func _keep(sim: Sim, p: Person, m: Dictionary) -> void:
	p.memories.append(m)
	if p.memories.size() <= int(_d.most):
		return
	var weakest: int = 0
	var least: float = INF
	for n: int in p.memories.size():
		var f: float = absf(now(sim, p.memories[n]))
		if f < least:
			least = f
			weakest = n
	p.memories.remove_at(weakest)


# --- Telling ---

## The most interesting thing one person knows and has not told the other. {} if none.
static func news_for(sim: Sim, p: Person, to: Person) -> Dictionary:
	var out: Dictionary = {}
	var most: float = float(_d.tell_least)
	var gossip: float = 0.4 + float(p.traits.get("gossip", 0.4)) * 1.2
	for m: Dictionary in p.memories:
		if to.id in m.told or int(m.who) == to.id or int(m.about) == to.id and m.what != "robbed" or int(m.hop) >= int(_d.hops_most):
			continue
		var whom: Person = sim.person(m.who)
		if m.what in ["ill", "died", "moved_in"] and whom != null and (whom.home == to.home or is_family(to, whom.id)):
			continue  # nobody tells a daughter that her mother is ill
		if sim.clock.t - float(m.t) > float(_d.news_days) * Clock.per_day():
			continue
		var mine: float = 1.0 if int(m.about) == p.id or m.what in ["ill", "died"] else gossip
		var f: float = absf(now(sim, m)) * float(_d.kinds[m.what].news) * mine
		if f > most:
			most = f
			out = m
	return out


## They have spoken of this death with each other, so it is no news between them.
static func both_know(p: Person, o: Person, dead: int) -> void:
	for a: Array in [[p, o], [o, p]]:
		var m: Dictionary = latest(a[0], "died", dead)
		if not m.is_empty() and a[1].id not in m.told:
			mark_told(m, a[1].id)


## The latest kind thing `p` knows that this person did for somebody else.
static func good_deed(sim: Sim, p: Person, of: int) -> Dictionary:
	for n: int in range(p.memories.size() - 1, -1, -1):
		var m: Dictionary = p.memories[n]
		if int(m.who) == of and int(m.about) != p.id and m.what in ["fed", "saved", "cured", "helped"] and sim.clock.t - float(m.t) < float(_d.news_days) * Clock.per_day():
			return m
	return {}


static func mark_told(m: Dictionary, to: int) -> void:
	(m.told as Array).append(to)
	if m.told.size() > int(_d.told_most):
		m.told.pop_front()
