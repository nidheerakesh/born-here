class_name NpcAi extends RefCounted
## The optional layer: a language model may colour what the neighbours say, plan
## and feel. Everything works without it. It is asked a counted number of times
## a day, never waited for, and what it answers is only a wish: each part is
## checked here, and what does not pass is left to the code layer.

const ORDER: Array[String] = ["line", "react", "life", "plan"]
## What a plan may hold. These are tasks of the code layer, which go through
## the same verbs and checks as always.
const MAY_PLAN: Array[String] = ["cook", "shop", "cafe", "visit", "fun", "stroll", "wash", "bring", "home"]

static var _d: Dictionary = Data.dict("ai")

var on: bool = _d.on
## Anything with start(id, messages) and poll() -> [{id, text, error}].
var model: Object = null

var _day: int = -1
var _used: Dictionary = {}
var _waiting: Array[Dictionary] = []
var _out: Dictionary = {}
var _next: int = 1


# --- What is worth asking ---

func new_day(_n: NpcSystem, sim: Sim, p: Person) -> void:
	_ask(sim, "plan", p, {})
	if (sim.clock.day() + p.id) % int(_d.life_every_days) == 0:
		_ask(sim, "life", p, {})


## Something big has just happened to somebody.
func on_event(n: NpcSystem, sim: Sim, e: Dictionary) -> void:
	if e.type not in [&"died", &"theft", &"treated", &"gave", &"ate"]:
		return
	for p: Person in sim.living():
		if not n.minded(p) or p.memories.is_empty():
			continue
		var m: Dictionary = p.memories[-1]
		if float(m.t) == sim.clock.t and absf(float(m.feeling)) >= float(_d.react_from) and not m.has("asked"):
			m.asked = true
			_ask(sim, "react", p, {"memory": m.key})


## True when a line is on its way and the built-in answer can wait a little.
func wants_line(sim: Sim, p: Person, from: Person, reply: Dictionary) -> bool:
	return _ask(sim, "line", p, {"from": from.id, "text": String(reply.text).left(NpcSpeech.MOST)})


func _ask(sim: Sim, kind: String, p: Person, more: Dictionary) -> bool:
	if not on or not _may(sim, kind):
		return false
	if _waiting.size() >= int(_d.waiting_most):
		# The least pressing one makes room, if this one matters more.
		var last: int = 0
		for i: int in _waiting.size():
			if ORDER.find(_waiting[i].kind) >= ORDER.find(_waiting[last].kind):
				last = i
		if ORDER.find(_waiting[last].kind) <= ORDER.find(kind):
			return false
		_waiting.remove_at(last)
	_waiting.append({"kind": kind, "who": p.id, "t": sim.clock.t}.merged(more))
	return true


## Is there anything left for this kind today?
func _may(sim: Sim, kind: String) -> bool:
	if _day != sim.clock.day():
		_day = sim.clock.day()
		_used = {}
	var all: int = used_today()
	var limit: int = int(_d.calls_per_day) - (0 if kind == "line" else int(_d.keep_for_lines))
	return all < limit and int(_used.get(kind, 0)) < int(_d.most_for[kind])


func used_today() -> int:
	var sum: int = 0
	for k: String in _used:
		sum += int(_used[k])
	return sum


# --- Sending and receiving, a little each tick ---

func poll(n: NpcSystem, sim: Sim) -> void:
	if model == null:
		model = NpcModel.new()
	for a: Dictionary in model.call("poll"):
		var ask: Dictionary = _out.get(a.get("id", 0), {})
		_out.erase(a.get("id", 0))
		if not ask.is_empty():
			_use(n, sim, ask, _read(a) if not _stale(sim, ask) else {})
	for id: int in _out.keys():
		if _stale(sim, _out[id]):
			_out.erase(id)  # the answer, if it ever comes, is not looked at
	while _out.size() < int(_d.at_once) and not _waiting.is_empty():
		var best: int = 0
		for i: int in _waiting.size():
			if ORDER.find(_waiting[i].kind) < ORDER.find(_waiting[best].kind):
				best = i
		var ask: Dictionary = _waiting.pop_at(best)
		var p: Person = sim.person(ask.who)
		if _stale(sim, ask) or p == null or not p.alive or not _may(sim, ask.kind):
			continue
		_used[ask.kind] = int(_used.get(ask.kind, 0)) + 1
		_out[_next] = ask
		model.call("start", _next, NpcPrompt.messages(n, sim, p, ask))
		_next += 1


func _stale(sim: Sim, ask: Dictionary) -> bool:
	return sim.clock.t - float(ask.t) > float(_d.stale_min[ask.kind])


