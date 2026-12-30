extends TestCase
## Small things that make a neighbour seem to know who stands before them.

var sim: Sim
var n: NpcSystem


func _town(hour: float = 12.0) -> void:
	sim = Sim.new_game(1)
	sim.tick_min = 1.0
	n = NpcKit.npc(sim)
	NpcKit.to_hour(sim, hour)
	for p: Person in sim.living():
		NpcKit.well(p)
	n.chats.clear()
	n.replies.clear()


func _dies(who: int) -> void:
	sim.person(who).alive = false
	sim.person(who).health = 0.0
	sim.emit_event(&"died", who, {"cause": "fever"})


func _any(lines: Array[String], group: String) -> bool:
	return lines.any(func(l: String) -> bool: return NpcKit.from_group(l, group))


func test_a_sleeper_is_greeted_once() -> void:
	_town()
	NpcKit.alone(sim, [2, 8])
	var rosa: Person = NpcKit.stand(sim, 2, "home")
	rosa.activity = {"verb": "sleep", "since": sim.clock.t}
	rosa.needs.energy = 5.0
	n.mind(rosa).bed_at = sim.clock.t
	n.mind(rosa).wake_at = sim.clock.t + 600.0
	var yuki: Person = NpcKit.stand(sim, 8, "home", Vector3(1, 0, 0))
	var bun: Item = sim.make_item("bun", 140.0, Sim.in_hands(yuki), yuki.key(), "test")
	n.mind(yuki).task = {"do": "bring", "who": 2, "item": bun.id, "score": 90.0, "since": sim.clock.t}
	n.mind(yuki).look_at = sim.clock.t + 600.0
	var heard: Array[Dictionary] = NpcKit.listen(sim, ["said"])
	sim.step(45.0)
	same(NpcKit.words(heard, 8).size(), 1, "one soft hello: %s" % [NpcKit.words(heard, 8)])


## Rosa dies late in the evening. Yuki, her friend in another house, has to have heard.
func test_a_funeral_waits_until_word_has_gone_round() -> void:
	_town(23.0)
	n.drive(1, true)
	_dies(2)
	var told: Array[Dictionary] = NpcKit.listen(sim, ["funeral"])
	sim.step(3.0 * Clock.per_day())
	same(told.size(), 2, "it began and it ended")
	check(float(told[0].t) > float(n.graves[0].died) + 24.0 * 60.0, "not before everybody could hear of it")
	check(8 in told[1].data.came, "her friend Yuki was there: %s" % [told[1].data.came])


func test_who_lost_somebody_hears_a_kind_word_once() -> void:
	_town()
	_dies(2)
	NpcKit.alone(sim, [1, 10])
	NpcKit.stand(sim, 1, "green")
	var ines: Person = NpcKit.stand(sim, 10, "green", Vector3(1.5, 0, 0), 600.0)
	var heard: Array[Dictionary] = NpcKit.listen(sim, ["said"])
	n.mind(ines).greeted[1] = sim.clock.t
	sim.submit(1, &"say", {"text": "Hello", "to": 10})
	sim.step(3.0)
	check(not _any(NpcKit.words(heard, 10), "comfort"), "she has not heard, and says nothing of it: %s" % [NpcKit.words(heard, 10)])
	NpcSenses.grieve(sim, ines, sim.person(2))
	heard.clear()
	sim.submit(1, &"say", {"text": "Hello", "to": 10})
	sim.step(3.0)
	check(_any(NpcKit.words(heard, 10), "comfort"), "she is sorry: %s" % [NpcKit.words(heard, 10)])
	heard.clear()
	sim.submit(1, &"say", {"text": "Hello", "to": 10})
	sim.step(3.0)
	check(not _any(NpcKit.words(heard, 10), "comfort"), "and does not say it every time: %s" % [NpcKit.words(heard, 10)])


## What the player says about a death is believed only when it is true.
func test_telling_of_a_death() -> void:
	_town()
	NpcKit.alone(sim, [1, 9])
	NpcKit.stand(sim, 1, "green")
	var kenji: Person = NpcKit.stand(sim, 9, "green", Vector3(1.5, 0, 0), 600.0)
	var heard: Array[Dictionary] = NpcKit.listen(sim, ["said"])
	sim.submit(1, &"say", {"text": "Omar is dead", "to": 9})
	sim.step(3.0)
	check(NpcMemory.latest(kenji, "died", 3).is_empty(), "Omar lives, and nobody grieves for him")
	_dies(2)
	heard.clear()
	sim.submit(1, &"say", {"text": "My mother died", "to": 9})
	sim.step(3.0)
	same(int(NpcMemory.latest(kenji, "died", 2).get("from", 0)), 1, "Kenji knows it from the player")
	check(_any(NpcKit.words(heard, 9), "comfort"), "and answers to that: %s" % [NpcKit.words(heard, 9)])


