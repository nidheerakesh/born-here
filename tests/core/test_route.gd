extends TestCase

var map: TownMap = TownMap.new()


func test_nobody_is_sent_through_a_wall_from_the_street() -> void:
	var bad: Array[String] = []
	for x: int in range(-60, 60, 4):
		for z: int in range(-24, 25, 4):
			var from: Vector3 = Vector3(x, 0, z)
			if map.place_at(from) != "street":
				continue
			for to: String in map.places:
				for way: Array in [[from, map.route(from, map.door(to))], [map.door(to), map.route(map.centre(to), from)]]:
					var at: Vector3 = way[0]
					for p: Vector3 in way[1]:
						var wall: String = _through(at, p)
						if wall != "":
							bad.append("%s, %s: %s" % [from, to, wall])
						at = p
	check(bad.is_empty(), "%d bad routes, such as %s" % [bad.size(), bad.slice(0, 5)])


func test_the_street_is_joined_at_the_nearest_spot() -> void:
	var way: Array[Vector3] = map.route(Vector3(-26, 0, 0), map.centre("home"))
	check(way[0].distance_to(Vector3(-26, 0, 0)) < 0.1, "starts by walking to %s" % way[0])


func test_two_spots_on_one_road_need_no_detour() -> void:
	var here: Vector3 = Vector3(6, 0, 1)
	var far: float = 0.0
	var at: Vector3 = here
	for p: Vector3 in map.route(here, map.door("house_2")):
		far += at.distance_to(p)
		at = p
	check(far < here.distance_to(map.door("house_2")) + 6.0, "walks %s m" % far)


## The building a straight walk goes through, more than a door's depth in.
func _through(a: Vector3, b: Vector3) -> String:
	for id: String in map.places:
		if map.places[id].kind not in TownMap.OPEN:
			var size: Vector3 = Data.vec(map.places[id].size)
			if AABB(map.centre(id) - size * 0.5, size).grow(-0.1).intersects_segment(a + Vector3.UP, b + Vector3.UP):
				return id
	return ""
