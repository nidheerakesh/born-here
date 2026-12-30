extends TestCase
## Inside the real buildings, nobody's way to a fixture goes through a wall.

const NEAR: float = 1.3                 # people stop this close to what they use

var _map: TownMap = TownMap.new()
var _book: Dictionary = ModelCheck.read(ModelCheck.DIR + "models.json")


func test_the_floor_plans_match_the_models() -> void:
	var made: Variant = JSON.parse_string(JSON.stringify(load("res://tools/floors.gd").plans()))
	check(made == Data.dict("floors"), "data/floors.json is old: run tools/floors.sh")


func test_ways_indoors_are_clear() -> void:
	for n: String in _map.places:
		var place: Dictionary = _map.places[n]
		var model: Node3D = ModelCheck.open(_book[n].file)
		var stop: Dictionary = ModelCheck.blocked(ModelCheck.walls(model, Transform3D(Basis.IDENTITY, _map.centre(n))))
		model.free()
		var street: Vector3 = _map.door(n) + (_map.door(n) - _map.centre(n)).normalized() * 2.0
		var spots: Dictionary = {"the street": street}
		for f: String in place.get("fixtures", {}):
			spots[f] = _map.fixtures[f].pos
		for a: String in spots:
			for b: String in spots:
				if a != b:
					var at: Vector3 = _hit(stop, spots[a], _map.route(spots[a], spots[b]), spots[b])
					check(at == Vector3.INF, "%s to %s is blocked at %.1f, %.1f" % [a, b, at.x, at.z])


## The first solid spot on the way, or INF. Close to either end people stand beside the thing.
func _hit(stop: Dictionary, from: Vector3, way: Array[Vector3], to: Vector3) -> Vector3:
	var start: Vector3 = from
	for p: Vector3 in way:
		var steps: int = maxi(1, ceili(from.distance_to(p) / 0.1))
		for i: int in steps + 1:
			var q: Vector3 = from.lerp(p, float(i) / steps)
			if q.distance_to(start) > NEAR and q.distance_to(to) > NEAR and stop.has(Vector2i((Vector2(q.x, q.z) / ModelCheck.CELL).round())):
				return q
		from = p
	return Vector3.INF


func test_there_is_always_somewhere_to_stand() -> void:
	for f: String in _map.fixtures:
		var spot: Vector3 = _map.standing(_map.fixtures[f].pos)
		check(_map.can_stand(spot) and spot.distance_to(_map.fixtures[f].pos) < 1.85, "%s is used from %s" % [f, spot])
