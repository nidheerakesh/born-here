class_name ModelCheck extends RefCounted
## Looks a town model over and says in words what is wrong with it. An empty list means it is fine.

const DIR: String = "res://art/export/town/"
const BODY: float = 0.3                 # radius of a person
const LOW: float = 0.25                 # feet step over anything lower
const HIGH: float = 1.7
const CELL: float = 0.1


static func read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


static func open(file: String) -> Node3D:
	var scene: PackedScene = load(DIR + file) as PackedScene
	return scene.instantiate() as Node3D if scene != null else null


static func meshes(model: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for m: Node in model.find_children("*", "MeshInstance3D", true, false):
		out.append(m as MeshInstance3D)
	return out


## Where a node stands inside its model; works without a scene tree.
static func place(node: Node3D, model: Node) -> Transform3D:
	var t: Transform3D = Transform3D.IDENTITY
	var n: Node = node
	while n != model:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


static func bounds(model: Node, far: bool = false) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	for m: MeshInstance3D in meshes(model):
		if String(m.name).ends_with("_far") != far:
			continue
		var b: AABB = place(m, model) * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Each mesh counts once: a shadow-only part that shows the same mesh again adds nothing to the model.
static func triangles(model: Node, far: bool) -> int:
	var sum: int = 0
	for m: MeshInstance3D in meshes(model):
		if borrowed(m, model):
			continue
		if String(m.name).ends_with("_far") == far:
			for i: int in m.mesh.get_surface_count():
				var a: Array = m.mesh.surface_get_arrays(i)
				var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				sum += index.size() / 3
	return sum


## True for a part that only casts a shadow and uses the mesh of another, drawn part.
static func borrowed(part: MeshInstance3D, model: Node) -> bool:
	if part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return false
	return meshes(model).any(func(m: MeshInstance3D) -> bool: return m != part and m.mesh == part.mesh and m.cast_shadow != part.cast_shadow)


## Every surface must use one of the town's shared materials.
static func materials(model: Node) -> Array[String]:
	var bad: Array[String] = []
	if meshes(model).is_empty():
		bad.append("has no mesh")
	for m: MeshInstance3D in meshes(model):
		for i: int in m.mesh.get_surface_count():
			var mat: Material = m.mesh.surface_get_material(i)
			if mat == null or not mat.resource_path.begins_with(DIR + "mat/"):
				bad.append("%s surface %d has no shared material" % [m.name, i])
	return bad


static func shapes(model: Node) -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	for s: Node in model.find_children("*", "CollisionShape3D", true, false):
		if (s as CollisionShape3D).shape != null:
			out.append(s as CollisionShape3D)
	return out


## Named parts must be there and have something to see: a mesh, or a light.
static func parts(model: Node, wanted: Array) -> Array[String]:
	var bad: Array[String] = []
	for n: String in wanted:
		var part: Node = model.find_child(n, true, false)
		var mesh: MeshInstance3D = part as MeshInstance3D
		if part == null:
			bad.append("has no part named " + n)
		elif not part is Light3D and (mesh == null or mesh.mesh == null or mesh.mesh.get_surface_count() == 0):
			bad.append("has nothing to see in part " + n)
	return bad


## A part named by one of `words` (a number may follow) must stand within 0.3 m of the spot.
static func has_part_at(model: Node, spot: Vector3, words: Array) -> bool:
	for m: MeshInstance3D in meshes(model):
		var fits: bool = false
		for w: String in words:
			fits = fits or String(m.name).rstrip("_0123456789") == w
		if not fits:
			continue
		var b: AABB = place(m, model) * m.get_aabb()
		var near: Vector2 = Vector2(clampf(spot.x, b.position.x, b.end.x), clampf(spot.z, b.position.z, b.end.z))
		if near.distance_to(Vector2(spot.x, spot.z)) <= 0.3:
			return true
	return false


## Boxes a person would bump into, as [transform, half size].
static func walls(model: Node3D, at: Transform3D = Transform3D.IDENTITY) -> Array[Array]:
	var out: Array[Array] = []
	for s: CollisionShape3D in shapes(model):
		var box: BoxShape3D = s.shape as BoxShape3D
		if box != null:
			out.append([at * place(s, model), box.size * 0.5])
	return out


## True when a standing person at x, z touches the box.
static func touches(wall: Array, x: float, z: float) -> bool:
	var t: Transform3D = wall[0]
	var h: Vector3 = wall[1]
	for y: float in [LOW + 0.01, 0.6, 1.0, 1.35, HIGH]:
		var p: Vector3 = t.affine_inverse() * Vector3(x, y, z)
		if p.distance_to(p.clamp(-h, h)) < BODY:
			return true
	return false


## Squares of 10 cm that a person cannot stand on.
static func blocked(solid: Array[Array]) -> Dictionary:
	var out: Dictionary = {}
	for w: Array in solid:
		var h: Vector3 = w[1]
		var b: AABB = (w[0] as Transform3D) * AABB(-h, h * 2.0)
		if b.position.y > HIGH or b.end.y < LOW:
			continue
		for i: int in range(floori((b.position.x - BODY) / CELL), ceili((b.end.x + BODY) / CELL) + 1):
			for j: int in range(floori((b.position.z - BODY) / CELL), ceili((b.end.z + BODY) / CELL) + 1):
				var key: Vector2i = Vector2i(i, j)
				if not out.has(key) and touches(w, i * CELL, j * CELL):
					out[key] = true
	return out


## Squares a person can walk to from `start` without leaving `area`.
static func reach(start: Vector2, area: Rect2, wall: Dictionary) -> Dictionary:
	var first: Vector2i = Vector2i((start / CELL).round())
	var seen: Dictionary = {}
	if wall.has(first):
		return seen
	seen[first] = true
	var todo: Array[Vector2i] = [first]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if not seen.has(n) and not wall.has(n) and area.has_point(Vector2(n) * CELL):
				seen[n] = true
				todo.append(n)
	return seen


static func can_get_near(seen: Dictionary, spot: Vector2, within: float) -> bool:
	var mid: Vector2i = Vector2i((spot / CELL).round())
	var r: int = ceili(within / CELL)
	for i: int in range(-r, r + 1):
		for j: int in range(-r, r + 1):
			if Vector2(i, j).length() * CELL <= within and seen.has(mid + Vector2i(i, j)):
				return true
	return false
