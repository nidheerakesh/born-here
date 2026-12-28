class_name TownMap extends RefCounted
## Where places, fixtures and paths are. Read only, from data/places.json.

var places: Dictionary
var fixtures: Dictionary = {}
var _graph: AStar3D = AStar3D.new()
var _node_of: Dictionary = {}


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


## Waypoints from one point to another, leaving and entering places by the door.
func route(from: Vector3, to: Vector3) -> Array[Vector3]:
	var a: String = place_at(from)
	var b: String = place_at(to)
	var out: Array[Vector3] = []
	if a != b:
		var start: int = _node_of["door_" + a] if a != "street" else _graph.get_closest_point(from)
		var end: int = _node_of["door_" + b] if b != "street" else _graph.get_closest_point(to)
		for p: Vector3 in _graph.get_point_path(start, end):
			out.append(p)
	out.append(to)
	return out
