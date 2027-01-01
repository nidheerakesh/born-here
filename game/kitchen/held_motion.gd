class_name HeldMotion extends RefCounted
## Where the thing in the hand is and how it leans: lifted over the target, tipped, rocking as a knife does.

var k: Kitchen
var view: HeldView

static var _hand: Dictionary = Data.dict("kitchen").hand


func _init(kitchen: Kitchen, held_view: HeldView) -> void:
	k = kitchen
	view = held_view


## Where the lifted thing should be: over the k.target, high enough to clear it.
func goal() -> Vector3:
	var at: Vector3 = k.target.get("at", k.hand_at)
	var up: float = 0.0
	match String(k.bench.held.get("is", "")):
		"":
			if k.target.get("inside", false):  # an empty hand stays above the rim, on the line of sight
				var rim: float = (k.views[k.target.item] as Node3D).global_position.y + k.bench.food[k.target.item].shape.rim_y() + 0.012
				var eye: Vector3 = k.camera.global_position
				return at.lerp(eye, clampf((rim - at.y) / maxf(eye.y - at.y, 0.01), 0.0, 0.8))
			return at
		"tool": return at
		"pieces", "lump": up = _hand.lift_m
		"vessel": up = _hand.vessel_lift_m if k.tilt < 10.0 else _hand.pour_lift_m
		"stuff": up = _hand.pour_lift_m
	if k.target.has("item") and k.views.has(k.target.get("item", 0)):
		at.y = maxf(at.y, (k.views[k.target.item] as Node3D).global_position.y + k.bench.food[k.target.item].shape.rim_y())
	elif k.target.on in ["counter", "sink"]:
		at.y = k.plan.top_y
		up *= 0.55
	elif k.target.on in ["shelf", "mouth"]:
		up = 0.0
	return at + Vector3.UP * up


func facing() -> Basis:
	return Basis(Vector3.UP, atan2(k.plan.out.x, k.plan.out.z))


## A vessel is held by its right side and tips to the left, its lip over the spot under the hand.
func vessel(v: VesselView) -> Transform3D:
	var lean: float = deg_to_rad(k.tilt)
	var s: VesselShape = v.food.shape
	var r: float = s.half.x if s.flat else s.top_r
	if k.target.on == "mouth":
		return Transform3D(Basis(k.plan.right, lean * 0.6) * facing(), k.target.at)
	var tipped: Basis = Basis(k.plan.out, lean) * facing()
	var lip: Vector3 = tipped * Vector3(-r, s.rim_y(), 0) - Vector3.UP * 0.02
	return Transform3D(tipped, k.hand_at - lip * clampf(k.tilt / 25.0, 0.0, 1.0))


func show_held(soft: float) -> void:
	match String(k.bench.held.get("is", "")):
		"pieces":
			view.show_pieces(k.bench.held.pieces, k.turn)
			view.global_basis = Basis.IDENTITY
			view.global_position = view.global_position.lerp(k.hand_at, soft)
		"lump":
			view.show_thing(k.bench.held.kind)
			view.global_basis = facing() * Basis(Vector3.UP, k.turn) * Basis(Vector3.BACK, 0.25)
			view.global_position = view.global_position.lerp(k.hand_at, soft)
		"stuff":
			view.show_thing(k.bench.held.kind)
			var box: AABB = HeldView.box_of(k.bench.held.kind)
			var b: Basis = Basis(k.plan.out, deg_to_rad(k.tilt * 1.15)) * facing()
			view.global_basis = b
			view.global_position = view.global_position.lerp(k.hand_at - (b * Vector3(-box.size.x * 0.3, box.size.y, 0)) * clampf(k.tilt / 25.0, 0.0, 1.0), soft)
		"tool": _show_tool(soft)
		_:
			if k.flying.is_empty():
				view.clear()
				return
			var fly: Dictionary = k.flying[0]
			view.show_pieces(fly.pieces, k.turn)
			var home: Vector3 = fly.from
			if k.views.has(fly.vessel):
				home = (k.views[fly.vessel] as Node3D).global_transform * (fly.pieces[0] as FoodPieces.Piece).at
			view.global_position = (fly.from as Vector3).lerp(home, fly.t) + Vector3.UP * 0.05 * sin(PI * float(fly.t))


func _show_tool(soft: float) -> void:
	var kind: String = k.bench.held.kind
	view.show_thing(kind)
	var at: Vector3 = k.hand_at
	var b: Basis
	var over: Node3D = k.views.get(k.target.get("item", 0))
	if kind == "knife":
		# Blade away from the person, edge down; it rocks as it comes down.
		var down: float = sin(PI * clampf(k.chop_left / float(_hand.chop_s), 0.0, 1.0))
		b = facing() * Basis(Vector3.UP, PI * 0.5 + 0.12 + k.turn) * Basis(Vector3.RIGHT, -PI * 0.5)
		b = Basis(k.plan.right, 0.22 - 0.22 * down + sin(k.chop_left * 24.0) * 0.12 * down) * b
		if over != null:
			at.y = over.global_position.y + k.bench.food[k.target.item].shape.floor_y
		at += Vector3.UP * lerpf(0.075, 0.022, down) - b * Vector3(0.10, 0.0125, 0.0)
	else:
		var inside: bool = k.target.get("inside", false) and over != null
		var full: bool = k.bench.held.has("scoop")
		b = Basis(k.plan.out, 0.30 if full else 0.95 if inside else 0.35) * Basis(k.plan.right, 0.45 if inside and not full else 0.1) * facing() * Basis(Vector3.UP, PI)
		if full:
			at += Vector3.UP * 0.07
		elif inside:
			at = over.global_transform * (k.target.local as Vector3)
		else:
			at += Vector3.UP * 0.03
		at -= b * Vector3(0.135, 0.004, 0.0)
		view.show_scoop(k.bench.held.scoop.colour if full else Color.WHITE, full)
	view.global_basis = b
	view.global_position = view.global_position.lerp(at, minf(1.0, soft * 1.6))
