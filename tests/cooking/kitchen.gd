class_name TestKitchen extends RefCounted
## Short recipes for the cooking tests. Steps are run in order:
##   ["add", vessel, {kind: grams}] ["heat", vessel, 0-3] ["wait", minutes] ["stir", vessel]
##   ["cut", vessel, times] ["crack", vessel] ["flat", vessel] ["pour", from, to] ["fry", vessel, minutes] stirring now and then

const IDS: Array[String] = ["board", "bowl", "pot", "pan", "steam", "plate"]

var vs: Dictionary = {}


func _init(steps: Array = []) -> void:
	for id: String in IDS:
		vs[id] = KitchenRules.vessel(id)
	for s: Array in steps:
		do(s)


func do(s: Array) -> void:
	match s[0]:
		"add":
			for k: String in s[2]:
				KitchenRules.add(vs[s[1]], k, float(s[2][k]))
		"heat": vs[s[1]].heat = s[2]
		"wait": wait(s[1])
		"stir": KitchenRules.stir(vs[s[1]])
		"cut":
			for n: int in s[2]:
				KitchenRules.cut(vs[s[1]])
		"crack": KitchenRules.crack(vs[s[1]])
		"flat": KitchenRules.flatten(vs[s[1]])
		"pour": KitchenRules.pour(vs[s[1]], vs[s[2]])
		"fry":
			for n: int in ceili(s[2] / 0.5):
				wait(0.5)
				KitchenRules.stir(vs[s[1]])


func wait(minutes: float) -> void:
	for id: String in vs:
		if not KitchenRules.still(vs[id]):
			KitchenRules.advance(vs[id], minutes)


func judge(id: String) -> Dictionary:
	return FoodJudge.judge(vs[id])
