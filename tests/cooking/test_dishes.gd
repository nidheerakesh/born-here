extends TestCase
## Dishes made with the newer ingredients, and food that goes wrong.


## [expected name, vessel, lowest taste, steps]
func _recipes() -> Array:
	var spice: Dictionary = {"salt": 4, "chilli": 1, "turmeric": 1, "coriander": 3, "garlic": 8, "ginger": 5}
	var onions: Array = [["add", "board", {"onion": 60, "tomato": 70}], ["cut", "board", 2], ["add", "pot", {"oil": 15}], ["heat", "pot", 2], ["wait", 1], ["pour", "board", "pot"], ["fry", "pot", 4]]
	var rice: Array = [["add", "pot", {"rice": 100, "water": 260, "salt": 2}], ["heat", "pot", 2], ["wait", 21], ["heat", "pot", 0]]
	return [
		["Lentil stew", "pot", 75, [["add", "pot", {"lentils": 100, "water": 450, "salt": 4, "turmeric": 1, "curry_leaves": 2}], ["heat", "pot", 2], ["wait", 30]]],
		["Lentil stew", "pot", 75, onions + [["add", "pot", {"lentils": 100, "water": 450, "salt": 5, "turmeric": 1, "green_chilli": 5}], ["wait", 30]]],
		["Undercooked lentil stew", "pot", 0, [["add", "pot", {"lentils": 100, "water": 450}], ["heat", "pot", 2], ["wait", 8]]],
		["Lentils soaking in water", "bowl", 0, [["add", "bowl", {"lentils": 100, "water": 450}]]],
		["Dry lentils", "bowl", 0, [["add", "bowl", {"lentils": 100}]]],
		["Sweet lentil pudding", "pot", 70, [["add", "pot", {"lentils": 80, "water": 400, "coconut": 40, "sugar": 50}], ["heat", "pot", 2], ["wait", 30]]],
		["Chicken curry", "pot", 80, onions + [["add", "pot", spice], ["add", "pot", {"chicken": 250, "water": 200}], ["wait", 25]]],
		["Chicken curry", "pot", 80, onions + [["add", "pot", spice], ["add", "pot", {"chicken": 250, "water": 200, "coconut": 40, "curry_leaves": 2}], ["wait", 25]]],
		["Undercooked chicken curry", "pot", 0, onions + [["add", "pot", spice], ["add", "pot", {"chicken": 250, "water": 200}], ["wait", 11]]],
		["Chicken fry", "pan", 80, [["add", "board", {"chicken": 200}], ["cut", "board", 2], ["add", "pan", {"oil": 20}], ["heat", "pan", 2], ["wait", 2], ["pour", "board", "pan"], ["add", "pan", {"salt": 2, "chilli": 1, "turmeric": 1, "curry_leaves": 2}], ["fry", "pan", 12]]],
		["Chicken soup", "pot", 70, [["add", "pot", {"chicken": 150, "water": 500, "salt": 4, "garlic": 5}], ["heat", "pot", 2], ["wait", 25]]],
		["Raw chicken", "plate", 0, [["add", "plate", {"chicken": 200}]]],
		["Water", "bowl", 0, [["add", "bowl", {"water": 200, "sugar": 3}]]],
		["Hot water", "pot", 0, [["add", "pot", {"water": 200, "sugar": 3}], ["heat", "pot", 2], ["wait", 4]]],
		["Spiced water", "bowl", 0, [["add", "bowl", {"water": 200, "turmeric": 1}]]],
		["Ginger milk", "pot", 60, [["add", "pot", {"milk": 200, "ginger": 5, "sugar": 8}], ["heat", "pot", 2], ["wait", 5]]],
		["Banana pudding", "pot", 70, [["add", "board", {"banana": 200}], ["cut", "board", 2], ["add", "pot", {"milk": 300, "sugar": 25, "coconut": 40}], ["pour", "board", "pot"], ["heat", "pot", 2], ["wait", 12]]],
		["Lentil stew with egg", "pot", 75, [["add", "pot", {"lentils": 100, "water": 450, "salt": 4, "turmeric": 1}], ["heat", "pot", 2], ["wait", 25], ["add", "bowl", {"egg": 100}], ["pour", "bowl", "pot"], ["wait", 7]]],
		["Sour lentil and vegetable stew", "pot", 80, onions + [["add", "board", {"potato": 100}], ["cut", "board", 2], ["pour", "board", "pot"], ["add", "pot", {"lentils": 80, "water": 550, "salt": 5, "turmeric": 1, "chilli": 2, "coriander": 5, "curry_leaves": 2}], ["wait", 30]]],
		["Peppery tomato broth", "pot", 75, [["add", "board", {"tomato": 140}], ["cut", "board", 2], ["add", "pot", {"water": 350, "salt": 3, "chilli": 1, "coriander": 2, "garlic": 6, "curry_leaves": 2}], ["pour", "board", "pot"], ["heat", "pot", 2], ["wait", 12]]],
		["Tomato soup", "pot", 60, [["add", "board", {"tomato": 140}], ["cut", "board", 2], ["add", "pot", {"water": 350, "salt": 3, "garlic": 4}], ["pour", "board", "pot"], ["heat", "pot", 2], ["wait", 12]]],
		["Ginger water", "pot", 0, [["add", "pot", {"ginger": 10, "water": 200}], ["heat", "pot", 2], ["wait", 5]]],
		["Tea", "pot", 70, [["add", "pot", {"water": 200}], ["heat", "pot", 2], ["wait", 4], ["add", "pot", {"tea": 3}], ["wait", 4]]],
		["Milk tea", "pot", 80, [["add", "pot", {"water": 150, "milk": 100, "tea": 4, "sugar": 10, "ginger": 5}], ["heat", "pot", 2], ["wait", 7]]],
		["Tea leaves in cold water", "bowl", 0, [["add", "bowl", {"water": 150, "tea": 4}]]],
		["Steamed coconut roll", "steam", 70, [["add", "bowl", {"flour": 100, "water": 45, "salt": 1}], ["stir", "bowl"], ["add", "bowl", {"coconut": 40}], ["cut", "bowl", 3], ["pour", "bowl", "steam"], ["heat", "steam", 2], ["wait", 18]]],
		["Steamed coconut roll", "steam", 70, [["add", "steam", {"rice": 100, "water": 60, "salt": 1, "coconut": 40}], ["heat", "steam", 2], ["wait", 35]]],
		["Coconut rice", "pot", 70, [["add", "pot", {"rice": 100, "water": 260, "salt": 2, "coconut": 40}], ["heat", "pot", 2], ["wait", 21]]],
		["Rice and lentil stew", "plate", 70, rice + [["pour", "pot", "plate"], ["add", "pot", {"lentils": 60, "water": 330, "salt": 2, "turmeric": 1}], ["heat", "pot", 2], ["wait", 30], ["pour", "pot", "plate"]]],
		["Egg curry", "pot", 80, onions + [["add", "pot", spice], ["add", "bowl", {"egg": 100}], ["pour", "bowl", "pot"], ["add", "pot", {"water": 200}], ["wait", 12]]],
		["Fish curry", "pot", 80, onions + [["add", "pot", spice], ["add", "pot", {"fish": 200, "water": 150, "coconut": 40, "curry_leaves": 2}], ["wait", 12]]],
		["Potato curry", "pot", 80, onions + [["add", "board", {"potato": 200}], ["cut", "board", 2], ["pour", "board", "pot"], ["add", "pot", spice], ["add", "pot", {"water": 200, "coconut": 40}], ["wait", 20]]],
		["Banana fry", "pan", 75, [["add", "board", {"banana": 100}], ["cut", "board", 2], ["add", "pan", {"oil": 15}], ["heat", "pan", 2], ["wait", 2], ["pour", "board", "pan"], ["wait", 4]]],
		["Banana fritters", "pan", 60, [["add", "bowl", {"flour": 80, "water": 100, "sugar": 10}], ["stir", "bowl"], ["add", "board", {"banana": 100}], ["cut", "board", 2], ["pour", "board", "bowl"], ["add", "pan", {"oil": 250}], ["heat", "pan", 2], ["wait", 4], ["pour", "bowl", "pan"], ["wait", 6]]],
		["Banana", "plate", 60, [["add", "plate", {"banana": 100}]]],
		["Coconut chutney", "bowl", 75, [["add", "bowl", {"coconut": 80, "green_chilli": 5, "ginger": 4, "salt": 1, "water": 30}], ["cut", "bowl", 3], ["stir", "bowl"]]],
	]


