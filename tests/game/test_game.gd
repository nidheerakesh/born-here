extends TestCase
## The client's checks need the running project, so each part starts it without a window and reads what it says.


func test_plays() -> void:
	_run("live.tscn")


func test_walls() -> void:
	_run("part.tscn", "walls.gd")


func test_saving() -> void:
	_run("part.tscn", "saving.gd")


func test_hands() -> void:
	_run("part.tscn", "hands.gd")


func test_words() -> void:
	_run("cases.tscn", "words_case.gd")


func test_pack() -> void:
	_run("cases.tscn", "pack_case.gd")


func test_parts() -> void:
	_run("cases.tscn", "parts_case.gd")


func _run(scene: String, file: String = "") -> void:
	var args: PackedStringArray = ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"), "res://tests/game/" + scene, "--", file if file != "" else "live"]
	var out: Array = []
	OS.execute(OS.get_executable_path(), args, out, true)
	var done: bool = false
	for line: String in String(out[0]).split("\n"):
		if line.begins_with("ok ") or line.begins_with("FAIL "):
			check(line.begins_with("ok "), line)
		elif line.begins_with("cost: "):
			print("        " + line)
		done = done or line == "DONE"
		check(not line.contains("SCRIPT ERROR"), line)
	check(done, "%s %s reached its end" % [scene, file])
