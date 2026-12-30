class_name VesselShape extends RefCounted
## The inside of a pot, pan, bowl, plate or board: how high so much food or water stands in it.
## Metres, from the bottom of the model. Sizes come from art/export/town/vessels.json.

const STEPS: int = 24

var kind: String
var flat: bool = false
var floor_y: float
var low_r: float
var top_r: float
var height: float
var holds_ml: float
## Half sizes of a board.
var half: Vector2 = Vector2.ZERO

static var _all: Dictionary = {}


static func of(vessel_kind: String) -> VesselShape:
	if not _all.has(vessel_kind):
		_all[vessel_kind] = VesselShape.new(vessel_kind)
	return _all[vessel_kind]


func _init(vessel_kind: String) -> void:
	kind = vessel_kind
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/export/town/vessels.json"))[kind]
	floor_y = d.floor_y
	holds_ml = d.holds_ml
	if d.get("flat", false):
		flat = true
		half = Vector2(d.size[0], d.size[1]) * 0.5 * Vector2(0.78, 0.86)
		low_r = half.y
		top_r = half.y
		height = 0.04
		return
	if d.has("tray"):  # food lies on the holes, above the water
		floor_y = d.tray.floor_y
		low_r = d.tray.inner_radius
		top_r = low_r
		height = d.tray.inner_height
		return
	low_r = d.inner_radius_bottom
	top_r = d.inner_radius_top
	height = d.inner_height


func rim_y() -> float:
	return floor_y + height


## Inside radius at a height above the floor of the vessel.
func radius(h: float) -> float:
	return lerpf(low_r, top_r, clampf(h / height, 0.0, 1.0))


## Millilitres below a height.
func volume(h: float) -> float:
	var r: float = radius(h)
	return PI * h * (low_r * low_r + low_r * r + r * r) / 3.0 * 1000000.0


## How high `ml` stands above the floor of the vessel. Never over the rim.
func level(ml: float) -> float:
	var a: float = 0.0
	var b: float = height
	if ml >= volume(b):
		return b
	for n: int in STEPS:
		var m: float = (a + b) * 0.5
		if volume(m) < ml:
			a = m
		else:
			b = m
	return (a + b) * 0.5


## Whether a spot, seen from above, is over the opening.
func over(x: float, z: float, more: float = 0.0) -> bool:
	if flat:
		return absf(x) < half.x + more and absf(z) < half.y + more
	return Vector2(x, z).length() < top_r + more


## The nearest spot inside, `edge` away from the wall.
func inside(at: Vector3, edge: float) -> Vector3:
	if flat:
		return Vector3(clampf(at.x, -half.x + edge, half.x - edge), at.y, clampf(at.z, -half.y + edge, half.y - edge))
	var r: float = maxf(radius(at.y - floor_y) - edge, 0.002)
	var flat_at: Vector2 = Vector2(at.x, at.z).limit_length(r)
	return Vector3(flat_at.x, at.y, flat_at.y)
