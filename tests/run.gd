extends SceneTree
## Runs every tests/**/test_*.gd. Pass folder names after -- to run only those.


func _init() -> void:
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var failed: int = 0
	var ran: int = 0
	for dir: String in DirAccess.get_directories_at("res://tests"):
		if not only.is_empty() and dir not in only:
			continue
		for file: String in DirAccess.get_files_at("res://tests/" + dir):
			if not (file.begins_with("test_") and file.ends_with(".gd")):
				continue
			var script: GDScript = load("res://tests/%s/%s" % [dir, file])
			if script == null or not script.can_instantiate():
				print("FAIL  %s/%s does not load" % [dir, file])
				failed += 1
				continue
			for m: Dictionary in script.get_script_method_list():
				if not String(m.name).begins_with("test_"):
					continue
				var t: TestCase = script.new()
				var started: int = Time.get_ticks_msec()
				t.call(m.name)
				ran += 1
				if t.checks == 0:
					t.failures.append("checked nothing")
				var ms: int = Time.get_ticks_msec() - started
				print("%s  %s/%s %s (%d ms)" % ["ok  " if t.failures.is_empty() else "FAIL", dir, file.get_basename(), m.name, ms])
				for f: String in t.failures.slice(0, 10):
					print("        " + f)
				failed += 0 if t.failures.is_empty() else 1
	print("\n%d tests, %d failed" % [ran, failed])
	quit(1 if failed > 0 or ran == 0 else 0)
