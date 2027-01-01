extends TestCase
## Core rule: no text on a screen or prompt tells the player what to do, warns, or hints.

const ADVICE: Array[String] = ["should", "must", "try", "need", "needs", "better", "careful", "warning", "hint", "tip", "remember", "don't", "do not", "maybe", "perhaps", "please", "recommend", "quest", "goal", "objective", "task", "achievement", "press", "go to", "find", "you can", "you could", "ought", "hungry", "thirsty", "tired", "soon", "before it", "first", "to do", "help"]


func test_no_advice_in_words() -> void:
	var texts: Array[String] = []
	var consts: Dictionary = (load("res://game/ui/words.gd") as GDScript).get_script_constant_map()
	for c: String in consts:
		_gather(consts[c], texts)
	for k: String in Data.dict("play").keys:
		texts.append(Data.dict("play").keys[k].get("name", ""))
	check(texts.size() > 100, "all words are read: %d" % texts.size())
	for t: String in texts:
		_plain(t)


## Texts written outside words.gd would escape the check above.
func test_screens_take_words_from_one_place() -> void:
	var quoted: RegEx = RegEx.create_from_string("(Look\\.(label|title)\\(\"[^\"]*[A-Za-z]{3}|\\.text = \"[^\"]*[A-Za-z]{3})")
	for dir: String in ["res://game/ui/", "res://game/player/"]:
		for f: String in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				var n: int = 0
				for line: String in FileAccess.get_file_as_string(dir + f).split("\n"):
					n += 1
					var hit: RegExMatch = quoted.search(line)
					check(hit == null or "Born" in line or "frames a second" in line, "%s%s:%d writes its own text" % [dir, f, n])


## Every prompt for every thing, with every thing in the hand.
func test_no_advice_in_prompts() -> void:
	var sim: Sim = Sim.new_game(1)
	World.use_sim(sim)
	var me: Person = sim.person(1)
	var held: Array = [null]
	for k: String in Data.dict("items"):
		if Data.dict("items")[k] is Dictionary and Data.dict("items")[k].has("name"):
			held.append(sim.make_item(k, 50, Sim.in_bag(me)))
	var targets: Array[Dictionary] = []
	for f: String in sim.map.fixtures:
		targets.append({"type": "fixture", "id": f, "kind": sim.map.fixtures[f].kind, "place": sim.map.fixtures[f].place, "at": sim.map.fixtures[f].pos})
	for p: String in sim.map.places:
		targets.append({"type": "fixture", "id": p + "/door", "kind": "door", "place": p, "at": sim.map.door(p)})
	for i: Item in sim.items.values():
		targets.append({"type": "item", "id": i.id, "kind": i.kind, "place": sim.item_place(i), "at": Vector3.ZERO})
	for p: Person in sim.living():
		if p.id != 1:
			targets.append({"type": "person", "id": p.id, "kind": "person", "place": p.place, "at": p.pos})
	var seen: Dictionary = {}
	for t: Dictionary in targets:
		for h: Variant in held:
			var acts: Dictionary = Acts.of(me, t, h)
			check(acts.size() <= 2, "at most two acts, never a list")
			for a: String in acts:
				seen[acts[a].text] = true
				seen[acts[a].get("no", "")] = true
	check(seen.size() > 150, "many prompts were made: %d" % seen.size())
	for t: String in seen:
		_plain(t)


func test_every_refusal_has_words() -> void:
	var why: RegEx = RegEx.create_from_string("(?:fail|_no)\\(\"([a-z_]+)\"\\)|\"ok\": false, \"why\": \"([a-z_]+)\"|bad = \"([a-z_]+)\"")
	var seen: Dictionary = {}
	for dir: String in ["core", "cooking", "needs", "economy", "npc"]:
		for f: String in DirAccess.get_files_at("res://sim/" + dir):
			if f.ends_with(".gd"):
				for m: RegExMatch in why.search_all(FileAccess.get_file_as_string("res://sim/%s/%s" % [dir, f])):
					seen[m.get_string(1) + m.get_string(2) + m.get_string(3)] = true
	seen.erase("not_mine")  # one system passing a verb on to the next; it never leaves the simulation
	check(seen.size() > 15, "reasons were found: %d" % seen.size())
	for w: String in seen:
		check(Words.NO.has(w), "a reason without words: " + w)


func _gather(from: Variant, into: Array[String]) -> void:
	if from is String:
		into.append(from)
	elif from is Dictionary:
		for k: Variant in from:
			_gather(from[k], into)
	elif from is Array:
		for v: Variant in from:
			_gather(v, into)


func _plain(t: String) -> void:
	check("!" not in t, "no shouting: " + t)
	var low: String = " " + t.to_lower().replace(",", " ").replace(".", " ").replace(":", " ") + " "
	for a: String in ADVICE:
		check(not low.contains(" " + a + " "), "\"%s\" advises: %s" % [t, a])