## The JSON object in an answer, or {} for anything else.
func _read(a: Dictionary) -> Dictionary:
	var text: Variant = a.get("text", "")
	if String(a.get("error", "")) != "" or typeof(text) != TYPE_STRING or (text as String).length() > int(_d.answer_most_chars):
		return {}
	var from: int = (text as String).find("{")
	var to: int = (text as String).rfind("}")
	if from < 0 or to <= from:
		return {}
	var json: JSON = JSON.new()
	if json.parse((text as String).substr(from, to - from + 1)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data


# --- Using an answer ---

func _use(n: NpcSystem, sim: Sim, ask: Dictionary, d: Dictionary) -> void:
	var p: Person = sim.person(ask.who)
	if p == null or not p.alive:
		return
	match ask.kind:
		"line": _use_line(n, sim, ask, d)
		"plan":
			for w: Variant in _list(d, "plan").slice(0, int(_d.plan_most)):
				_plan(n, sim, p, w)
		"react":
			_feel(sim, p, d)
			_plan(n, sim, p, d.get("then"), true)
			if p.is_awake() and p.place != "street":
				NpcTalk.speak(sim, p, line_of(d))
		"life": _use_life(n, sim, p, d)


## A line that may be said, or "" when it says too much or tells somebody what to do.
static func line_of(d: Dictionary) -> String:
	var raw: Variant = d.get("say", "")
	if typeof(raw) != TYPE_STRING:
		return ""
	var text: String = (raw as String).strip_escapes().strip_edges()
	return text if text.length() <= int(_d.words_most) and NpcWords.no_advice(text) else ""


func _use_line(n: NpcSystem, sim: Sim, ask: Dictionary, d: Dictionary) -> void:
	for r: Dictionary in n.replies:
		if int(r.by) == int(ask.who) and int(r.to) == int(ask.from) and r.get("text", "") == ask.text:
			var line: String = line_of(d)
			r.at = sim.clock.t  # no good line: the built-in one, now
			if line != "":
				r.line = line


## Small shifts in how they feel about people they know.
func _feel(sim: Sim, p: Person, d: Dictionary) -> void:
	var all: Variant = d.get("warmth")
	if typeof(all) != TYPE_DICTIONARY:
		return
	for name: Variant in (all as Dictionary).keys().slice(0, 3):
		var by: Variant = all[name]
		var o: Person = _someone(sim, p, name)
		if o != null and typeof(by) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(by)):
			NpcMemory.warm(sim, p, o.id, clampf(float(by), -float(_d.feeling_most), float(_d.feeling_most)))


## One wish for the day: {do, hour, who?, kind?}. It only makes the thing more
## likely around that hour; whether it can be done is found out by doing it.
func _plan(n: NpcSystem, sim: Sim, p: Person, raw: Variant, now: bool = false) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		return
	var w: Dictionary = raw
	var hour: Variant = w.get("hour", sim.clock.hour())
	if typeof(w.get("do")) != TYPE_STRING or w["do"] not in MAY_PLAN or typeof(hour) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(hour)):
		return
	var out: Dictionary = {"do": w["do"], "hour": sim.clock.hour() if now else clampf(float(hour), 0.0, 24.0)}
	if out["do"] in ["visit", "bring"]:
		var o: Person = _someone(sim, p, w.get("who"))
		if o == null:
			return
		out["who"] = o.id
	if typeof(w.get("kind")) == TYPE_STRING and Data.dict("npc").fun.kinds.has(w.kind):
		out["kind"] = w.kind
	var plan: Array = n.mind(p).plan
	if plan.size() < int(_d.plan_most):
		plan.append(out)


func _use_life(n: NpcSystem, sim: Sim, p: Person, d: Dictionary) -> void:
	match d.get("choice"):
		"want_job":
			if typeof(d.get("job")) == TYPE_STRING and Data.dict("jobs").has(d.job):
				n.mind(p)["wish"] = d.job
		"new_goal":
			for g: Array in Data.dict("npc").newcomers.goals:
				if typeof(d.get("goal")) == TYPE_STRING and g[0] == d.goal:
					p.traits["goal"] = {"for": g[0], "coins": g[1]}
		"make_peace":
			var o: Person = _someone(sim, p, d.get("who"))
			if o != null and NpcMemory.warmth(p, o.id) < 0.0:
				NpcMemory.warm(sim, p, o.id, float(_d.feeling_most))


## Somebody alive whom they know, by name. Anything else is nobody.
static func _someone(sim: Sim, p: Person, name: Variant) -> Person:
	if typeof(name) != TYPE_STRING:
		return null
	for id: int in p.relations:
		var o: Person = sim.person(id)
		if o != null and o.alive and o.name == name:
			return o
	return null


static func _list(d: Dictionary, key: String) -> Array:
	var raw: Variant = d.get(key)
	return raw if typeof(raw) == TYPE_ARRAY else []


## Only the count is kept. What was asked is not worth keeping: the code layer
## answers in its place.
func to_dict() -> Dictionary:
	return {"day": _day, "used": _used.duplicate()}


func from_dict(d: Dictionary) -> void:
	_day = d.get("day", -1)
	_used = (d.get("used", {}) as Dictionary).duplicate()
	_waiting.clear()
	_out.clear()
