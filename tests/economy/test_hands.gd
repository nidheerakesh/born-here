extends TestCase
## Taking, putting and giving, with every way it can fail.

const Kit: GDScript = preload("res://tests/economy/kit.gd")

const SHELF: Vector3 = Vector3(-39, 0, -17.5)


func test_take_and_put_part_of_a_stack() -> void:
	var sim: Sim = Kit.town()
	Kit.stand(sim, 1, SHELF)
	var rice: Item = Kit.find(sim, "rice", "p:2")
	var r: Dictionary = sim.submit(1, &"take", {"item": rice.id, "amount": 60})
	check(r.ok, "takes some rice: " + r.why)
	close(rice.amount, 90.0, 0.001, "the rest stays")
	close(sim.item(r.data.item).amount, 60.0, 0.001, "in the hand")
	same(sim.carried(1, "hands").size(), 1, "one thing in hand")
	r = sim.submit(1, &"put", {"item": r.data.item, "amount": 20, "into": rice.where.id})
	same(r.data.item, rice.id, "joins the stack it came from")
	close(rice.amount, 110.0, 0.001, "back on the shelf")
	r = sim.submit(1, &"put", {"item": sim.carried(1)[0].id, "pos": SHELF + Vector3(1, 0.9, 0)})
	check(r.ok, "puts the rest down")
	close((sim.item(r.data.item).where.pos as Vector3).y, 0.9, 0.001, "on something, not on the floor")


func test_eggs_move_whole() -> void:
	var sim: Sim = Kit.town()
	var eggs: Item = Kit.give_new(sim, 1, "egg", 300.0)
	var r: Dictionary = sim.submit(1, &"take", {"item": eggs.id, "amount": 70})
	close(sim.item(r.data.item).amount, 50.0, 0.001, "one egg, not one and a half")


func test_take_fails() -> void:
	var sim: Sim = Kit.town()
	Kit.stand(sim, 1, SHELF)
	var rice: Item = Kit.find(sim, "rice", "p:2")
	same(sim.submit(1, &"take", {"item": 99999}).why, "no_such_item", "nothing there")
	same(sim.submit(1, &"take", {"item": rice.where.id}).why, "fixed", "the shelf")
	same(sim.submit(1, &"take", {"item": rice.id, "amount": -5}).why, "bad_args", "less than nothing")
	same(sim.submit(1, &"take", {"item": rice.id, "slot": "ear"}).why, "bad_args", "no such slot")
	same(sim.submit(1, &"take", {"item": Kit.find(sim, "rice", "shop:market").id}).why, "too_far", "across town")
	same(sim.submit(1, &"take", {"item": Kit.give_new(sim, 2, "rice", 10.0).id}).why, "too_far", "in someone's bag")
	var sack: Item = sim.make_item("rice", 30000.0, Sim.at_place("home", SHELF))
	same(sim.submit(1, &"take", {"item": sack.id}).why, "too_heavy", "a sack of rice")
	check(sim.submit(1, &"take", {"item": sack.id, "amount": 5000, "slot": "bag"}).ok, "part of it")
	same(sim.submit(1, &"take", {"item": sack.id, "amount": 5000, "slot": "bag"}).why, "too_heavy", "the bag has a limit")
	check(sim.submit(1, &"take", {"item": Kit.find(sim, "pot", "p:2").id}).ok, "a pot takes both hands")
	same(sim.submit(1, &"take", {"item": rice.id}).why, "hands_full", "no hand left")
	check(sim.submit(1, &"take", {"item": rice.id, "slot": "bag"}).ok, "the bag still has room")


func test_put_fails() -> void:
	var sim: Sim = Kit.town()
	Kit.stand(sim, 1, SHELF)
	var rice: Item = Kit.give_new(sim, 1, "rice", 7000.0)
	var shelf: Item = sim.item(Kit.find(sim, "rice", "p:2").where.id)
	same(sim.submit(1, &"put", {"item": Kit.find(sim, "rice", "p:2").id}).why, "not_carrying", "still on the shelf")
	same(sim.submit(1, &"put", {"item": rice.id, "pos": SHELF + Vector3(5, 0, 0)}).why, "too_far", "across the room")
	same(sim.submit(1, &"put", {"item": rice.id, "place": "market"}).why, "too_far", "another place")
	same(sim.submit(1, &"put", {"item": rice.id, "into": Kit.find(sim, "rice", "shop:market").where.id}).why, "too_far", "the market stall")
	same(sim.submit(1, &"put", {"item": rice.id, "into": Kit.find(sim, "pot", "p:2").id}).why, "cannot", "cooking puts food in pots")
	sim.make_item("rice", 50000.0, Sim.in_item(shelf), "p:2")
	same(sim.submit(1, &"put", {"item": rice.id, "into": shelf.id}).why, "full", "a full shelf")
	close(rice.amount, 7000.0, 0.0, "nothing changed")


