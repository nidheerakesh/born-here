class_name NpcReader extends RefCounted
## What a typed sentence is about, read in the simplest way there is: by the
## words in it. The words are speech and nothing else.

static var _l: Dictionary = Data.dict("lines")
static var _r: Dictionary = _l.read
const ILL: Array[String] = ["ill", "sick", "unwell", "coughing", "fever", "dying", "weak", "not well"]
const DEAD: Array[String] = ["dead", "died", "passed away"]
## Words that turn a sentence round: "she is not ill", "he isnt sick any more".
const NOT: Array[String] = ["not", "isnt", "never", "wasnt", "no longer", "any more", "anymore"]


## {kind, hello, question, who, thing, ill, dead}. `kind` is one of the names in
## data/lines.json under "read", or person, thing, unsure.
static func read(sim: Sim, from: Person, to: Person, text: String) -> Dictionary:
	var t: String = _plain(text)
	var out: Dictionary = {"kind": "unsure", "hello": _has(t, "hello"), "question": text.contains("?"), "who": 0, "thing": "", "ill": false, "dead": false}
	out.who = _person_in(sim, from, to, t)
	var short: bool = t.strip_edges().get_slice_count(" ") <= 3
	var at_you: bool = short or t.contains(" you ") or t.contains(" your ") or t.contains(" youre ")
	var of_me: bool = (t.contains(" i am ") or t.contains(" im ")) and not t.contains(" you ")
	if _has(t, "insult") and at_you and not of_me and not t.contains(" not ") and not t.contains(" sorry "):
		out.kind = "insult"
		return out
	for kind: String in ["sorry", "thanks", "come", "how", "name", "doing", "news", "want"]:
		if _has(t, kind):
			out.kind = kind
			if kind in ["how", "news"] and int(out.who) > 0 and int(out.who) != to.id:
				out.kind = "person"  # "did you hear about Omar"
			elif kind == "come":
				out.thing = _thing_in(t)
			return out
	if int(out.who) > 0:
		out.kind = "person"
		if not out.question:
			out.ill = _any(t, ILL) and (t.contains(" not well ") or not _any(t, NOT))
			out.dead = _any(t, DEAD) and not _any(t, NOT)
		return out
	for kind: String in ["me", "ask", "praise"]:
		if _has(t, kind):
			out.kind = kind
			return out
	out.thing = _thing_in(t)
	if out.thing != "":
		out.kind = "thing"
		return out
	for kind: String in ["bye", "hello", "yes", "no"]:
		if _has(t, kind):
			out.kind = kind
			return out
	return out


static func _plain(text: String) -> String:
	var out: String = " "
	for c: String in text.left(200).to_lower():
		if c in ["'", "’"]:
			continue
		out += c if c.to_upper() != c or c.is_valid_int() else " "
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out.strip_edges(true, false).insert(0, " ") + " "


static func _has(t: String, group: String) -> bool:
	for w: String in _r[group]:
		if t.contains(" " + w + " "):
			return true
	return false


static func _any(t: String, words: Array[String]) -> bool:
	return words.any(func(w: String) -> bool: return t.contains(" " + w + " "))


static func _thing_in(t: String) -> String:
	for thing: String in _l.things:
		for w: String in _l.things[thing]:
			if t.contains(" " + w + " "):
				return thing
	return ""


## A name, "my mother" (theirs) or "your son" (the listener's).
static func _person_in(sim: Sim, from: Person, to: Person, t: String) -> int:
	for p: Person in sim.people.values():
		var name: String = " " + p.name.to_lower() + " "
		if t.contains(name) or t.contains(name.strip_edges(false, true) + "s "):
			if p == to and (t.contains(" you ") or t.strip_edges().get_slice_count(" ") <= 3 or _has(t, "hello")):
				continue  # only calling them by name
			return p.id
	for row: Array in [[from, " my "], [to, " your "]]:
		var whose: Person = row[0]
		for id: int in whose.relations:
			var kin: String = whose.relations[id].kind
			for w: String in [kin] + ({"mother": ["mum", "mom", "mama"], "father": ["dad"], "child": ["daughter", "son"]}.get(kin, []) as Array):
				if t.contains(String(row[1]) + w + " "):
					return id
	return 0
