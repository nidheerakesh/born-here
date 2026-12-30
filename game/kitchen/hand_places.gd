class_name HandPlaces extends RefCounted
## Says where each hand goes for what is held: on the handle, round the rim, on the knife. For KitchenHands.

const PAN_HANDLE: Vector3 = Vector3(0.215, 0.050, 0.0)
const KNIFE_HANDLE: Vector3 = Vector3(-0.060, 0.0125, 0.0)
const SPOON_HANDLE: Vector3 = Vector3(-0.085, 0.004, 0.0)


static func of(k: Kitchen, held: Node3D) -> Dictionary:
	var right: Vector3 = k.plan.right
	var at: Vector3 = k.hand_at
	var mid: float = k.camera.mid()
	var elbow_r: Vector3 = k.plan.spot(mid + 0.27, 1.0) + Vector3.UP * 0.26
	var elbow_l: Vector3 = k.plan.spot(mid - 0.27, 1.0) + Vector3.UP * 0.26
	match String(k.bench.held.get("is", "")):
		"":
			var pose: String = "pinch" if k.target.on in ["knob", "handle"] else "rest"
			return {"right": {"pose": pose, "at": at + Vector3.UP * 0.014, "bar": -right, "arm": elbow_r - at}}
		"pieces":
			return {"right": {"pose": "pinch", "at": held.global_position + Vector3.UP * 0.010, "bar": -right, "arm": elbow_r - at, "stiff": true}}
		"lump":
			return {"right": {"pose": "cup", "at": held.global_position + Vector3.UP * 0.030, "bar": -right, "arm": elbow_r - at, "stiff": true}}
		"stuff":
			var box: AABB = HeldView.box_of(k.bench.held.kind)
			var spot: Vector3 = held.global_transform * Vector3(box.end.x - 0.012, box.size.y * 0.45, 0.0)
			return {"right": _round(spot, held.global_basis.y.normalized(), elbow_r + right * 0.25)}
		"vessel":
			var v: VesselView = k.views.get(k.bench.held.item)
			return _on_vessel(v, elbow_r + right * 0.2, elbow_l - right * 0.2) if v != null else {}
		"tool":
			return _on_tool(k, held, elbow_r, elbow_l)
	return {}


static func _round(spot: Vector3, up: Vector3, elbow: Vector3) -> Dictionary:
	return {"pose": "cup", "at": spot, "bar": up, "arm": elbow - spot, "stiff": true}


static func _on_vessel(v: VesselView, elbow_r: Vector3, elbow_l: Vector3) -> Dictionary:
	var t: Transform3D = v.global_transform
	if v.food.kind == "pan":
		var spot: Vector3 = t * PAN_HANDLE
		return {"right": {"pose": "grip", "at": spot, "bar": -t.basis.x.normalized(), "arm": elbow_r - spot, "stiff": true}}
	var s: VesselShape = v.food.shape
	var wide: float = {"pot": 0.146, "steam": 0.146, "board": 0.165}.get(v.food.kind, s.top_r + 0.004)
	var high: float = {"pot": 0.088, "steam": 0.088}.get(v.food.kind, s.rim_y() * 0.9)
	var up: Vector3 = t.basis.y.normalized()
	return {"right": _round(t * Vector3(wide, high, 0.0), up, elbow_r), "left": _round(t * Vector3(-wide, high, 0.0), up, elbow_l)}


static func _on_tool(k: Kitchen, held: Node3D, elbow_r: Vector3, elbow_l: Vector3) -> Dictionary:
	var along: Vector3 = held.global_basis.x.normalized()
	var over: bool = k.target.get("inside", false)
	if k.bench.held.kind == "knife":
		var spot: Vector3 = held.global_transform * KNIFE_HANDLE
		var both: Dictionary = {"right": {"pose": "grip", "at": spot, "bar": along, "arm": elbow_r + k.plan.right * 0.3 - spot, "stiff": true}}
		if over:
			var by: Vector3 = k.hand_at - k.plan.right * 0.050
			both["left"] = {"pose": "cup", "at": by + Vector3.UP * 0.018, "bar": k.plan.right, "arm": elbow_l - by}
		return both
	var grip: Vector3 = held.global_transform * SPOON_HANDLE
	return {"right": {"pose": "grip", "at": grip, "bar": -along, "arm": elbow_r - grip, "stiff": true}}
