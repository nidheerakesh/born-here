class_name Data extends RefCounted
## Reads the tuning files in data/ once and keeps them.

static var _cache: Dictionary = {}


static func load_json(name: String) -> Variant:
	if not _cache.has(name):
		var path: String = "res://data/%s.json" % name
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert(parsed != null, "Cannot read " + path)
		_cache[name] = parsed
	return _cache[name]


static func dict(name: String) -> Dictionary:
	return load_json(name)


static func list(name: String) -> Array:
	return load_json(name)


static func vec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))