func test_newer_dishes_have_names_and_taste_right() -> void:
	for r: Array in _recipes():
		var j: Dictionary = TestKitchen.new(r[3]).judge(r[1])
		check(j.name == r[0] and j.taste >= r[2], "want %s at %d, got %s at %d. %s" % [r[0], r[2], j.name, j.taste, " ".join(j.why)])
		if r[2] >= 60:
			check(j.safe >= 95, "%s is safe %d" % [r[0], j.safe])
			check(j.gentle > 30 or j.read.deep, "%s is gentle %d" % [r[0], j.gentle])


func test_flavourings_never_change_the_name() -> void:
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/cooking/prototype.json")).slice(0, 22)
	for c: Dictionary in cases:
		for extra: Dictionary in [{"curry_leaves": 1.0}, {"turmeric": 1.0, "coriander": 2.0}, {"garlic": 3.0, "ginger": 3.0, "green_chilli": 2.0}]:
			var plain: TestKitchen = _prototype_dish(c, {})
			var more: TestKitchen = _prototype_dish(c, extra)
			same(more.judge(c.at).name, plain.judge(c.at).name, "%s with %s" % [c.want, extra.keys()])


## The recipe again with something thrown in along with the last thing added to the first vessel.
func _prototype_dish(c: Dictionary, extra: Dictionary) -> TestKitchen:
	var k: TestKitchen = TestKitchen.new()
	for n: int in c.ops.size():
		var op: Array = c.ops[n]
		match op[0]:
			"add":
				k.do(["add", op[1], {op[2]: op[3]}])
			"heat": k.do(["heat", op[1], int(op[2])])
			"stirt": k.do(["fry", op[2], op[1]])
			"cut": k.do(["cut", op[1], 1])
			_: k.do(op)
		if op[0] == "add" and (n + 1 == c.ops.size() or c.ops[n + 1][0] != "add"):
			k.do(["add", op[1], extra])
			extra = {}
	return k


