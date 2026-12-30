extends TestCase
## Each place's model fits data/places.json: its size, its fixtures, and room to walk to each of them.

const NEAR: float = 1.3                 # how close a person must get to use something

var _book: Dictionary = ModelCheck.read(ModelCheck.DIR + "models.json")
var _want: Dictionary = ModelCheck.read("res://tests/town_art/expect.json")
var _town: Dictionary = ModelCheck.read("res://data/places.json")


func test_size_matches_the_place() -> void:
	for n: String in _town.places:
		check(_book.has(n), "no model for " + n)
		var model: Node3D = ModelCheck.open(_book[n].file)
		var size: Vector3 = _vec(_town.places[n].size)
		var b: AABB = ModelCheck.bounds(model)
		for side: int in [0, 2]:
			check(b.position[side] >= -size[side] / 2 - 0.9 and b.end[side] <= size[side] / 2 + 0.9, "%s sticks out: %s" % [n, b])
			var least: float = float(_want.open_front.get(n, 0.85)) if side == 2 else 0.85        # the market has an open forecourt
			check(b.size[side] >= size[side] * least, "%s is too small: %s" % [n, b])
		check(b.end.y <= size.y + float(_want.above_place), "%s is %.1f m high" % [n, b.end.y])
		model.free()


func test_fixtures_have_their_parts() -> void:
	for n: String in _town.places:
		var model: Node3D = ModelCheck.open(_book[n].file)
		for bad: String in _missing(n, model):
			check(false, bad)
		checks += 1
		model.free()


func test_a_person_can_walk_to_every_fixture() -> void:
	for n: String in _town.places:
		var model: Node3D = ModelCheck.open(_book[n].file)
		for bad: String in _unreachable(n, model):
			check(false, bad)
		checks += 1
		model.free()


## Doorways leave a full metre between the frames.
func test_doors_are_a_metre_wide() -> void:
	for n: String in ["home", "house_1", "house_2", "house_3", "house_4", "clinic"]:
		var model: Node3D = ModelCheck.open(_book[n].file)
		var leaf: MeshInstance3D = model.find_child("door", true, false) as MeshInstance3D
		var b: AABB = ModelCheck.place(leaf, model) * leaf.get_aabb()
		var c: Vector3 = b.get_center()
		for w: Array in ModelCheck.walls(model):
			for x: float in [-0.49, 0.0, 0.49]:
				for y: float in [0.3, 1.0, 1.9]:
					var p: Vector3 = (w[0] as Transform3D).affine_inverse() * Vector3(c.x + x, y, c.z)
					var h: Vector3 = w[1]
					check(p != p.clamp(-h, h), "%s: something solid stands in the doorway" % n)
		check(b.size.x > 0.95 and b.size.y > 1.95, "%s: the door leaf is %s" % [n, b.size])
		model.free()


## Nothing stands on the lines people walk along between the places.
func test_streets_are_clear() -> void:
	var solid: Array[Array] = _whole_town()
	check(solid.size() > 300, "the town has only %d solid boxes" % solid.size())
	var stop: Dictionary = ModelCheck.blocked(solid)
	for e: Array in _town.paths.edges:
		var a: Vector3 = _vec(_town.paths.nodes[e[0]])
		var b: Vector3 = _vec(_town.paths.nodes[e[1]])
		var steps: int = ceili(a.distance_to(b) / 0.1)
		for i: int in steps + 1:
			var p: Vector3 = a.lerp(b, float(i) / steps)
			if stop.has(Vector2i((Vector2(p.x, p.z) / ModelCheck.CELL).round())):
				check(false, "%s to %s is blocked at %.1f, %.1f" % [e[0], e[1], p.x, p.z])
				break
	checks += 1


## The checks themselves must notice a stove that moved and a door that was walled up.
func test_a_broken_place_is_caught() -> void:
	var model: Node3D = ModelCheck.open(_book.home.file)
	check(_missing("home", model).is_empty() and _unreachable("home", model).is_empty(), "the home should start out whole")
	(model.find_child("stove", true, false) as Node3D).position += Vector3(6, 0, 4)
	check(_missing("home", model).size() == 1, "a stove in the wrong place went unnoticed")
	var door: Vector3 = _vec(_town.places.home.door) - _vec(_town.places.home.pos)
	var plug: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1.4, 2.0, 2.4)
	plug.shape = box
	plug.position = door + Vector3(0, 1, -1.4)
	model.add_child(plug)
	check(_unreachable("home", model).size() == (_town.places.home.fixtures as Dictionary).size(), "a walled-up door went unnoticed")
	model.free()


func _missing(n: String, model: Node3D) -> Array[String]:
	var bad: Array[String] = []
	var fixtures: Dictionary = _town.places[n].fixtures
	for id: String in fixtures:
		var spot: Vector3 = _vec(fixtures[id].pos) - _vec(_town.places[n].pos)
		if not ModelCheck.has_part_at(model, spot, _want.fixture_words[fixtures[id].kind]):
			bad.append("%s has no part at its spot" % id)
	return bad


func _unreachable(n: String, model: Node3D) -> Array[String]:
	var bad: Array[String] = []
	var p: Dictionary = _town.places[n]
	var at: Vector3 = _vec(p.pos)
	var door: Vector3 = _vec(p.door) - at
	var size: Vector3 = _vec(p.size)
	var area: Rect2 = Rect2(-size.x / 2, -size.z / 2, size.x, size.z)
	var out: Vector3 = Vector3(signf(door.x) if absf(door.x) > size.x / 2 - 0.1 else 0.0, 0, 0)
	if out == Vector3.ZERO:
		out.z = signf(door.z)
	var start: Vector3 = door + out * 0.6
	area = area.expand(Vector2(start.x, start.z) + Vector2(out.x, out.z) * 0.2) if out.x != 0.0 else area.expand(Vector2(0, start.z + out.z * 0.2))
	var seen: Dictionary = ModelCheck.reach(Vector2(start.x, start.z), area, ModelCheck.blocked(ModelCheck.walls(model)))
	for id: String in p.fixtures:
		var spot: Vector3 = _vec(p.fixtures[id].pos) - at
		if not ModelCheck.can_get_near(seen, Vector2(spot.x, spot.z), NEAR):
			bad.append("%s cannot be reached from the door" % id)
	return bad


func _whole_town() -> Array[Array]:
	var solid: Array[Array] = []
	for n: String in _town.places:
		_add(solid, n, Transform3D(Basis.IDENTITY, _vec(_town.places[n].pos)))
	var plan: Dictionary = ModelCheck.read(ModelCheck.DIR + "scatter.json")
	for n: String in plan.models:
		for t: Array in plan.models[n]:
			_add(solid, n, Transform3D(Basis(Vector3.UP, deg_to_rad(t[3])).scaled(Vector3.ONE * float(t[4])), Vector3(t[0], t[1], t[2])))
	return solid


func _add(solid: Array[Array], n: String, at: Transform3D) -> void:
	var model: Node3D = ModelCheck.open(_book[n].file)
	solid.append_array(ModelCheck.walls(model, at))
	model.free()


func _vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
