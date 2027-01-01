extends "res://tests/game/live.gd"
## A life is never lost: not by a bad file, not by a full disk and not by another life.


func _all() -> void:
	await boot(false)
	say(not main.call("has_life"), "no life is kept at first")
	_born("Ada", 777)
	World.me().needs.hunger = 55.5
	say(main.call("keep"), "a life is kept")
	var id: String = main.get("life")
	var ada: String = _path(id, ".dat")
	_looks_and_state(id)
	_after_days(id)
	await _two_files(id)
	await _bad_parts(id)
	await _cannot_write()
	await _several(ada)
	finish()


func _born(called: String, coins: int) -> void:
	main.call("new_life", called, "f", {"hair": "bun", "tone": 0.3}, 1)
	_know()
	sim.accounts["p:1"] = coins


func _path(id: String, end: String) -> String:
	return "%s/%s%s" % [(main.get("lives") as Lives).folder, id, end]


func _bytes(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path)


func _write(path: String, b: PackedByteArray) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(b)


func _out() -> void:
	main.set("playing", false)
	main.call("to_start")


func _looks_and_state(id: String) -> void:
	var before: Dictionary = sim.to_dict()
	_out()
	var old: Sim = World.sim
	say(main.call("go_on", id) and World.sim != old, "it goes on")
	_know()
	say(var_to_bytes(sim.to_dict()) == var_to_bytes(before), "everything in it is as it was")
	say(main.get("looks") == {1: {"hair": "bun", "tone": 0.3}}, "and so are the looks: %s" % main.get("looks"))


func _after_days(id: String) -> void:
	for n: int in 6 * 24 * 4:
		World.me().needs.merge({"hunger": 80.0, "thirst": 80.0}, true)
		sim.step(10.0)
	World.me().needs.thirst = 60.0
	var from: int = Time.get_ticks_usec()
	main.call("keep")
	var ms: float = (Time.get_ticks_usec() - from) / 1000.0
	print("cost: %.0f ms to keep a life of four days" % ms)
	var before: PackedByteArray = var_to_bytes(sim.to_dict())
	_out()
	say(main.call("go_on", id) and var_to_bytes(World.sim.to_dict()) == before, "after four days of town life it goes on the same")
	_know()


func _two_files(id: String) -> void:
	main.call("keep")
	sim.accounts["p:1"] = 888
	main.call("keep")
	var good: PackedByteArray = _bytes(_path(id, ".dat"))
	var older: PackedByteArray = _bytes(_path(id, ".bak"))
	say(good != older and not older.is_empty(), "the file before the last one stays beside it")
	for cut: int in [0, 3, 10, good.size() / 2, good.size() - 5]:
		_out()
		_write(_path(id, ".dat"), good.slice(0, cut))
		var ok: bool = main.call("go_on", id)
		say(ok and World.me().money == 777, "a file cut at %d: the one before it goes on" % cut)
	_know()
	main.call("keep")
	say(_bytes(_path(id, ".bak")) == older, "a damaged file does not take the place of the good one before it")
	_out()
	var bent: PackedByteArray = good.duplicate()
	bent[good.size() / 2] ^= 0xff
	_write(_path(id, ".dat"), bent)
	_write(_path(id, ".bak"), bent)
	var was: Sim = World.sim
	var s: Screens = main.get("screens")
	(s.page as StartPage)._go_on()
	await frames(3)
	say(not main.get("playing") and World.sim == was and s.page is StartPage, "when neither can be read, nothing begins")
	say((s.page as StartPage)._no.visible and (s.page as StartPage)._no.text == "The kept life cannot be read", "and the screen says so: %s" % (s.page as StartPage)._no.text)
	_born("Bob", 5)
	main.call("keep")
	_out()
	say(_bytes(_path(id, ".dat")) == bent and _bytes(_path(id, ".bak")) == bent, "the unreadable files stay as they are")
	(main.get("lives") as Lives).forget(main.get("life"))
	_write(_path(id, ".dat"), good)
	DirAccess.remove_absolute(_path(id, ".bak"))


