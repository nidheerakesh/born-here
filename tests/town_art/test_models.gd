extends TestCase
## Every exported town model: it loads, has materials and collision, keeps its named parts and its budget.

var _book: Dictionary = ModelCheck.read(ModelCheck.DIR + "models.json")
var _want: Dictionary = ModelCheck.read("res://tests/town_art/expect.json")


func test_all_load_with_materials_and_collision() -> void:
	check(_book.size() > 100, "the list of models is short: %d" % _book.size())
	for n: String in _book:
		var model: Node3D = ModelCheck.open(_book[n].file)
		check(model != null, n + " does not load")
		if model == null:
			continue
		for bad: String in ModelCheck.materials(model):
			check(false, "%s: %s" % [n, bad])
		if _needs_solid(n):
			check(not ModelCheck.shapes(model).is_empty(), n + " has no collision")
		model.free()


func test_named_parts() -> void:
	for group: String in ["place_parts", "prop_parts"]:
		for n: String in _want[group]:
			var model: Node3D = ModelCheck.open(_book[n].file)
			for bad: String in ModelCheck.parts(model, _want[group][n]):
				check(false, "%s: %s" % [n, bad])
			checks += 1
			model.free()


func test_triangles_materials_and_size() -> void:
	var most: Dictionary = _want.budget
	for n: String in _book:
		var model: Node3D = ModelCheck.open(_book[n].file)
		var near: int = ModelCheck.triangles(model, false)
		var far: int = ModelCheck.triangles(model, true)
		var limit: int = int(_want.bigger.get(n, most[_kind(n)]))
		check(near > 0 and near <= limit, "%s: %d triangles, at most %d" % [n, near, limit])
		check(far <= int(most.far), "%s far: %d triangles" % [n, far])
		if _kind(n) == "tree":
			check(far > 0, n + " has no far version")
		var used: Dictionary = {}
		for m: MeshInstance3D in ModelCheck.meshes(model):
			for i: int in m.mesh.get_surface_count():
				used[m.mesh.surface_get_material(i)] = true
		check(used.size() <= int(most.materials), "%s: %d materials" % [n, used.size()])
		if _want.longest_side.has(n):
			var side: float = ModelCheck.bounds(model).get_longest_axis_size()
			var lim: Array = _want.longest_side[n]
			check(side >= lim[0] and side <= lim[1], "%s is %.2f m long" % [n, side])
		model.free()


func test_everything_fits_in_the_space_allowed() -> void:
	var bytes: int = _bytes(ModelCheck.DIR)
	check(bytes > 0 and bytes < int(_want.budget.total_mb) * 1000000, "the town takes %.1f MB" % (bytes / 1.0e6))


func test_textures_are_small_enough() -> void:
	for f: String in DirAccess.get_files_at(ModelCheck.DIR + "tex"):
		if f.ends_with(".import"):
			var file: Resource = load(ModelCheck.DIR + "tex/" + f.trim_suffix(".import"))
			if file is TextureLayered:             # the shared sheet: each of its layers counts as one texture
				var sheet: TextureLayered = file as TextureLayered
				check(sheet.get_width() <= 1024 and sheet.get_height() <= 1024 and sheet.get_layers() <= 20, f + " has layers that are too big or too many")
				continue
			var t: Texture2D = file as Texture2D
			check(t != null and t.get_width() <= 1024 and t.get_height() <= 1024, f + " is too big or missing")


func test_vessels_match_their_models() -> void:
	var sizes: Dictionary = ModelCheck.read(ModelCheck.DIR + "vessels.json")
	for n: String in sizes:
		check(_book.has(n), "no model for vessel " + n)


## The checks themselves must notice a broken model.
func test_a_broken_model_is_caught() -> void:
	var model: Node3D = ModelCheck.open(_book.home.file)
	check(ModelCheck.materials(model).is_empty(), "the home should start out whole")
	var knob: MeshInstance3D = model.find_child("stove_knob_1", true, false) as MeshInstance3D
	var mesh: Mesh = knob.mesh.duplicate() as Mesh
	mesh.surface_set_material(0, null)
	knob.mesh = mesh
	check(ModelCheck.materials(model).size() == 1, "a missing material went unnoticed")
	knob.name = "nob"
	check(ModelCheck.parts(model, _want.place_parts.home).size() == 1, "a missing part went unnoticed")
	for s: CollisionShape3D in ModelCheck.shapes(model):
		s.shape = null
	check(ModelCheck.shapes(model).is_empty(), "missing collision went unnoticed")
	model.free()


func _kind(n: String) -> String:
	if n.begins_with("house_"):
		return "house"
	if _want.budget.has(n):
		return n
	var folder: String = String(_book[n].file).get_base_dir()
	return {"props": "prop", "food": "food", "street": "street"}.get(folder, "tree" if n.begins_with("tree_") else "prop")


## Things a person can bump into. Drawn-many plants and small soft plants have none.
func _needs_solid(n: String) -> bool:
	return n not in ["bush_fern", "bush_lavender"] and not (n.begins_with("grass_") or n.begins_with("flowers_") or n.begins_with("wood_"))


func _bytes(dir: String) -> int:
	var sum: int = 0
	for f: String in DirAccess.get_files_at(dir):
		sum += FileAccess.get_file_as_bytes(dir.path_join(f)).size()
	for d: String in DirAccess.get_directories_at(dir):
		sum += _bytes(dir.path_join(d))
	return sum
