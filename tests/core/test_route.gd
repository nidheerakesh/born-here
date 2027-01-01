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


func test_nobody_goes_through_a_wall_between_two_spots_in_the_street() -> void:
	var spots: Array[Vector3] = []
	for x: int in range(-60, 60, 9):
		for z: int in range(-24, 25, 8):
			if map.place_at(Vector3(x, 0, z)) == "street":
				spots.append(Vector3(x, 0, z))
	var bad: Array[String] = []
	for a: Vector3 in spots:
		for b: Vector3 in spots:
			var at: Vector3 = a
			for p: Vector3 in map.route(a, b):
				if _through(at, p) != "":
					bad.append("%s to %s: %s" % [a, b, _through(at, p)])
				at = p
			same(at, b, "gets there")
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


## Pushes a player against every building, in short steps as the client sends them.
func test_a_steered_player_stops_at_walls() -> void:
	var bad: Array[String] = []
	var pushes: int = 0
	for id: String in map.places:
		if map.places[id].kind in TownMap.OPEN or map.places[id].kind == "tea_stall" or map.places[id].kind == "market":
			continue
		var c: Vector3 = map.centre(id)
		var half: Vector3 = Data.vec(map.places[id].size) * 0.5
		for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK] as Array[Vector3]:
			for along: float in range(-8, 9):
				var out: Vector3 = c + side * (half + Vector3.ONE * 0.4) + side.cross(Vector3.UP) * half * (along / 9.0)
				if map.place_at(out) != "street" or out.distance_to(map.door(id)) < 1.6:
					continue
				for inward: bool in [true, false]:
					var at: Vector3 = out if inward else map.standing(out - side * 1.6)
					var dir: Vector3 = -side if inward else side
					var from: Vector3 = at
					var deep: bool = false
					for n: int in 40:
						for p: Vector3 in map.steer(at, at + dir * 1.6):
							var next: Vector3 = at.move_toward(p, 0.3)
							deep = deep or _inside_something(at.lerp(next, 0.5)) or _inside_something(next)
							at = next
					pushes += 1
					if deep:
						bad.append("%s from %s going %s to %s" % [id, from, dir, at])
	check(pushes > 400, "only %d pushes" % pushes)
	check(bad.is_empty(), "%d went through, such as %s" % [bad.size(), bad.slice(0, 5)])


func test_a_steered_player_gets_in_by_the_door_and_off_the_bed() -> void:
	for id: String in ["home", "house_1", "clinic"]:
		var at: Vector3 = map.door(id)
		for p: Vector3 in map.route(at, map.centre(id)):
			while at.distance_to(p) > 0.02:
				var was: Vector3 = at
				at = at.move_toward(map.steer(at, at.move_toward(p, 0.4))[0], 0.4)
				if at.distance_to(was) < 0.001:
					break
		check(at.distance_to(map.centre(id)) < 0.6, "%s: stuck at %s" % [id, at])
	for f: String in map.fixtures:
		if map.fixtures[f].kind == "bed":
			var bed: Vector3 = map.fixtures[f].pos
			var beside: Vector3 = map.standing(bed)
			same(map.steer(bed, beside).back(), beside, f + " can be left")


## Solid here and 25 cm to every side. Walls are at least half a metre deep for the middle of a body.
func _inside_something(pos: Vector3) -> bool:
	for x: int in range(-5, 6):
		for z: int in range(-5, 6):
			if map.can_stand(pos + Vector3(x, 0, z) * 0.05):
				return false
	return true


## The building a straight walk goes through, more than a door's depth in.
func _through(a: Vector3, b: Vector3) -> String:
	for id: String in map.places:
		if map.places[id].kind not in TownMap.OPEN:
			var size: Vector3 = Data.vec(map.places[id].size)
			if AABB(map.centre(id) - size * 0.5, size).grow(-0.1).intersects_segment(a + Vector3.UP, b + Vector3.UP):
				return id
	return ""


func test_many_towns_are_light() -> void:
	Sim.new_game(1)
	var before: int = OS.get_static_memory_usage()
	var towns: Array[Sim] = []
	for n: int in 20:
		towns.append(Sim.new_game(n))
	var each: float = (OS.get_static_memory_usage() - before) / 20.0 / 1048576.0
	check(each < 1.0, "a town takes %.2f MB" % each)
