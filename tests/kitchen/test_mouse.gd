extends TestCase
## The real game in a program of its own, cooked in by mouse from the real shelf. See mouse_run.gd.


func _run(what: String) -> void:
	var out: Array = []
	OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"), "res://tests/kitchen/mouse_run.tscn", "--", what], out, true)
	var done: bool = false
	for line: String in String(out[0]).split("\n"):
		if line.begins_with("ok ") or line.begins_with("FAIL "):
			check(line.begins_with("ok "), line)
		done = done or line == "DONE"
		check(not line.contains("SCRIPT ERROR"), line)
	check(done, what + " reached its end")


func test_porridge() -> void:
	_run("porridge")


func test_two_eggs_and_one_on_the_plate() -> void:
	_run("eggs")


func test_an_onion_on_the_board() -> void:
	_run("onion")


func test_pouring() -> void:
	_run("pouring")


func test_leaving() -> void:
	_run("leaving")
