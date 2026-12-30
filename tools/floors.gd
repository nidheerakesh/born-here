extends SceneTree
## Writes down where a person can stand in each building. See tools/floors.sh.


func _init() -> void:
	var f: FileAccess = FileAccess.open("res://data/floors.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(plans()).replace("]],", "]],\n") + "\n")
	f.close()
	quit()


static func plans() -> Dictionary:
	var town: Dictionary = ModelCheck.read("res://data/places.json").places
	var book: Dictionary = ModelCheck.read(ModelCheck.DIR + "models.json")
	var out: Dictionary = {"cell": ModelCheck.CELL, "plans": {}}
	for id: String in town:
		if town[id].kind in ["farm", "pond", "green"]:
			continue
		var at: Vector3 = Data.vec(town[id].pos)
		var half: Vector3 = Data.vec(town[id].size) * 0.5
		var model: Node3D = ModelCheck.open(book[id].file)
		var stop: Dictionary = ModelCheck.blocked(ModelCheck.walls(model, Transform3D(Basis.IDENTITY, at)))
		model.free()
		var a: Vector2i = Vector2i((Vector2(at.x - half.x, at.z - half.z) / ModelCheck.CELL).round())
		var b: Vector2i = Vector2i((Vector2(at.x + half.x, at.z + half.z) / ModelCheck.CELL).round())
		# Only floor that can be walked to from the door counts, not a gap behind a cupboard.
		var door: Vector3 = Data.vec(town[id].door)
		var area: Rect2 = Rect2(Vector2(a) * ModelCheck.CELL, Vector2(b - a) * ModelCheck.CELL).grow(0.05)
		var free: Dictionary = ModelCheck.reach(Vector2(door.x, door.z), area, stop)
		assert(not free.is_empty(), "The door of %s is blocked" % id)
		var rows: Array[Array] = []
		for j: int in range(a.y, b.y + 1):
			var row: Array[int] = [0]
			for i: int in range(a.x, b.x + 1):
				if free.has(Vector2i(i, j)) != (row.size() % 2 == 1):
					row.append(0)
				row[-1] += 1
			rows.append(row)
		out.plans[id] = {"first": [a.x, a.y], "rows": rows}
	return out
