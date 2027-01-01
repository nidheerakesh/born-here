extends TestCase
## The real scene, frame by frame, in a program of its own (see scene_run.gd).


func _run(what: String) -> String:
	var out: Array = []
	var code: int = OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/kitchen/scene_run.gd", "--", what], out, true)
	var text: String = "".join(out)
	check(code == 0 and text.contains("right"), what + ": " + text.right(1500))
	check(not text.contains("SCRIPT ERROR") and not text.contains("Parse Error"), "no errors in the scene: " + text.right(1500))
	return text


func test_random_hands_in_the_real_scene() -> void:
	_run("hands")


## The budget is 4 ms. The test allows twice that, because other programs run beside it.
func test_three_hundred_grains_and_forty_pieces_are_light() -> void:
	var text: String = _run("cost")
	var line: String = text.substr(text.find("cost:")).get_slice("\n", 0)
	print("      " + line)
	var ms: float = line.get_slice(" pieces, ", 1).get_slice(" ms", 0).to_float()
	check(ms > 0.0 and ms < 8.0, line)
