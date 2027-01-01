class_name StandAside extends RefCounted
## While the kitchen is open it draws the pots and the hands itself. The town's own pictures of the same things,
## and of the person who leans in, are out of sight that long. Without a town, as in the test scene, it does nothing.

var _things: Node
var _people: Node
var _away: Array[Node3D] = []


func look_for(root: Node) -> void:
	_things = null
	_people = null
	for n: Node in root.find_children("*", "Node3D", true, false):
		var s: Script = n.get_script()
		if s == null:
			continue
		match s.get_global_name():
			&"TownThings": _things = n
			&"TownPeople": _people = n


## Every frame, because the town makes its pictures anew when something moves.
func step(things: Array, person: int) -> void:
	_hide_in(_things, things)
	_hide_in(_people, [person])


func back() -> void:
	for n: Variant in _away:
		if is_instance_valid(n):
			(n as Node3D).visible = true
	_away.clear()


func _hide_in(from: Node, ids: Array) -> void:
	if not is_instance_valid(from):
		return
	var views: Dictionary = from.get("views")
	for id: int in ids:
		var n: Node3D = views.get(id)
		if n != null and n.visible:
			n.visible = false
			if n not in _away:
				_away.append(n)
