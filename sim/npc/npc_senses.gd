class_name NpcSenses extends RefCounted
## Turns what happens into memories, for the people who were there and nobody else.


static func on_event(n: NpcSystem, sim: Sim, e: Dictionary) -> void:
	match e.type:
		&"gave": _gave(n, sim, e)
		&"ate", &"drank": _fed(n, sim, e)
		&"treated": _treated(sim, e)
		&"theft": _theft(n, sim, e)
		&"died": _died(n, sim, e)
		&"fell_ill", &"got_worse": _ill(sim, sim.person(e.actor))
		&"fainted": _ill(sim, sim.person(e.actor))
		&"got_job", &"lost_job": _job(sim, e)
		&"woke":
			if n.minds.has(e.actor):
				n.minds[e.actor].hold = 0.0


static func thing_name(kind: String) -> String:
	return String(Data.dict("items").get(kind, {}).get("name", "something")).to_lower()


static func is_food(kind: String) -> bool:
	return Data.dict("ingredients").kinds.has(kind) or Data.dict("items").get(kind, {}).has("ready")


## How badly someone needed it: 1 for a small present, much more for the starving.
static func _need(p: Person) -> float:
	var by: float = 1.0
	if float(p.needs.hunger) < 35.0:
		by += 0.4
	if NpcMind.illness(p) > 25.0:
		by += 0.3
	if p.health < 30.0:
		by += 0.5
	return by


static func _gave(n: NpcSystem, sim: Sim, e: Dictionary) -> void:
	var to: Person = sim.person(e.data.get("to", 0))
	var from: Person = sim.person(e.actor)
	if to == null or from == null or to.home == from.home and _need(to) < 1.3:
		return
	var what: String = "fed" if is_food(e.data.kind) and _need(to) > 1.2 else "helped"
	NpcMemory.add(sim, to, what, from.id, to.id, thing_name(e.data.kind), _need(to))
	NpcTalk.thank(n, sim, to, from, "gift.thanks" if what == "helped" else "bring.thanks")
	_noticed(sim, what, from, to, thing_name(e.data.kind))


static func _fed(n: NpcSystem, sim: Sim, e: Dictionary) -> void:
	var by: Person = sim.person(e.data.get("fed_by", 0))
	var p: Person = sim.person(e.actor)
	if by == null or p == null or by == p:
		return
	NpcMemory.add(sim, p, "fed", by.id, p.id, String(e.data.get("food", "")).to_lower(), _need(p))
	if e.type == &"ate":
		NpcTalk.thank(n, sim, p, by, "fed.thanks")
	_noticed(sim, "fed", by, p, String(e.data.get("food", "")).to_lower())


## Kind deeds are seen by those who stand near, and are worth a word later.
static func _noticed(sim: Sim, what: String, who: Person, about: Person, thing: String) -> void:
	for w: Person in sim.witnesses(who):
		if w != about and (w.home != about.home or who.home != about.home):  # within one home it is nothing special
			var m: Dictionary = NpcMemory.add(sim, w, what, who.id, about.id, thing, 0.3)
			m.told = []


static func _treated(sim: Sim, e: Dictionary) -> void:
	var p: Person = sim.person(e.actor)
	var by: Person = sim.person(e.data.get("paid_by", 0))
	if by != null and by != p:
		NpcMemory.add(sim, p, "cured", by.id, p.id, String(e.data.condition).replace("_", " "))
	for w: Person in sim.people.values():
		if w != p and w.alive and w.place == p.place and w.activity.get("verb", "") == "work" and sim.near(w, p.pos, 8.0):
			NpcMemory.add(sim, p, "treated", w.id, p.id)


## Only people in `seen_by` know who it was. Whoever was robbed and saw nothing knows nothing.
static func _theft(n: NpcSystem, sim: Sim, e: Dictionary) -> void:
	var thing: String = thing_name(e.data.get("kind", ""))
	var owner: int = int(String(e.data.owner).substr(2)) if String(e.data.owner).begins_with("p:") else 0
	var worth: float = clampf(_worth(sim, e.data) / 60.0, 0.45, 1.25)
	var shouted: bool = false
	for id: int in e.data.get("seen_by", []):
		var w: Person = sim.person(id)
		if w == null or w.id == e.actor:
			continue
		if w.id == owner:
			NpcMemory.add(sim, w, "robbed", e.actor, w.id, thing, worth)
		elif owner > 0 and sim.person(owner) != null and sim.person(owner).home == w.home:
			NpcMemory.add(sim, w, "robbed", e.actor, owner, thing, worth * 0.8)
		else:
			var mine: bool = owner == 0 and w.job != "" and Data.dict("jobs")[w.job].payer == e.data.owner
			var fond: float = NpcMemory.warmth(w, e.actor)
			NpcMemory.add(sim, w, "stole", e.actor, owner, thing, worth * (1.5 if mine else 0.5 if fond > 50.0 else 1.0))
		if not shouted and n.minded(w):
			shouted = true
			NpcTalk.soon(n, sim, w, sim.person(e.actor), "theft.shout")


static func _worth(sim: Sim, d: Dictionary) -> float:
	var row: Dictionary = Data.dict("prices").get(d.get("kind", ""), {})
	if row.has("each"):
		return float(row.each)
	var i: Item = sim.item(d.get("item", 0))
	return float(row.get("per_g", 0.05)) * float(d.get("amount", i.amount if i != null else 100.0))


## Those at home or near know at once. The rest hear it from someone, or as word
## gets round in a day, which the needs system keeps count of.
static func _died(n: NpcSystem, sim: Sim, e: Dictionary) -> void:
	var dead: Person = sim.person(e.actor)
	for p: Person in sim.living():
		if p.home == dead.home or p.place == dead.place and sim.near(p, dead.pos, float(Data.dict("body").see_m)):
			grieve(sim, p, dead)
	NpcFuneral.plan(n, sim, dead, String(e.data.get("cause", "")))


static func grieve(sim: Sim, p: Person, dead: Person) -> void:
	var w: float = NpcMemory.warmth(p, dead.id) * float(Data.dict("npc").memory.grief_per_warmth)
	var m: Dictionary = NpcMemory.add(sim, p, "died", dead.id, dead.id, "", 1.0)
	m.feeling = -clampf(w, 8.0, 100.0)


## People who live with someone, or stand near enough to hear the cough, know.
static func _ill(sim: Sim, p: Person) -> void:
	if p == null or not p.alive or NpcMind.illness(p) < 20.0:
		return
	for w: Person in sim.living():
		if w != p and w.is_awake() and w.place == p.place and sim.near(w, p.pos, 12.0):
			NpcMemory.add(sim, w, "ill", p.id, p.id)


## Seeing somebody who looks ill. Called now and then for people in one room.
static func look(sim: Sim, w: Person, p: Person) -> void:
	if NpcMind.illness(p) >= 20.0 and p.conditions.any(func(c: Dictionary) -> bool: return not c.signs.is_empty()):
		NpcMemory.add(sim, w, "ill", p.id, p.id)
	elif NpcMind.illness(p) < 12.0:  # up and well again
		w.memories.erase(NpcMemory.latest(w, "ill", p.id))


static func _job(sim: Sim, e: Dictionary) -> void:
	var p: Person = sim.person(e.actor)
	var what: String = String(e.type)
	NpcMemory.add(sim, p, what, p.id, p.id, e.data.job)
	for w: Person in sim.living():
		if w != p and w.is_awake() and (w.home == p.home and w.place == p.place or w.job == e.data.job and w.place == p.place):
			NpcMemory.add(sim, w, what, p.id, p.id, e.data.job, 0.7)
