class_name TownDoors extends Node3D
## Doors swing open for whoever is near and close behind them.

## {node, rest: how it hangs when shut, at: middle of the opening, side, place, open: 0-1, kept: held open by hand}
var all: Array[Dictionary] = []


func build(town: Town) -> void:
	for id: String in town.buildings:
		for n: Node3D in town.buildings[id].find_children("*door*", "MeshInstance3D", true, false):
			if n.name.contains("wardrobe") or n.name.contains("glass") or n.get_parent() != town.buildings[id]:
				continue
			_add(n, id)
		for n: Node3D in town.buildings[id].find_children("gate*", "MeshInstance3D", true, false):
			_add(n, id)


func _add(n: MeshInstance3D, place: String) -> void:
	var middle: Vector3 = n.global_transform * n.get_aabb().get_center()
	middle.y = 0.0
	var out: float = signf((n.get_aabb().get_center()).x)
	all.append({"node": n, "rest": n.rotation.y, "at": middle, "side": -1.0 if out < 0.0 else 1.0, "place": place, "main": n.name == "door", "open": 0.0, "kept": false})


## Every door shut, for another life.
func renew() -> void:
	for row: Dictionary in all:
		row.kept = false
		row.open = 0.0
		(row.node as Node3D).rotation.y = float(row.rest)


func _process(delta: float) -> void:
	var d: Dictionary = Data.dict("play").doors
	var near: float = float(d.near_m)
	for row: Dictionary in all:
		var want: float = 1.0 if row.kept else 0.0
		if want == 0.0:
			for p: Person in World.sim.people.values():
				if p.alive and p.is_awake() and absf(p.pos.x - row.at.x) < near and absf(p.pos.z - row.at.z) < near:
					want = 1.0
					break
		if is_equal_approx(row.open, want):
			continue
		row.open = move_toward(row.open, want, delta * float(d.speed) * 0.4)
		(row.node as Node3D).rotation.y = float(row.rest) + deg_to_rad(float(d.open_deg)) * float(row.side) * smoothstep(0.0, 1.0, float(row.open))


## The main door of a place, or {}.
func main_of(place: String) -> Dictionary:
	for row: Dictionary in all:
		if row.main and row.place == place:
			return row
	return {}