func test_a_basket_counts_what_is_in_it() -> void:
	var sim: Sim = Kit.town()
	var p: Person = Kit.stand(sim, 1, SHELF)
	var basket: Item = sim.make_item("basket", 1.0, Sim.in_hands(p), p.key())
	var rice: Item = Kit.give_new(sim, 1, "rice", 6000.0)
	check(sim.submit(1, &"put", {"item": rice.id, "into": basket.id}).ok, "rice into the basket")
	close(sim.system(&"economy").call("weight_of", sim, basket), 6500.0, 0.001, "basket and rice")
	var more: Item = Kit.give_new(sim, 1, "rice", 3000.0)
	same(sim.submit(1, &"put", {"item": more.id, "into": basket.id}).why, "full", "a small basket")
	same(sim.submit(1, &"put", {"item": basket.id, "into": basket.id}).why, "cannot", "not into itself")
	sim.make_item("lentils", 5000.0, Sim.at_place("home", SHELF))
	same(sim.submit(1, &"take", {"item": sim.lying_in("home")[-1].id}).why, "too_heavy", "hands already hold 6.5 kg")
	check(sim.submit(1, &"put", {"item": basket.id}).ok, "the basket goes down with the rice in it")
	same(sim.item_place(rice), "home", "rice is where the basket is")


func test_a_full_pot_is_carried_in_the_hands() -> void:
	var sim: Sim = Kit.town()
	Kit.stand(sim, 1, SHELF)
	var pot: Item = Kit.find(sim, "pot", "p:2")
	pot.state["vessel"] = {"id": "pot", "items": [{"k": "rice", "g": 100.0, "hyd": 2.0}], "water": 200.0, "milk": 0.0, "oil": 10.0, "T": 95.0}
	close(sim.system(&"economy").call("weight_of", sim, pot), 900.0 + 300.0 + 210.0, 0.001, "pot, rice, water and oil")
	var r: Dictionary = sim.submit(1, &"take", {"item": pot.id, "slot": "bag"})
	same(r.data.get("slot"), "hands", "not in the bag")
	pot.state.vessel.water = 9000.0
	check(sim.submit(1, &"put", {"item": pot.id}).ok, "down again")
	same(sim.submit(1, &"take", {"item": pot.id}).why, "too_heavy", "too full to lift")


func test_give() -> void:
	var sim: Sim = Kit.town()
	var a: Person = Kit.stand(sim, 1, SHELF)
	var b: Person = Kit.stand(sim, 5, SHELF + Vector3(1, 0, 0))
	var rice: Item = Kit.give_new(sim, 1, "rice", 500.0)
	var r: Dictionary = sim.submit(1, &"give", {"item": rice.id, "to": 5, "amount": 200})
	check(r.ok, "hands some over")
	same(sim.item(r.data.item).owner, "p:5", "it is his now")
	same(rice.owner, "p:1", "the rest is not")
	same(sim.submit(1, &"give", {"item": rice.id, "to": 77}).why, "no_such_person", "nobody")
	same(sim.submit(1, &"give", {"item": rice.id, "to": 1}).why, "cannot", "to oneself")
	same(sim.submit(1, &"give", {"item": rice.id, "to": 3}).why, "too_far", "not here")
	same(sim.submit(5, &"give", {"item": rice.id, "to": 1}).why, "not_carrying", "not his to hand over")
	Kit.give_new(sim, 5, "lentils", 9700.0, "hands")
	Kit.give_new(sim, 5, "flour", 7900.0)
	same(sim.submit(1, &"give", {"item": rice.id, "to": 5}).why, "too_heavy", "he carries too much")
	b.activity = {"verb": "sleep", "since": 0.0}
	same(sim.submit(1, &"give", {"item": rice.id, "to": 5, "amount": 10}).why, "asleep", "cannot take it in his sleep")
	check(sim.submit(1, &"put", {"item": rice.id, "pos": b.pos}).ok, "but it can be left beside him")
	check(sim.can_reach(b, rice), "in reach when he wakes")
	same(a.money, 140, "nobody paid")


