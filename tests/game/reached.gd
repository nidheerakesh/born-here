extends RefCounted
## Which files of a folder the game reaches: from its scenes, scripts and models, through all they use.


static func from(starts: Array[String]) -> Dictionary:
	var todo: Array[String] = starts.duplicate()
	var seen: Dictionary = {}
	var path: RegEx = RegEx.create_from_string("res://[A-Za-z0-9_/.]+")
	var short: RegEx = RegEx.create_from_string("(?:mat|tex)/([a-z0-9_]+\\.[a-z]+)")
	while not todo.is_empty():
		var p: String = todo.pop_back()
		if seen.has(p):
			continue
		seen[p] = true
		if p.get_extension() in ["gd", "gdshader", "tscn"]:
			var text: String = FileAccess.get_file_as_string(p)
			for m: RegExMatch in path.search_all(text):
				if ResourceLoader.exists(m.get_string()):
					todo.append(m.get_string())
			for m: RegExMatch in short.search_all(text):
				todo.append("res://art/export/town/" + m.get_string())
		for x: String in ResourceLoader.get_dependencies(p):
			todo.append(x.get_slice("::", 2) if "::" in x else x)
	return seen


static func under(folder: String, ends: Array) -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(folder):
		if f.get_extension() in ends:
			out.append(folder + "/" + f)
	for d: String in DirAccess.get_directories_at(folder):
		out.append_array(under(folder + "/" + d, ends))
	return out
