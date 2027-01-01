extends TestCase
## The package for the browser holds what the game reaches and no more (deploy/export_presets.cfg).

const Reached: GDScript = preload("res://tests/game/reached.gd")
const TOWN: String = "res://art/export/town"


func test_package() -> void:
	var c: ConfigFile = ConfigFile.new()
	same(c.load("res://deploy/export_presets.cfg"), OK, "the export settings are there")
	var left: Array = Array(String(c.get_value("preset.0", "exclude_filter")).split(",", false))
	var starts: Array[String] = ["res://game/main.tscn", "res://game/world.gd", TOWN + "/tex/clouds.png"]
	for f: String in Reached.under("res://game/town", ["gd"]) + Reached.under("res://game/ui", ["gd"]) + Reached.under("res://game/player", ["gd"]):
		if f.get_file() not in ["art_check.gd", "bench.gd"]:
			starts.append(f)
	var book: Dictionary = Town.models()
	for m: String in book:
		starts.append(TOWN + "/" + String(book[m].file))
	var need: Dictionary = Reached.from(starts)
	var spare: Array[String] = []
	for f: String in Reached.under(TOWN, ["tres", "png", "jpg", "exr", "glb", "webp"]):
		var out: bool = left.any(func(p: String) -> bool: return f.trim_prefix("res://").match(p))
		check(not (need.has(f) and out), "the game uses it: %s" % f)
		check(need.has(f) or out, "nothing uses it: %s" % f)
		if not need.has(f):
			spare.append(f.trim_prefix("res://"))
	for p: String in ["shots/x.png", "tests/x.gd", "tools/x.gd", "game/town/bench.gd", "game/town/bench.tscn", "game/town/art_check.gd", "game/town/art_check.tscn"]:
		check(left.any(func(e: String) -> bool: return p.match(e)), "not for the player: %s" % p)
	if not failures.is_empty():
		print("cost: unused %d: %s" % [spare.size(), ",".join(spare)])