func test_theft_and_who_saw_it() -> void:
	var sim: Sim = Kit.town()
	var heard: Array[Dictionary] = Kit.listen(sim, ["theft"])
	Kit.stand(sim, 1, SHELF)
	check(sim.submit(1, &"take", {"item": Kit.find(sim, "bowl", "p:2").id}).ok, "Rosa's bowl")
	same(heard.size(), 0, "a family shares its things")
	Kit.stand(sim, 1, Vector3(7, 0, 17))
	Kit.stand(sim, 3, Vector3(14, 0, 14))
	Kit.stand(sim, 5, Vector3(10, 0, 14)).activity = {"verb": "sleep"}
	Kit.stand(sim, 6, Vector3(4, 0, -14))
	var onion: Item = Kit.find(sim, "onion", "shop:market")
	var r: Dictionary = sim.submit(1, &"take", {"item": onion.id, "amount": 60, "slot": "bag"})
	check(r.ok, "nothing stops the hand")
	same(heard.size(), 1, "one theft")
	same(heard[0].data.seen_by, [3] as Array[int], "only the one who was there and awake")
	same(heard[0].data.owner, "shop:market", "whose it was")
	same(sim.item(r.data.item).owner, "shop:market", "still not hers")
	same(sim.submit(1, &"sell", {"item": r.data.item, "shop": "shop:market"}).why, "not_yours", "cannot sell it")
	Kit.stand(sim, 6, sim.person(1).pos)
	var given: Dictionary = sim.submit(1, &"give", {"item": r.data.item, "to": 6})
	same(sim.item(given.data.item).owner, "shop:market", "giving it away does not clean it")
	Kit.stand(sim, 3, Vector3(4, 0, -14))
	sim.submit(6, &"put", {"item": given.data.item})
	sim.submit(1, &"take", {"item": given.data.item})
	check(6 in heard[-1].data.seen_by, "a friend sees it too")


func test_an_unseen_theft_has_no_witness() -> void:
	var sim: Sim = Kit.town()
	var heard: Array[Dictionary] = Kit.listen(sim, ["theft"])
	Kit.stand(sim, 9, Vector3(7, 0, 17))
	check(sim.submit(9, &"take", {"item": Kit.find(sim, "egg", "p:10").id}).why == "too_far", "cannot reach another house")
	sim.submit(9, &"take", {"item": Kit.find(sim, "onion", "shop:market").id, "amount": 60})
	same(heard[0].data.seen_by, [] as Array[int], "an empty market at night, and anyone can steal, not only the player")


func test_the_dead_let_go() -> void:
	var sim: Sim = Kit.town()
	var p: Person = Kit.stand(sim, 1, SHELF)
	var rice: Item = Kit.give_new(sim, 1, "rice", 500.0)
	p.alive = false
	sim.emit_event(&"died", 1, {"cause": "test"})
	check(sim.can_reach(Kit.stand(sim, 2, SHELF), rice), "the family can pick it up")


func test_giving_a_basket_gives_what_is_in_it() -> void:
	var sim: Sim = Kit.town()
	var a: Person = Kit.stand(sim, 1, SHELF)
	Kit.stand(sim, 5, SHELF)
	var basket: Item = Kit.give_new(sim, 1, "basket", 1.0, "hands")
	var inner: Item = sim.make_item("basket", 1.0, Sim.in_item(basket), a.key())
	var rice: Item = sim.make_item("rice", 500.0, Sim.in_item(inner), "p:2")
	var stolen: Item = sim.make_item("egg", 100.0, Sim.in_item(inner), "shop:market")
	check(sim.submit(1, &"give", {"item": basket.id, "to": 5}).ok, "a basket of food")
	same([basket.owner, inner.owner, rice.owner], ["p:5", "p:5", "p:5"], "all of it is his, also what was Rosa's")
	same(stolen.owner, "shop:market", "but stolen eggs stay stolen")


func test_a_basket_hides_no_theft() -> void:
	var sim: Sim = Kit.town()
	var heard: Array[Dictionary] = Kit.listen(sim, ["theft"])
	Kit.stand(sim, 1, SHELF)
	var basket: Item = sim.make_item("basket", 1.0, Sim.at_place("home", SHELF))
	var rice: Item = sim.make_item("rice", 500.0, Sim.in_item(basket), "p:5")
	sim.submit(1, &"take", {"item": basket.id})
	same(heard.size(), 1, "his rice went with it")
	same([heard[0].data.item, heard[0].data.owner], [rice.id, "p:5"], "and that is what was stolen")


func test_staff_cannot_carry_off_the_goods() -> void:
	var sim: Sim = Kit.town()
	var heard: Array[Dictionary] = Kit.listen(sim, ["theft"])
	Kit.to_hour(sim, 9.0)
	Kit.at_work(sim, 3)
	Kit.stand(sim, 3, Vector3(20, 0, 17))
	for kind: String in ["pan", "knife", "basket"]:
		check(sim.submit(3, &"take", {"item": Kit.find(sim, kind, "shop:market").id, "slot": "bag"}).ok, "takes a " + kind)
	same(heard.map(func(e: Dictionary) -> String: return e.data.kind), ["pan", "knife", "basket"], "each is a theft")


