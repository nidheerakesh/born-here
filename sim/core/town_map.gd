class_name TownMap extends RefCounted
## Where places, fixtures and paths are. Read only, from data/places.json.

## Places without walls, which can be walked across.
const OPEN: Array[String] = ["farm", "pond", "green", "cemetery"]
## How far from a wall people go round a corner, in metres.
const AROUND: float = 0.7
## The floor plans keep people a little way from walls. Whoever steers by hand can come closer, by this many metres.
const CLOSER: float = 0.15
## How much longer than the straight line a way round something may be, in metres, for a steered step.
const DETOUR: float = 1.0

var places: Dictionary
var fixtures: Dictionary = {}
var _graph: AStar3D = AStar3D.new()
static var _shared: TownMap
var _node_of: Dictionary = {}
var _edges: Array[PackedInt64Array] = []
var _walls: Array[AABB] = []
var _floors: Dictionary[String, FloorPlan] = {}
var _way_out: Dictionary[Vector3, Array] = {}


## The map never changes, so all towns in one program share it: the floor plans are large.
static func shared() -> TownMap:
	if _shared == null:
		_shared = TownMap.new()
	return _shared


func _init() -> void:
	var d: Dictionary = Data.dict("places")
	places = d.places
	for id: String in places:
		var fs: Dictionary = places[id].get("fixtures", {})
		for f: String in fs:
			fixtures[f] = {"kind": fs[f].kind, "place": id, "pos": Data.vec(fs[f].pos)}
	var nodes: Dictionary = d.paths.nodes
	for n: String in nodes:
		_node_of[n] = _graph.get_point_count()
		_graph.add_point(_node_of[n], Data.vec(nodes[n]))
	for e: Array in d.paths.edges:
		_graph.connect_points(_node_of[e[0]], _node_of[e[1]])
		_edges.append(PackedInt64Array([_node_of[e[0]], _node_of[e[1]]]))
	for id: String in places:
		if places[id].kind not in OPEN:
			var size: Vector3 = Data.vec(places[id].size)
			# A little smaller, so that a door on the edge can be reached.
			_walls.append(AABB(centre(id) - size * 0.5, size).grow(-0.05))
	var f: Dictionary = Data.dict("floors")
	for id: String in f.plans:
		_floors[id] = FloorPlan.new(f.plans[id].first, f.plans[id].rows, f.cell)
	_find_ways_out()


func centre(place: String) -> Vector3:
	return Data.vec(places[place].pos)


func door(place: String) -> Vector3:
	return Data.vec(places[place].door)


## The place whose floor contains this point, or "street".
func place_at(pos: Vector3) -> String:
	for id: String in places:
		var c: Vector3 = centre(id)
		var s: Array = places[id].size
		if absf(pos.x - c.x) <= float(s[0]) * 0.5 and absf(pos.z - c.z) <= float(s[2]) * 0.5:
			return id
	return "street"


## Whether a person fits there, between the walls and the furniture.
func can_stand(pos: Vector3) -> bool:
	var id: String = place_at(pos)
	return not _floors.has(id) or _floors[id].can_stand(pos)


func has_floor_plan(place: String) -> bool:
	return _floors.has(place)


## The nearest place to stand, which is `pos` itself unless something solid is there.
func standing(pos: Vector3) -> Vector3:
	return pos if can_stand(pos) else _floors[place_at(pos)].beside(pos)


## The way for someone who steers by hand: straight there, round a corner that is in the way, or
## up to the wall that stops them.
func steer(from: Vector3, to: Vector3) -> Array[Vector3]:
	var stop: Vector3 = _straight(from, to)
	if stop == to:
		return [to]
	if can_stand(to):
		var way: Array[Vector3] = route(from, to)
		if _length(from, way) <= from.distance_to(to) + DETOUR and _free(from, way):
			return way
	return [stop]


## Whether every leg of a way can be walked.
func _free(from: Vector3, way: Array[Vector3]) -> bool:
	for p: Vector3 in way:
		if _straight(from, p) != p:
			return false
		from = p
	return true


## How far a straight walk gets before something solid.
func _straight(from: Vector3, to: Vector3) -> Vector3:
	var steps: int = maxi(ceili(from.distance_to(to) / 0.05), 1)
	var last: Vector3 = from
	# Someone lying on a bed is inside it, and can get off it, but not on through the wall.
	var getting_off: bool = _solid(from)
	var place: String = place_at(from)
	# Whoever leans on a house from the street is not in it.
	var outside: bool = place == "street"
	for i: int in range(1, steps + 1):
		var p: Vector3 = from.lerp(to, float(i) / steps)
		if can_stand(p) if outside else not _solid(p):
			if getting_off and place_at(p) != place:
				return from
			getting_off = false
			if can_stand(p):
				last = p
		elif not getting_off:
			return last
	return to