func test_undercooked_chicken_is_the_worst() -> void:
	for minutes: float in [0.0, 4.0, 7.0]:
		var safe: Dictionary = {}
		for kind: String in ["chicken", "fish", "egg"]:
			var k: TestKitchen = TestKitchen.new([["add", "pan", {"oil": 10, kind: 150}]])
			k.vs.pan.items[0].cook = minutes / 10.0
			safe[kind] = k.judge("pan").safe
		check(safe.chicken < 50.0 and safe.chicken < safe.fish and safe.fish < safe.egg, "%d tenths cooked: %s" % [minutes, safe])
	var half: Dictionary = TestKitchen.new([["add", "pot", {"chicken": 250, "water": 300, "salt": 3}], ["heat", "pot", 2], ["wait", 12]]).judge("pot")
	check(half.safe < 50.0 and "ndercooked" in half.name, "%s is safe %d" % [half.name, half.safe])


func test_burnt_food_is_burnt() -> void:
	for kind: String in Ingredients.kinds:
		var d: Dictionary = Ingredients.kinds[kind]
		if d.has("liq") or not d.has("br"):
			continue
		var j: Dictionary = TestKitchen.new([["add", "pan", {"oil": 15, kind: 100}], ["heat", "pan", 3], ["wait", 45]]).judge("pan")
		check("harcoal" in j.name or "urnt" in j.name or kind in ["sugar", "chilli", "turmeric", "coriander"], "%s after 45 minutes: %s" % [kind, j.name])
		check(j.taste <= 30.0 and j.safe <= 82.0, "%s taste %d safe %d" % [kind, j.taste, j.safe])