func test_a_kindness_to_others_is_spoken_of() -> void:
	_town()
	NpcKit.alone(sim, [1, 2, 10, 5])
	NpcKit.stand(sim, 1, "green")
	NpcKit.stand(sim, 2, "green", Vector3(1, 0, 0), 60.0)
	var ines: Person = NpcKit.stand(sim, 10, "green", Vector3(-1.5, 0, 0), 60.0)
	var kofi: Person = NpcKit.stand(sim, 5, "market", Vector3.ZERO, 60.0)
	sim.person(2).needs.hunger = 20.0
	var bun: Item = sim.make_item("bun", 140.0, Sim.in_hands(sim.person(1)), sim.person(1).key(), "test")
	check(sim.submit(1, &"eat", {"item": bun.id, "eater": 2}).ok, "Rosa is fed")
	check(not NpcMemory.good_deed(sim, ines, 1).is_empty(), "Ines stood by and saw it")
	for p: Person in sim.living():
		if p.place != "green":
			check(NpcMemory.good_deed(sim, p, 1).is_empty(), p.name + " was elsewhere and cannot know")
	var heard: Array[Dictionary] = NpcKit.listen(sim, ["said"])
	n.chats.clear()
	sim.submit(1, &"say", {"text": "Hello", "to": 10})
	sim.step(2.0)
	check(_any(NpcKit.words(heard, 10), "greet.deed"), "she speaks of it: %s" % [NpcKit.words(heard, 10)])
	NpcKit.stand(sim, 1, "market", Vector3(1, 0, 0))
	sim.submit(1, &"say", {"text": "Hello", "to": 5})
	sim.step(2.0)
	check(not _any(NpcKit.words(heard, 5), "greet.deed"), "Kofi knows nothing: %s, %s" % [NpcKit.words(heard, 5), kofi.memories])


## A stranger feeds Kenji before his grandmother's eyes.
func test_family_sees_a_kindness_to_one_of_theirs() -> void:
	_town()
	NpcKit.alone(sim, [1, 8, 9])
	NpcKit.stand(sim, 1, "house_3")
	NpcKit.stand(sim, 8, "house_3", Vector3(1, 0, 1), 60.0)
	NpcKit.stand(sim, 9, "house_3", Vector3(1, 0, 0), 60.0).needs.hunger = 20.0
	var bun: Item = sim.make_item("bun", 140.0, Sim.in_hands(sim.person(1)), sim.person(1).key(), "test")
	check(sim.submit(1, &"give", {"item": bun.id, "to": 9}).ok, "given")
	check(not NpcMemory.good_deed(sim, sim.person(8), 1).is_empty(), "Yuki saw it")


## Not only the owner remembers a thief: anybody who stood there does.
func test_a_bystander_remembers_a_theft() -> void:
	_town()
	NpcKit.alone(sim, [1, 6])
	NpcKit.stand(sim, 1, "market")
	NpcKit.stand(sim, 6, "market", Vector3(1.5, 0, 0), 60.0)
	var pot: Item = sim.make_item("pot", 1.0, Sim.at_place("market", sim.person(1).pos), sim.person(3).key(), "test")
	check(sim.submit(1, &"take", {"item": pot.id}).ok, "taken")
	check(NpcWork.is_thief(sim, sim.person(6), 1), "Grace saw it")
	check(NpcMemory.warmth(sim.person(6), 1) < 0.0, "and thinks less of the player: %.0f" % NpcMemory.warmth(sim.person(6), 1))
	check(not NpcWork.is_thief(sim, sim.person(3), 1), "Omar was elsewhere")


