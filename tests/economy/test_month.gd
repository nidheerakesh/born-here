extends TestCase
## Thirty days of ordinary life, with the test driver in place of NPC minds.

const Kit: GDScript = preload("res://tests/economy/kit.gd")
const Driver: GDScript = preload("res://tests/economy/driver.gd")

const DAYS: int = 30


func test_thirty_days_stay_stable() -> void:
	_month(true, 700)


## Three farm hands must be enough, and saving hard must not break anything.
func test_thirty_days_with_an_idle_player_and_careful_people() -> void:
	_month(false, 100000)


func _month(player_works: bool, savings: int) -> void:
	var sim: Sim = Kit.town(5)
	var driver: Driver = Driver.new()
	driver.player_works = player_works
	driver.savings = savings
	var lost: Array[Dictionary] = Kit.listen(sim, ["lost_job"])
	var unpaid: Array[Dictionary] = Kit.listen(sim, ["unpaid"])
	var prices: RefCounted = sim.system(&"economy").shops.prices
	var empty_for: Dictionary = {}
	var highest: float = 0.0
	var highest_kind: String = ""
	driver.run(sim, 330.0)
	for day: int in DAYS:
		for shop: String in ["shop:market", "shop:tea_stall"]:
			var have: Dictionary = {}
			for s: Dictionary in sim.system(&"economy").call("stock", sim, shop):
				have[s.kind] = true
			var goods: Dictionary = Data.dict("shops").stores[shop].goods
			for kind: String in goods:
				if goods[kind].get("pantry", false):
					continue
				var k: String = shop + "/" + kind
				empty_for[k] = 0 if have.has(kind) else int(empty_for.get(k, 0)) + 1
				check(int(empty_for[k]) < 3, "%s is empty at noon for a third day, day %d" % [k, day])
				if prices.level_of(shop, kind) > highest:
					highest = prices.level_of(shop, kind)
					highest_kind = k
		same(Kit.money_total(sim), 0, "accounts on day %d" % day)
		if day % 10 == 9 or day == 0:
			_print(sim, day)
		driver.run(sim, 1440.0)
	print("        highest price level x%.2f (%s), things %d, unpaid %d" % [highest, highest_kind, sim.items.size(), unpaid.size()])
	check(highest < 1.5, "no runaway price: x%.2f for %s" % [highest, highest_kind])
	same(lost.map(func(e: Dictionary) -> int: return e.actor), [], "everyone kept their job")
	var poor: int = 0
	var food: float = 0.0
	for p: Person in sim.living():
		poor += 1 if p.money < 100 else 0
		check(p.money < 4000, "%s has %d coins" % [p.name, p.money])
		# Rosa, and a player who does not work, earn nothing. The driver does not share food.
		if p.id > 2:
			check(int(driver.full_days.get(p.id, 0)) >= DAYS * 0.85, "%s ate well on %d days" % [p.name, driver.full_days.get(p.id, 0)])
			food += float(driver.spent_on_food.get(p.id, 0)) / DAYS / 9.0
	print("        a day of food costs about %.0f coins, kitchen things %d coins a home" % [food, driver.spent_on_tools / 5])
	check(poor <= 2, "%d people are broke" % poor)
	for key: String in ["shop:market", "shop:tea_stall", "org:farm", "org:clinic"]:
		check(sim.balance(key) > 500, "%s has %d coins" % [key, sim.balance(key)])
	check(sim.items.size() < 600, "the world does not fill up: %d things" % sim.items.size())


func _print(sim: Sim, day: int) -> void:
	var line: Array[String] = []
	for p: Person in sim.living():
		line.append("%s %d" % [p.name, p.money])
	for key: String in ["shop:market", "shop:tea_stall", "org:farm", "org:clinic"]:
		line.append("%s %d" % [key, sim.balance(key)])
	print("        day %d: %s" % [day, ", ".join(line)])