func test_too_much_spice_spoils_it() -> void:
	var some: Dictionary = TestKitchen.new([["add", "pot", {"lentils": 100, "water": 450, "salt": 4, "turmeric": 1}], ["heat", "pot", 2], ["wait", 30]]).judge("pot")
	var lots: Dictionary = TestKitchen.new([["add", "pot", {"lentils": 100, "water": 450, "salt": 4, "turmeric": 25}], ["heat", "pot", 2], ["wait", 30]]).judge("pot")
	check("Too much turmeric." in lots.why, "says so: %s" % [lots.why])
	var leaves: Dictionary = TestKitchen.new([["add", "bowl", {"lentils": 50, "curry_leaves": 10}]]).judge("bowl")
	check("Too many curry leaves." in leaves.why, "leaves are counted: %s" % [leaves.why])
	check("It tastes flat." in leaves.why, "says what is true, not what to do")
	check(lots.taste < some.taste - 10.0 and lots.name == some.name, "%s %d, then %s %d" % [some.name, some.taste, lots.name, lots.taste])


func test_moving_a_share_moves_the_same_share_of_everything() -> void:
	var k: TestKitchen = TestKitchen.new([["add", "pot", {"rice": 100, "water": 500, "onion": 50, "milk": 100, "oil": 10, "salt": 3}], ["heat", "pot", 2], ["wait", 12]])
	var pot: Dictionary = k.vs.pot
	var whole: Dictionary = pot.duplicate(true)
	KitchenRules.pour(pot, k.vs.bowl, 0.3)
	for q: String in ["water", "milk", "oil"]:
		close(k.vs.bowl[q], whole[q] * 0.3, 0.000001, q)
		close(pot[q], whole[q] * 0.7, 0.000001, q + " left")
	for n: int in whole.items.size():
		close(k.vs.bowl.items[n].g, whole.items[n].g * 0.3, 0.000001, whole.items[n].k)
		same(k.vs.bowl.items[n].cook, whole.items[n].cook, "as cooked")
	same(k.judge("bowl").name, k.judge("pot").name, "the same dish")
	close(k.vs.bowl.T, whole.T, 0.01, "as hot")


func test_a_dish_keeps_its_name_to_the_last_spoon() -> void:
	for r: Array in _recipes():
		var k: TestKitchen = TestKitchen.new(r[3])
		var first: Dictionary = k.judge(r[1])
		for n: int in 6:
			KitchenRules.pour(k.vs[r[1]], k.vs.plate if r[1] != "plate" else k.vs.bowl, 0.1)
			KitchenRules.remove(k.vs[r[1]], 0.4)
			var j: Dictionary = k.judge(r[1])
			check(j.is_empty() or (j.name == first.name and j.taste == first.taste), "%s became %s" % [first.name, j.get("name", "")])


func test_lots_have_their_own_ids_after_everything() -> void:
	var k: TestKitchen = TestKitchen.new([["add", "board", {"onion": 60, "tomato": 60}], ["cut", "board", 1], ["add", "pan", {"onion": 60, "fish": 60}]])
	var map: Dictionary = KitchenRules.pour(k.vs.board, k.vs.pan, 0.5)
	KitchenRules.pour(k.vs.pan, k.vs.bowl, 0.5)
	same(map.size(), 2, "both lots moved")
	for id: String in k.vs:
		var ids: Dictionary = {}
		for i: Dictionary in k.vs[id].items:
			ids[i.id] = true
		same(ids.size(), k.vs[id].items.size(), id + " ids are all different")


func test_long_and_short_steps_cook_the_same() -> void:
	var a: Dictionary = KitchenRules.vessel("pot")
	KitchenRules.add(a, "lentils", 100.0)
	KitchenRules.add(a, "water", 400.0)
	a.heat = 2
	var b: Dictionary = a.duplicate(true)
	for n: int in 300:
		KitchenRules.advance(a, 0.1)
	for n: int in 30:
		KitchenRules.advance(b, 1.0)
	same(a, b, "30 minutes")