func test_tools_of_the_place_are_stolen_at_the_door() -> void:
	var sim: Sim = Kit.town()
	var heard: Array[Dictionary] = Kit.listen(sim, ["theft"])
	Kit.at_work(sim, 6)
	Kit.stand(sim, 6, Vector3(33.5, 0, 13))
	Kit.stand(sim, 1, Vector3(36, 0, 11))
	var pan: Item = Kit.find(sim, "pan", "shop:tea_stall")
	var pot: Item = Kit.find(sim, "pot", "shop:tea_stall")
	check(sim.submit(6, &"take", {"item": pan.id}).ok, "the cook uses the pan")
	check(sim.submit(6, &"put", {"item": pan.id}).ok, "and puts it down")
	sim.submit(6, &"take", {"item": pot.id})
	same(heard.size(), 0, "nothing wrong with that")
	sim.submit(6, &"move_to", {"place": "house_2"})
	sim.step(5.0)
	same(heard.size(), 1, "walking home with the pot is another matter")
	same([heard[0].data.item, heard[0].data.seen_by], [pot.id, [1]], "and someone inside saw it")
	sim.step(60.0)
	same(heard.size(), 1, "once")


func test_soup_stays_out_of_bags() -> void:
	var sim: Sim = Kit.town()
	Kit.stand(sim, 1, SHELF)
	var in_bag: Item = Kit.give_new(sim, 1, "basket", 1.0)
	var bowl: Item = Kit.give_new(sim, 1, "bowl", 1.0, "hands")
	bowl.state["vessel"] = {"id": "bowl", "items": [], "water": 200.0, "oil": 0.0}
	same(sim.submit(1, &"put", {"item": bowl.id, "into": in_bag.id}).why, "cannot", "not into a basket in the bag")
	var basket: Item = sim.make_item("basket", 1.0, Sim.at_place("home", SHELF), "p:1")
	check(sim.submit(1, &"put", {"item": bowl.id, "into": basket.id}).ok, "into one on the floor")
	same(sim.submit(1, &"take", {"item": basket.id, "slot": "bag"}).data.get("slot"), "hands", "and that is carried by hand")


func test_every_box_around_has_its_limit() -> void:
	var sim: Sim = Kit.town()
	var p: Person = Kit.stand(sim, 1, SHELF)
	var shelf: Item = sim.lying_in("home")[0]
	var basket: Item = sim.make_item("basket", 1.0, Sim.in_item(shelf), p.key())
	sim.make_item("flour", 60000.0 - sim.system(&"economy").weight_of(sim, shelf) + 1.0 - 100.0, Sim.in_item(shelf), "p:2")
	var rice: Item = Kit.give_new(sim, 1, "rice", 500.0)
	same(sim.submit(1, &"put", {"item": rice.id, "into": basket.id}).why, "full", "the basket has room, the shelf has not")
	sim.move_item(basket, Sim.in_bag(p))
	sim.make_item("lentils", 4000.0, Sim.in_item(basket), p.key())
	sim.make_item("flour", 7000.0, Sim.in_hands(p), p.key())
	sim.make_item("sugar", 2600.0, Sim.in_bag(p), p.key())
	sim.submit(1, &"take", {"item": rice.id})
	sim.submit(1, &"put", {"item": rice.id})
	var big: Item = sim.make_item("rice", 950.0, Sim.in_hands(p), "p:5")
	same(sim.submit(1, &"put", {"item": big.id, "into": basket.id}).why, "too_heavy", "what is in the basket hangs on the shoulder too")


func test_no_crumbs() -> void:
	var sim: Sim = Kit.town()
	var sugar: Item = Kit.give_new(sim, 1, "sugar", 100.0)
	var r: Dictionary = sim.submit(1, &"put", {"item": sugar.id, "amount": 99.998})
	same(sim.item(sugar.id).where.in, "place", "all of it")
	close(r.data.amount, 100.0, 0.0001, "and no dust in the bag")


func test_mixing_old_and_new() -> void:
	var sim: Sim = Kit.town()
	var a: Item = Kit.give_new(sim, 1, "tomato", 300.0)
	a.state["fresh"] = 0.5
	var b: Item = sim.make_item("tomato", 100.0, Sim.at_place("home", sim.person(1).pos), "p:1")
	b.state["fresh"] = 0.6
	sim.submit(1, &"take", {"item": b.id, "slot": "bag"})
	close(a.amount, 400.0, 0.001, "one heap")
	close(a.state.fresh, 0.525, 0.0001, "as fresh as its parts together")
