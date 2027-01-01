extends Node
## Runs one file of checks inside the running project, where World is known. The file's name comes after --.


func _ready() -> void:
	var script: GDScript = load("res://tests/game/" + OS.get_cmdline_user_args()[0])
	for m: Dictionary in script.get_script_method_list():
		if not String(m.name).begins_with("test_"):
			continue
		var t: TestCase = script.new()
		t.call(m.name)
		for f: String in t.failures.slice(0, 20):
			print("FAIL %s: %s" % [m.name, f])
		if t.checks > 0:
			print("ok %s, %d checks" % [m.name, t.checks - t.failures.size()])
		else:
			print("FAIL %s checked nothing" % m.name)
	print("DONE")
	get_tree().quit()
