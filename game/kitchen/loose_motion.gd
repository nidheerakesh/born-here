class_name LooseMotion extends RefCounted
## Rice, lentils, crumbs and scrambled egg: too many for real bodies. Each falls to its own spot on the bed of
## food and lies still there, so a pot of rice costs nothing until somebody touches it.

const FALL: float = 7.5

static var _k: Dictionary = Data.dict("kitchen")


## Gives every small piece a spot of its own. Call when the pieces or the heights changed.
static func settle(f: FoodPieces) -> void:
	var some: Array[FoodPieces.Piece] = _small(f)
	var n: int = some.size()
	if n == 0:
		return
	var bed: float = f.mix.bed
	var top: float = maxf(bed, float(f.mix.level)) if f.mix.level > 0.0 else bed
	for i: int in n:
		var p: FoodPieces.Piece = some[i]
		var curd: bool = p.form == "curd"
		var crumb: bool = not curd and _k.loose[p.kind].shape == "crumb"
		var r: float = f.shape.low_r if bed < 0.004 and top < 0.004 else f.shape.radius(top if crumb else bed)
		var few: float = clampf(0.25 + n / 60.0, 0.3, 1.0) if bed < 0.004 else 1.0
		var wide: float = (r * 0.95 - 0.004) * few * (0.86 if curd else 1.0)
		var far: float = p.disc.length()
		var y: float = f.shape.floor_y + 0.0015
		if curd:
			y += 0.006 + 0.011 * (i % maxi(1, n / 14)) + top
		elif crumb and f.mix.level > 0.004:
			y += float(f.mix.level) + 0.0004
		elif bed > 0.004:
			y += bed + float(_k.bed.dome_m) * (1.0 - far * far) - 0.0005 + 0.0014 * (i % 3)
		else:
			y += 0.0018 * (i % 3)
		var goal: Vector3 = Vector3(p.disc.x * wide, y, p.disc.y * wide)
		if f.shape.flat:
			goal.x *= 1.15
		if p.goal == Vector3.INF or absf(p.goal.y - goal.y) > 0.0006 or p.goal.distance_to(goal) > 0.002:
			var first: bool = p.goal == Vector3.INF
			p.goal = goal
			p.awake = true
			if first and p.at.y < goal.y:
				p.at.y = goal.y + 0.0 if p.speed == Vector3.ZERO else goal.y + 0.02
			if first:
				p.at.y += p.q * 0.03
				p.turn = Quaternion(Vector3.UP, p.q * 40.0) * Quaternion(Vector3.RIGHT, (fposmod(p.q * 7.3, 1.0) - 0.5) * 0.9)


## Moves those still on their way. Returns how many moved.
static func step(f: FoodPieces, delta: float) -> int:
	var moved: int = 0
	var pull: float = FALL * delta
	var slide: float = 1.0 - exp(-9.0 * delta)
	for p: FoodPieces.Piece in f.pieces:
		if not p.awake or p.goal == Vector3.INF or p.held or p.body.is_valid():
			continue
		moved += 1
		var at: Vector3 = p.at
		if at.y > p.goal.y:
			p.speed.y -= pull
			at.y = maxf(at.y + p.speed.y * delta, p.goal.y)
			slide = 1.0 - exp(-5.0 * delta)
		else:
			at.y = lerpf(at.y, p.goal.y, slide)
			p.speed.y = 0.0
		at.x += (p.goal.x - at.x) * slide
		at.z += (p.goal.z - at.z) * slide
		if at.distance_squared_to(p.goal) < 0.0000003:
			at = p.goal
			p.awake = false
			p.speed = Vector3.ZERO
		p.at = at
	return moved


## The spoon drags what is near it round the vessel.
static func push(f: FoodPieces, at: Vector3, speed: Vector3, wide: float, delta: float) -> void:
	var r: float = maxf(Vector2(at.x, at.z).length(), 0.02)
	var turn: float = clampf((at.z * speed.x - at.x * speed.z) / (r * r) * delta, -0.5, 0.5)
	for p: FoodPieces.Piece in f.pieces:
		if p.goal == Vector3.INF or p.body.is_valid():
			continue
		var off: float = Vector2(p.at.x - at.x, p.at.z - at.z).length()
		if off < wide * 2.0:
			var by: float = turn * (1.0 - off / (wide * 2.0)) * (0.6 + 0.7 * p.q)
			p.goal = p.goal.rotated(Vector3.UP, by)
			p.disc = p.disc.rotated(-by)
			p.at.y += 0.004 * p.q
			p.turn = p.turn * Quaternion(Vector3.UP, turn * 3.0)
			p.awake = true


static func _small(f: FoodPieces) -> Array[FoodPieces.Piece]:
	return f.pieces.filter(func(p: FoodPieces.Piece) -> bool: return p.form in ["loose", "curd"])
