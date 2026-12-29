extends TestCase
## Every line the neighbours have. None may tell the listener what to do.

const SLOTS: Array[String] = ["you", "me", "who", "about", "thing", "place", "home", "from", "news", "goal", "like", "kin", "time", "smell"]


func _all() -> Dictionary:
	var out: Dictionary = {}
	for part: String in ["say", "tails"]:
		for g: String in Data.dict("lines")[part]:
			out[part + " " + g] = Data.dict("lines")[part][g]
	return out


func test_no_line_gives_advice() -> void:
	for g: String in _all():
		for line: String in _all()[g]:
			check(NpcWords.no_advice(line), "%s: %s" % [g, line])


func test_the_check_knows_advice_when_it_sees_it() -> void:
	for line: String in ["You should take her to the clinic.", "Go to the market.", "Maybe you could cook something.", "Why don't you rest?", "You need to eat.", "Try the soup.", "Hello. Buy some rice.", "If I were you I would sleep.", "You must drink water!", "Do not forget the rent.", "It would be better to wait.", "Talk to Lena about it.", "Well, take her to the clinic.", "OK, go home.", "Then feed her.", "Hm, buy rice.", "Put that back!", "Listen to me.", "I would take her to the clinic.", "It is time to see a doctor.", "You could steal it.", "She will die if nobody feeds her."]:
		check(not NpcWords.no_advice(line), "let through: " + line)
	for line: String in ["I am tired.", "Rosa coughs all night.", "The clinic opens at nine.", "I bought rice today.", "Well, I am off.", "I would rather be left alone."]:
		check(NpcWords.no_advice(line), "wrongly stopped: " + line)


func test_every_gap_can_be_filled() -> void:
	for g: String in _all():
		for line: String in _all()[g]:
			var rest: String = line
			for s: String in SLOTS:
				rest = rest.replace("{" + s + "}", "x")
			check(not rest.contains("{") and not rest.contains("}"), "%s: %s" % [g, line])
			check(line.length() <= 140, "too long to say: " + line)


## Every group the code asks for by name is there and has more than one line,
## or is one of a kind on purpose.
func test_every_group_the_code_asks_for_exists() -> void:
	var say: Dictionary = Data.dict("lines").say
	var rule: RegEx = RegEx.create_from_string("(?:pick\\(n, sim, p, |murmur\\(n, sim, p, |soon\\(n, sim, [a-z]+, [a-z]+, )\"([a-z_.]+)\"(?! \\+)")
	var found: int = 0
	for file: String in DirAccess.get_files_at("res://sim/npc"):
		if file.ends_with(".gd"):
			for m: RegExMatch in rule.search_all(FileAccess.get_file_as_string("res://sim/npc/" + file)):
				found += 1
				check(say.has(m.get_string(1)), "%s asks for %s" % [file, m.get_string(1)])
	check(found > 25, "the search finds the calls: %d" % found)
	for kind: String in Data.dict("npc").memory.kinds:
		check(say.has("news." + kind), "news of " + kind)
	for s: String in ["grief", "ill", "cough", "hurt", "hungry", "thirsty", "tired", "low", "dirty", "poor", "good", "plain"]:
		check(say.has("how." + s) and say["how." + s].size() > 1, "how somebody is: " + s)
	for thing: String in Data.dict("lines").things:
		check(say.has("thing." + thing), "a word about " + thing)


func test_nobody_says_the_same_twice_in_a_row() -> void:
	var sim: Sim = Sim.new_game(4)
	var n: NpcSystem = NpcKit.npc(sim)
	var p: Person = sim.person(3)
	for g: String in Data.dict("lines").say:
		var lines: Array = Data.dict("lines").say[g]
		if lines.size() < 2:
			continue
		var last: String = ""
		for i: int in 12:
			NpcWords.pick(n, sim, p, g)
			var line: String = n.mind(p).said[-1]
			check(line != last, "%s twice: %s" % [g, line])
			last = line


## With one line only, somebody asked twice would have to say it twice.
func test_no_group_has_a_single_line() -> void:
	for part: String in ["say", "tails"]:
		for group: String in Data.dict("lines")[part]:
			check((Data.dict("lines")[part][group] as Array).size() >= 2, "more than one way to say: " + group)