## Whole files with something missing inside, as from another version of the game.
func _bad_parts(id: String) -> void:
	var good: PackedByteArray = _bytes(_path(id, ".dat"))
	var lives: Lives = main.get("lives")
	for miss: String in ["looks", "sim", "ledger", "people", "items", "systems", "systems/needs", "people/0", "people/0/needs", "version"]:
		var got: Dictionary = lives._open(_path(id, ".dat"))
		var life: Dictionary = bytes_to_var(got.life)
		match miss:
			"looks", "sim": life.erase(miss)
			"version": got.head.version = 999
			"systems/needs": life.sim.systems.erase("needs")
			"people/0": (life.sim.people as Array).remove_at(0)
			"people/0/needs": (life.sim.people[0] as Dictionary).erase("needs")
			_: life.sim.erase(miss)
		var b: PackedByteArray = var_to_bytes(life)
		got.head.sum = Lives._sum(b)
		var f: FileAccess = FileAccess.open(_path(id, ".dat"), FileAccess.WRITE)
		f.store_var(got.head)
		f.store_buffer(b)
		f.close()
		var bad: PackedByteArray = _bytes(_path(id, ".dat"))
		var was: Sim = World.sim
		var ok: bool = main.call("go_on", id)
		await frames(3)
		main.call("to_start")
		say(not ok and World.sim == was and _bytes(_path(id, ".dat")) == bad, "a life without its %s is not begun and not written over" % miss)
		_write(_path(id, ".dat"), good)


func _cannot_write() -> void:
	var lives: Lives = main.get("lives")
	var s: Screens = main.get("screens")
	var was: String = lives.folder
	_born("Zed", 1)
	await press("pause")
	say(s.page is PausePage and _labels(s.page).contains("Kept Day"), "the pause screen says that it is kept: %s" % _labels(s.page))
	await press("pause")
	_write("user://in_the_way_%d" % OS.get_process_id(), PackedByteArray([1]))
	lives.folder = "user://in_the_way_%d" % OS.get_process_id()
	say(not main.call("keep"), "a place that cannot be written to is noticed")
	await press("pause")
	say(not _labels(s.page).contains("Kept Day") and _labels(s.page).contains(Words.NOT_KEPT), "and the pause screen says that it is not kept: %s" % _labels(s.page))
	(s.page as PausePage)._leave()
	say(main.get("playing"), "the start screen does not open over a life that is not kept without saying so")
	(s.page as PausePage)._leave()
	say(not main.get("playing"), "a second press opens it")
	lives.folder = was
	lives.forget(main.get("life"))
	DirAccess.remove_absolute("user://in_the_way_%d" % OS.get_process_id())


func _labels(at: Node) -> String:
	return " / ".join(at.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text))


func _several(ada: String) -> void:
	var s: Screens = main.get("screens")
	var was: PackedByteArray = _bytes(ada)
	_born("Bob", 5)
	main.call("keep")
	main.call("to_start")
	say(_bytes(ada) == was and (main.get("lives") as Lives).all().size() == 2, "a new life leaves the old one alone")
	await frames(2)
	(s.page as StartPage)._go_on()
	await frames(2)
	say(s.page is LivesPage, "with two lives kept, Go on shows both")
	if not s.page is LivesPage:
		return
	var names: Array = s.page.find_children("*", "Button", true, false).map(func(b: Node) -> String: return (b as Button).text)
	say("Ada, day 5" in names and "Bob, day 1" in names, "by name and day: %s" % [names])
	var bob: String = main.get("life")
	(s.page as LivesPage)._ask(bob)
	await frames(2)
	say(FileAccess.file_exists(_path(bob, ".dat")), "deleting asks first")
	(s.page as LivesPage)._delete(bob)
	await frames(2)
	say(not FileAccess.file_exists(_path(bob, ".dat")) and _bytes(ada) == was, "and then only that one is gone")
	main.call("go_on", ada.get_file().get_basename())
	say(World.me().name == "Ada", "Ada goes on")
