class_name FloorPlan extends RefCounted
## Where a person can stand inside one building, in squares of 10 cm, from data/floors.json.
## The file is made from the building's model by tools/floors.sh. Coordinates are the world's.

var _grid: AStarGrid2D = AStarGrid2D.new()
var _cell: float


## `rows` holds, for each line of squares, how many are free, then blocked, then free, and so on.
func _init(first: Array, rows: Array, cell: float) -> void:
	_cell = cell
	var wide: int = 0
	for n: float in rows[0]:
		wide += int(n)
	_grid.region = Rect2i(int(first[0]), int(first[1]), wide, rows.size())
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.jumping_enabled = true
	_grid.update()
	for j: int in rows.size():
		var i: int = 0
		var stop: bool = false
		for n: float in rows[j]:
			if stop:
				_grid.fill_solid_region(Rect2i(int(first[0]) + i, int(first[1]) + j, int(n), 1))
			i += int(n)
			stop = not stop


func can_stand(pos: Vector3) -> bool:
	return not _grid.is_point_solid(_square(pos))


func beside(pos: Vector3) -> Vector3:
	return _spot(_beside(_square(pos)))


## The way round walls and furniture. Something solid, such as a bed, is reached from beside it.
func route(from: Vector3, to: Vector3) -> Array[Vector3]:
	var a: Vector2i = _beside(_square(from))
	var b: Vector2i = _beside(_square(to))
	var out: Array[Vector3] = []
	if a != _square(from):
		out.append(_spot(a))
	var way: Array[Vector2i] = _grid.get_id_path(a, b)
	# Keep only the corners that are needed.
	var at: int = 0
	while at < way.size() - 1:
		var next: int = way.size() - 1
		while next > at + 1 and not _sees(way[at], way[next]):
			next -= 1
		out.append(_spot(way[next]))
		at = next
	if b == _square(to) and not out.is_empty():
		out.pop_back()
	out.append(to)
	return out


func _square(pos: Vector3) -> Vector2i:
	var r: Rect2i = _grid.region
	return Vector2i((Vector2(pos.x, pos.z) / _cell).round()).clamp(r.position, r.end - Vector2i.ONE)


func _spot(s: Vector2i) -> Vector3:
	return Vector3(s.x * _cell, 0.0, s.y * _cell)


## The nearest free square.
func _beside(s: Vector2i) -> Vector2i:
	for ring: int in 30:
		var best: Vector2i = s
		var least: float = INF
		for i: int in range(-ring, ring + 1):
			for j: int in range(-ring, ring + 1):
				var n: Vector2i = s + Vector2i(i, j)
				if maxi(absi(i), absi(j)) == ring and _grid.is_in_boundsv(n) and not _grid.is_point_solid(n) and Vector2(i, j).length() < least:
					least = Vector2(i, j).length()
					best = n
		if least < INF:
			return best
	return s


## Whether a straight walk from square to square touches nothing.
func _sees(a: Vector2i, b: Vector2i) -> bool:
	var steps: int = ceili(Vector2(b - a).length() * 4.0)
	for i: int in steps + 1:
		if _grid.is_point_solid(Vector2i(Vector2(a).lerp(Vector2(b), float(i) / steps).round())):
			return false
	return true