## Whether a point is well inside a wall or a piece of furniture.
func _solid(pos: Vector3) -> bool:
	if can_stand(pos):
		return false
	for by: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK] as Array[Vector3]:
		if can_stand(pos + by * CLOSER) or can_stand(pos + by * CLOSER * 0.5):
			return false
	return true


## Waypoints from one point to another, leaving and entering places by the door and going
## round walls and furniture.
func route(from: Vector3, to: Vector3) -> Array[Vector3]:
	var a: String = place_at(from)
	var b: String = place_at(to)
	var out: Array[Vector3] = []
	if a == b:
		if a != "street":
			return _indoors(a, from, to)
		if _clear(from, to):
			return [to]
	var best: float = INF
	for s: Array in _joins(a, from):
		for e: Array in _joins(b, to):
			var way: Array[Vector3] = s[0].duplicate()
			if s[2] != e[2]:
				way.append_array(_graph.get_point_path(s[1], e[1]))
			var back: Array[Vector3] = e[0].duplicate()
			back.reverse()
			way.append_array(back)
			var far: float = _length(from, way)
			if far < best:
				best = far
				out = way
	if a != "street":
		out = _indoors(a, from, out[0]) + out
	out.append_array(_indoors(b, out[-1], to) if b != "street" else [to] as Array[Vector3])
	var clean: Array[Vector3] = []
	for p: Vector3 in out:
		if clean.is_empty() or clean.back().distance_to(p) > 0.01:
			clean.append(p)
	return clean


func _indoors(place: String, from: Vector3, to: Vector3) -> Array[Vector3]:
	if not _floors.has(place):
		return [to]
	return _floors[place].route(from, to)


## Ways to get onto the paths, each [points up to the path, path node to go on from, which
## path]. From a place that is its door. From the street it is the nearest spot on a path,
## round the corners of buildings where one stands in the way.
func _joins(place: String, pos: Vector3) -> Array[Array]:
	if place != "street":
		var n: int = _node_of["door_" + place]
		return [[[_graph.get_point_position(n)] as Array[Vector3], n, -1 - n]]
	var on: Array = _nearest(pos)
	var way: Array[Vector3] = []
	if on.is_empty():
		var best: float = INF
		for c: Vector3 in _way_out:
			if pos.distance_to(c) < best and _clear(pos, c):
				var far: float = _length(pos, _way_out[c])
				if far < best:
					best = far
					way = _way_out[c].duplicate()
		on = _nearest(pos, false) if way.is_empty() else _nearest(way.back())
	way.append(on[0])
	var e: PackedInt64Array = _edges[on[1]]
	return [[way, e[0], on[1]], [way, e[1], on[1]]]


## The nearest spot on a path as [spot, which path]. Empty when `clear` is asked for and
## buildings stand in front of every path.
func _nearest(pos: Vector3, clear: bool = true) -> Array:
	var best: float = INF
	var out: Array = []
	for i: int in _edges.size():
		var q: Vector3 = Geometry3D.get_closest_point_to_segment(pos, _graph.get_point_position(_edges[i][0]), _graph.get_point_position(_edges[i][1]))
		if pos.distance_to(q) < best and (not clear or _clear(pos, q)):
			best = pos.distance_to(q)
			out = [q, i]
	return out


## For every corner of every building, the shortest way round to where a path is in sight.
func _find_ways_out() -> void:
	var corners: Array[Vector3] = []
	for b: AABB in _walls:
		for x: float in [b.position.x - AROUND, b.end.x + AROUND]:
			for z: float in [b.position.z - AROUND, b.end.z + AROUND]:
				if place_at(Vector3(x, 0, z)) == "street":
					corners.append(Vector3(x, 0, z))
	var round_them: AStar3D = AStar3D.new()
	var open: Array[int] = []
	for i: int in corners.size():
		round_them.add_point(i, corners[i])
		if not _nearest(corners[i]).is_empty():
			open.append(i)
		for j: int in i:
			if _clear(corners[i], corners[j]):
				round_them.connect_points(i, j)
	for i: int in corners.size():
		var best: float = INF
		for j: int in open:
			var way: Array[Vector3] = []
			way.assign(round_them.get_point_path(i, j))
			if not way.is_empty() and _length(corners[i], way) < best:
				best = _length(corners[i], way)
				_way_out[corners[i]] = way


func _length(from: Vector3, way: Array[Vector3]) -> float:
	var far: float = 0.0
	for p: Vector3 in way:
		far += from.distance_to(p)
		from = p
	return far


## Whether a straight walk between two points stays out of every building.
func _clear(from: Vector3, to: Vector3) -> bool:
	for b: AABB in _walls:
		if b.intersects_segment(Vector3(from.x, 1.0, from.z), Vector3(to.x, 1.0, to.z)):
			return false
	return true
