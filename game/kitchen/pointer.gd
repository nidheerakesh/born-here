class_name KitchenPointer extends RefCounted
## Finds what the hand is over, from a line through the eye. Plain sums, no physics, so tests can use it too.

const NONE: Dictionary = {"on": "none"}

var plan: CounterPlan
var bench: Bench
## Boxes round things that are not vessels: {item id: AABB in the world}.
var boxes: Dictionary = {}
var knob: AABB
var handle: AABB


## `views` are the vessels on show. The one in the hand is left out.
func find(eye: Vector3, ahead: Vector3, views: Dictionary) -> Dictionary:
	var best: Dictionary = NONE
	var least: float = INF
	var in_hand: int = bench.held.get("item", 0)
	for id: int in views:
		var v: VesselView = views[id]
		if id == in_hand or not v.visible:
			continue
		var t: Dictionary = _in_vessel(id, v, eye, ahead)
		if not t.is_empty() and float(t.far) < least:
			least = t.far
			best = t
	for id: int in boxes:
		if id != in_hand:
			var far: float = _hit(boxes[id], eye, ahead)
			if far < least:
				least = far
				best = {"on": "thing", "item": id, "at": eye + ahead * far, "far": far}
	for pair: Array in [[knob, "knob"], [handle, "handle"]]:
		if (pair[0] as AABB).size != Vector3.ZERO and in_hand == 0:
			var far: float = _hit(pair[0], eye, ahead)
			if far < least:
				least = far
				best = {"on": pair[1], "at": (pair[0] as AABB).get_center(), "far": far}
	if best.on != "none":
		return best
	return _place(eye, ahead)


## Worktop, flame, sink, shelf or bag.
func _place(eye: Vector3, ahead: Vector3) -> Dictionary:
	var up: Variant = Plane(plan.out, plan.spot(0.0, -float(bench._k.counter.deep_m) + 0.12)).intersects_ray(eye, ahead)
	if up != null and (up as Vector3).y > plan.top_y + 0.45:
		return {"on": "shelf", "at": up}
	var on: Variant = Plane(Vector3.UP, Vector3(0, plan.top_y, 0)).intersects_ray(eye, ahead)
	if on == null:
		return NONE
	var at: Vector3 = on
	if plan.stove != "" and Vector2(at.x - plan.burner.x, at.z - plan.burner.z).length() < 0.17:
		return {"on": "stove", "at": plan.burner}
	if plan.tap != "" and absf(plan.along(at) - plan.along(plan.basin)) < 0.36 and absf(plan.towards(at)) < 0.24:
		return {"on": "sink", "at": plan.basin}
	if plan.bag_at != Vector3.ZERO and at.distance_to(plan.bag_at) < 0.17:
		return {"on": "bag", "at": plan.bag_at}
	if plan.on_worktop(at, 0.12):
		return {"on": "counter", "at": at}
	return {"on": "none", "at": at}


func _in_vessel(id: int, v: VesselView, eye: Vector3, ahead: Vector3) -> Dictionary:
	var f: FoodPieces = v.food
	var back: Transform3D = v.global_transform.affine_inverse()
	var o: Vector3 = back * eye
	var d: Vector3 = (back.basis * ahead).normalized()
	if d.y > -0.05:
		return {}
	var surface: float = f.shape.floor_y + maxf(maxf(float(f.mix.get("bed", 0.0)), float(f.mix.get("level", 0.0))), 0.008)
	var rim: Vector3 = o + d * ((f.shape.rim_y() - o.y) / d.y)
	var deep: Vector3 = o + d * ((surface - o.y) / d.y)
	if f.shape.over(rim.x, rim.z, -0.004):
		var local: Vector3 = f.shape.inside(deep, 0.012)
		var t: Dictionary = {"on": "vessel", "item": id, "at": v.global_transform * local, "local": local, "far": (local - o).length(), "inside": true}
		var p: FoodPieces.Piece = _piece_on(f, o, d)
		if p != null:
			t.on = "piece"
			t.piece = p
			t.at = v.global_transform * p.at
		return t
	var box: AABB = AABB()
	for row: Array in FoodMeshes.parts(VesselView.MODELS[f.kind]):
		var b: AABB = (row[1] as Transform3D) * (row[0] as Mesh).get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	var far: float = _hit(box.grow(0.004), o, d)
	if far == INF:
		return {}
	return {"on": "vessel", "item": id, "at": v.global_transform * (o + d * far), "local": f.shape.inside(deep, 0.012), "far": far, "inside": false}


func _piece_on(f: FoodPieces, o: Vector3, d: Vector3) -> FoodPieces.Piece:
	var best: FoodPieces.Piece = null
	var least: float = 0.0
	for p: FoodPieces.Piece in f.pieces:
		if p.form == "melt" or p.held:
			continue
		var small: bool = p.form in ["loose", "curd"]
		var wide: float = 0.016 if small else f.shape.low_r if p.form in FoodPieces.SHEETS else FoodPhysics._half_width(p) + 0.006
		var along: float = (p.at - o).dot(d)
		var off: float = (o + d * along).distance_to(p.at) - wide
		if small and off < 0.0:
			off = off * 0.2  # one big thing under the hand comes before the crumbs on it
		if off < least:
			least = off
			best = p
	return best


static func _hit(box: AABB, o: Vector3, d: Vector3) -> float:
	var at: Variant = box.intersects_ray(o, d)
	return o.distance_to(at) if at != null else INF