func test_nobody_brings_news_of_a_home_to_that_home() -> void:
	_town()
	var sam: Person = sim.person(11)
	sam.memories.clear()
	NpcMemory.add(sim, sam, "ill", 2, 2)
	check(NpcMemory.news_for(sim, sam, sim.person(1)).is_empty(), "her own child knows that Rosa is ill")
	check(not NpcMemory.news_for(sim, sam, sim.person(9)).is_empty(), "Kenji may not")
	sim.clock.t += (float(Data.dict("npc").memory.news_days) + 0.1) * Clock.per_day()
	sam.memories.clear()
	var old: Dictionary = NpcMemory.add(sim, sam, "died", 2, 2)
	old.feeling = -80.0
	check(not NpcMemory.news_for(sim, sam, sim.person(9)).is_empty(), "a fresh loss is news")
	old.t = float(old.t) - 5.0 * Clock.per_day()
	check(NpcMemory.news_for(sim, sam, sim.person(9)).is_empty(), "after five days it is not")


## Bad news that the other has heard already is no small talk.
func test_known_news_gets_a_fitting_answer() -> void:
	_town()
	NpcKit.alone(sim, [3, 11])
	var omar: Person = NpcKit.stand(sim, 3, "green", Vector3.ZERO, 60.0)
	NpcKit.stand(sim, 11, "green", Vector3(1.5, 0, 0), 60.0)
	var c: Dictionary = {"a": 3, "b": 11, "at": 0.0, "who": 3, "n": 2, "most": 8, "last": "news.known", "done": []}
	var heard: Array[Dictionary] = NpcKit.listen(sim, ["said"])
	for i: int in 6:
		c.last = "news.known"
		NpcTalk._turn(n, sim, c, omar, sim.person(11))
	for line: String in NpcKit.words(heard, 3):
		check(NpcKit.from_group(line, "news.reply.known"), "to news he knew: " + line)
	var sad: Dictionary = NpcMemory.add(sim, omar, "died", 2, 2)
	NpcMemory.add(sim, sim.person(11), "died", 2, 2)
	sad.feeling = -20.0
	omar.memories.assign([sad])
	c.done = ["comfort"]
	n.mind(omar).cool["how_11"] = INF
	same(NpcTalk._move(n, sim, c, omar, sim.person(11))[1], "news.known", "a death that both know of")


func test_only_a_cough_is_called_a_cough() -> void:
	_town()
	var p: Person = sim.person(1)
	p.conditions.assign([{"id": "exhaustion", "severity": 40.0, "signs": ["pale"]}])
	same(NpcTalk._ask_ill(p), "ask.ill", "pale")
	p.conditions.assign([{"id": "fever", "severity": 40.0, "signs": ["cough"]}])
	same(NpcTalk._ask_ill(p), "ask.cough", "coughing")
	for line: String in Data.dict("lines").say["ask.ill"]:
		check(not line.contains("cough"), line)


func test_sad_sentences_are_no_insults() -> void:
	_town()
	for text: String in ["I am stupid", "Will she die?", "I love you, don't die", "The fish is fat", "My mother will die without food"]:
		check(NpcReader.read(sim, sim.person(1), sim.person(6), text).kind != "insult", text)
	for text: String in ["You are stupid", "You pig", "idiot", "You are fat", "I am sure you are a liar"]:
		same(NpcReader.read(sim, sim.person(1), sim.person(6), text).kind, "insult", text)
	for row: Array in [["Rosa is ill", true], ["Rosa is not ill", false], ["Rosa isn't sick any more", false], ["Rosa is not well", true], ["Is Rosa ill?", false]]:
		same(NpcReader.read(sim, sim.person(1), sim.person(6), row[0]).ill, row[1], row[0])


func test_a_home_has_a_name_that_fits_a_sentence() -> void:
	_town()
	for place: String in Data.dict("lines").places:
		check(NpcWords.place_name(place).begins_with("the "), "I live in %s" % NpcWords.place_name(place))
	var omar: Person = NpcKit.stand(sim, 3, "market", Vector3.ZERO, 60.0)
	omar.path.assign([sim.map.centre("house_1")])
	check(NpcKit.from_group(NpcTalk._doing(n, sim, omar, sim.person(1)), "doing.walk.home"), "on the way to his own house")


func test_a_quiet_player_is_not_taken_for_rude() -> void:
	_town()
	for quiet: int in [1, 3]:
		var p: Person = sim.person(6)
		var o: Person = sim.person(quiet)
		NpcKit.stand(sim, 6, "green", Vector3.ZERO)
		NpcKit.stand(sim, quiet, "green", Vector3(1, 0, 0))
		p.memories.clear()
		n.mind(p).waiting = {quiet: sim.clock.t - 1.0}
		NpcTalk._check_ignored(n, sim, p, n.mind(p))
		same(NpcMemory.latest(p, "ignored", quiet).is_empty(), o.is_player, o.name)
