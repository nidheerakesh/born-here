class_name KitchenThings extends Node3D
## Everything in the kitchen that is not a vessel: food on the shelf and on the cloth, the knife, the spoons.

## By item id: {node, n, box, at}.
var shown: Dictionary = {}


func clear() -> void:
	for id: int in shown:
		(shown[id].node as Node).queue_free()
	shown.clear()


## Brings the pictures in line with what the hands can reach. Returns the boxes round them for the pointer.
func show_all(bench: Bench) -> Dictionary:
	for id: int in shown.keys():
		if not bench.spots.has(id) or bench.spots[id] == Vector3.INF:
			_drop(id)
	var boxes: Dictionary = {}
	for id: int in bench.spots:
		var at: Vector3 = bench.spots[id]
		if bench.food.has(id) or at == Vector3.INF:
			continue
		var i: Item = bench.sim.item(id)
		var n: int = _how_many(i)
		if shown.has(id) and shown[id].n != n:
			_drop(id)
		if not shown.has(id):
			_make(id, i.kind, n, at, bench.plan)
		shown[id].at = at
		var b: AABB = shown[id].box
		boxes[id] = AABB(at + b.position, b.size).grow(0.008)
	return boxes


func step(soft: float) -> void:
	for id: int in shown:
		var node: Node3D = shown[id].node
		if not node.global_position.is_equal_approx(shown[id].at):
			node.global_position = node.global_position.lerp(shown[id].at, soft)


func _drop(id: int) -> void:
	(shown[id].node as Node).queue_free()
	shown.erase(id)


static func _how_many(i: Item) -> int:
	var one: float = i.def().get("piece_g", 0.0)
	return clampi(ceili(i.amount / one - 0.05), 1, 9) if one > 0.0 and i.def().get("unit", "g") == "g" else 1


func _make(id: int, kind: String, n: int, at: Vector3, plan: CounterPlan) -> void:
	var node: Node3D = Node3D.new()
	var box: AABB = _heap(node, kind, n)
	node.rotation.y = atan2(plan.out.x, plan.out.z)
	if kind in ["knife", "spoon"]:
		node.rotation.y += PI * 0.5
		box = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO) * box
	add_child(node)
	node.global_position = at
	shown[id] = {"node": node, "n": n, "box": box, "at": at}


## One to nine of a kind: a middle, a ring round it and some on top. Drawn as one.
static func _heap(node: Node3D, kind: String, n: int) -> AABB:
	var box: AABB = HeldView.box_of(kind)
	var all: AABB = box
	var spots: Array[Transform3D] = []
	for k: int in n:
		var a: float = k * TAU / 5.0
		var out: float = maxf(box.size.x, box.size.z) * (0.0 if k == 0 else 0.55 if k > 5 else 0.95)
		var t: Transform3D = Transform3D(Basis(Vector3.UP, k * 1.7), Vector3(cos(a) * out, box.size.y * 0.75 * (1 if k > 5 else 0), sin(a) * out))
		spots.append(t)
		all = all.merge(AABB(box.position + t.origin, box.size))
	for row: Array in FoodMeshes.parts(HeldView.file_of(kind)):
		if n == 1:
			var m: MeshInstance3D = MeshInstance3D.new()
			m.mesh = row[0]
			m.transform = row[1]
			node.add_child(m)
			continue
		var many: MultiMeshInstance3D = MultiMeshInstance3D.new()
		many.multimesh = MultiMesh.new()
		many.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		many.multimesh.mesh = row[0]
		many.multimesh.instance_count = n
		for k: int in n:
			many.multimesh.set_instance_transform(k, spots[k] * (row[1] as Transform3D))
		node.add_child(many)
	return all
