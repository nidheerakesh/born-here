class_name Town extends Node3D
## The town as it is seen: buildings, green things, light, doors, things and people.
## Everything here follows World.sim and changes nothing in it.

const DIR: String = "res://art/export/town/"

## How much of it stands, 0 to 1.
var done: float = 0.0
var buildings: Dictionary[String, Node3D] = {}
var light: TownLight
var scatter: TownScatter
var doors: TownDoors
var things: TownThings
var people: TownPeople
var fixtures: TownFixtures


## Puts the town up a piece at a time, so that the screen never stands still. Await it.
func build(looks: Dictionary = {}) -> void:
	process_mode = Node.PROCESS_MODE_DISABLED  # nobody moves in a half-built town
	TownLight.fit_colours()
	var book: Dictionary = models()
	for id: String in World.sim.map.places:
		if book.has(id):
			buildings[id] = place(id, World.sim.map.centre(id))
			for part: String in book[id].get("goods", []):  # painted food; the real things are drawn instead
				for n: Node in buildings[id].find_children(part + "*", "Node3D", true, false):
					(n as Node3D).visible = false
			await _breathe(0.4 / World.sim.map.places.size())
	buildings["ground"] = place("ground", Vector3.ZERO)
	await _breathe(0.05)
	scatter = TownScatter.new()
	light = TownLight.new()
	doors = TownDoors.new()
	fixtures = TownFixtures.new()
	things = TownThings.new()
	people = TownPeople.new()
	for part: Node in [scatter, light, doors, fixtures, things, people]:
		part.name = (part.get_script() as GDScript).get_global_name()
		add_child(part)
	var plan: Dictionary = scatter.plan()
	for n: String in plan:
		scatter.plant(n, plan[n])
		await _breathe(0.35 / plan.size())
	doors.build(self)
	fixtures.build(self)
	await _breathe(0.05)
	things.build(self)
	await _breathe(0.05)
	people.build(self, looks)
	light.build(self)
	level(Settings.level())
	process_mode = Node.PROCESS_MODE_INHERIT
	done = 1.0


func _breathe(part: float) -> void:
	done += part
	await get_tree().process_frame


## Shows another life in the same streets: World.sim is a new one.
func renew(looks: Dictionary) -> void:
	people.renew(looks)
	things.renew()
	doors.renew()
	light.update(true)


## Applies a graphics level from data/play.json.
func level(l: Dictionary) -> void:
	light.level(l)
	scatter.level(l)


static func models() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DIR + "models.json"))


static func scene(model: String) -> PackedScene:
	return load(DIR + String(models_once()[model].file)) as PackedScene


static var _book: Dictionary = {}


static func models_once() -> Dictionary:
	if _book.is_empty():
		_book = models()
	return _book


func place(model: String, at: Vector3) -> Node3D:
	var n: Node3D = scene(model).instantiate()
	n.position = at
	add_child(n)
	return n


## A named spot of a building in the world, such as "stove_burner_1". Falls back to `other`.
func mark(place_id: String, spot: String, other: Vector3 = Vector3.INF) -> Vector3:
	var b: Node3D = buildings.get(place_id)
	var m: Node3D = b.get_node_or_null(spot) as Node3D if b != null else null
	return m.global_position if m != null else other


func has_mark(place_id: String, spot: String) -> bool:
	return buildings.has(place_id) and buildings[place_id].has_node(spot)


## The box of air inside a building with a roof, in world space. Empty for open places.
func room(place_id: String) -> AABB:
	var b: Node3D = buildings.get(place_id)
	if b == null or place_id == "market":
		return AABB()
	var probe: ReflectionProbe = b.get_node_or_null("RoomProbe") as ReflectionProbe
	return AABB(probe.global_position - probe.size * 0.5, probe.size) if probe != null else AABB()


## Height of the land under a point. Only the pond is not flat.
func land(at: Vector3) -> float:
	if World.sim.map.place_at(at) != "pond" or not is_inside_tree():
		return 0.0
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.9, at + Vector3.DOWN * 4.0, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	return maxf((hit.position as Vector3).y, -1.5) if not hit.is_empty() else 0.0
