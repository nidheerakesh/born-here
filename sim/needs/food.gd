extends RefCounted
## The eat and drink verbs: what can be reached, how much fits, who takes what
## from whom. What it then does to the body is in intake.gd.

const Intake: GDScript = preload("res://sim/needs/intake.gd")
const Rest: GDScript = preload("res://sim/needs/rest.gd")

static var _n: Dictionary = Data.dict("needs")


static func eat(sim: Sim, needs: SimSystem, actor: Person, args: Dictionary) -> Dictionary:
	var share: float = minf(float(args.get("share", 1.0)), 1.0)
	if share <= 0.0:
		return SimSystem.fail("bad_args")
	var i: Item = sim.item(args.item)
	if i == null:
		return SimSystem.fail("no_such_item")
	if not sim.can_reach(actor, i):
		return SimSystem.fail("too_far")
	var f: Dictionary = Intake.facts(sim, i)
	if f.is_empty():
		return SimSystem.fail("not_food")
	var eater: Person = sim.person(args.get("eater", actor.id))
	var bad: String = _cannot_feed(sim, actor, eater)
	if bad == "" and eater.activity.get("verb", "") == "faint":
		bad = "cannot"  # they could not swallow it
	if bad != "":
		return SimSystem.fail(bad)
	var s: Dictionary = needs.call("inner", eater)
	if float(eater.needs.hunger) >= float(_n.hunger.full_at):
		return SimSystem.fail("full")
	if eater != actor and (_repelled(actor, eater, f) or not _wants_food(actor, eater) or _lets_sleep(actor, eater)):
		return SimSystem.fail("refused")
	share = _that_fits(eater, s, f, share)
	if share <= 0.0:
		return SimSystem.fail("full")
	f = _serve(sim, actor, eater, i, share)
	Intake.take_in(sim, eater, s, f)
	sim.emit_event(&"ate", eater.id, _event(f, actor))
	return SimSystem.done({"share": share, "facts": f})


static func drink(sim: Sim, needs: SimSystem, actor: Person, args: Dictionary) -> Dictionary:
	var t: Dictionary = _n.thirst
	var ml: float = minf(float(args.get("ml", t.drink_ml)), float(t.most_ml))
	if ml <= 0.0 or args.has("item") == args.has("object"):
		return SimSystem.fail("bad_args")
	var i: Item = null
	var f: Dictionary = {}
	if args.has("object"):
		if sim.map.fixtures.get(String(args.object), {}).get("kind", "") != "tap":
			return SimSystem.fail("nothing_there")
		if not sim.can_reach_fixture(actor, args.object):
			return SimSystem.fail("too_far")
		f = Intake.tap_water(float(t.most_ml))
	else:
		i = sim.item(args.item)
		if i == null:
			return SimSystem.fail("nothing_there")
		if not sim.can_reach(actor, i):
			return SimSystem.fail("too_far")
		f = Intake.facts(sim, i)
		# Rice and curry hold water too, but nobody can drink them.
		if f.is_empty() or f.water_ml <= 0.0 or f.water_ml < f.grams * float(t.liquid_from):
			return SimSystem.fail("nothing_there")
	var who: Person = sim.person(args.get("drinker", actor.id))
	var bad: String = _cannot_feed(sim, actor, who)
	var fainted: bool = bad == "" and who.activity.get("verb", "") == "faint"
	if fainted:
		ml = minf(ml, float(_n.faint.sip_ml))
		if f.kcal > 0.0:
			bad = "cannot"  # water only, until they come round
	if bad != "":
		return SimSystem.fail(bad)
	if who != actor and not fainted and _refuses_drink(actor, who, f):
		return SimSystem.fail("refused")
	if float(who.needs.hunger) >= float(_n.hunger.full_at) and f.kcal > f.grams * float(t.thin_kcal_per_g):
		return SimSystem.fail("refused")  # a full person has room for tea, not for porridge
	ml = minf(ml, (100.0 - float(who.needs.thirst)) * float(t.ml_per_point))
	var s: Dictionary = needs.call("inner", who)
	var share: float = _that_fits(who, s, f, minf(ml / f.water_ml, 1.0)) if ml > 0.0 else 0.0
	if share <= 0.0 or 100.0 - float(who.needs.thirst) < float(t.least_room):
		return SimSystem.fail("refused")
	f = _serve(sim, actor, who, i, share) if i != null else Intake.tap_water(f.water_ml * share)
	if fainted:
		who.activity.until = float(who.activity.get("until", sim.clock.t)) - f.water_ml * float(_n.faint.sooner_per_ml)
	elif i == null:
		_rouse(sim, who)
	Intake.take_in(sim, who, s, f)
	sim.emit_event(&"drank", who.id, _event(f, actor))
	return SimSystem.done({"ml": f.water_ml, "facts": f})


# --- How much ---

## The share of this food that fits, by calories and by volume, never less than
## a mouthful. 0 when not even that fits.
static func _that_fits(p: Person, s: Dictionary, f: Dictionary, share: float) -> float:
	var h: Dictionary = _n.hunger
	var least: float = minf(float(h.mouthful_g) / maxf(f.grams, 0.001), 1.0)
	share = maxf(share, least)
	if f.kcal > 0.0:
		share = minf(share, (float(h.eat_to) - float(p.needs.hunger)) * float(h.kcal_per_point) / f.kcal)
	if f.grams > 0.0:
		share = minf(share, (float(h.holds_g) - float(s.stomach_g)) / f.grams)
	return share if share >= least * 0.999 else 0.0


## Takes the food out of the world, wakes the one who gets it, and lets the town
## know if it was somebody else's.
static func _serve(sim: Sim, actor: Person, eater: Person, i: Item, share: float) -> Dictionary:
	_note_theft(sim, actor, i)
	var f: Dictionary = Intake.clean(sim.system(&"cooking").call("take_share", sim, i, share))
	_rouse(sim, eater)
	return f


static func _rouse(sim: Sim, p: Person) -> void:
	if p.activity.get("verb", "") == "sleep":
		Rest.sleep(sim, p, {"wake": true})


# --- Who will take it ---

static func _cannot_feed(sim: Sim, actor: Person, eater: Person) -> String:
	if eater == null:
		return "no_such_person"
	if eater == actor:
		return ""
	if not eater.alive:
		return "dead"
	return "" if eater.place == actor.place and sim.near(actor, eater.pos, float(Data.dict("body").reach_m)) else "too_far"


static func _too_weak_to_refuse(p: Person) -> bool:
	var d: Dictionary = _n.feeding
	return p.health < float(d.weak_health) or p.conditions.any(func(c: Dictionary) -> bool: return c.severity >= float(d.weak_severity))


## Bad enough, or from someone bad enough, that only the weak or starving take it.
static func _repelled(actor: Person, eater: Person, f: Dictionary) -> bool:
	var d: Dictionary = _n.feeding
	if _too_weak_to_refuse(eater) or float(eater.needs.hunger) < float(d.starving):
		return false
	for k: String in f.raw:
		if f.raw[k] < float(d.plainly_raw):
			return true
	return _warmth(eater, actor) < float(d.dislike_warmth) or f.taste < float(d.vile_taste)


static func _wants_food(actor: Person, eater: Person) -> bool:
	return _too_weak_to_refuse(eater) or float(eater.needs.hunger) < float(_n.feeding.fond_hungry if _fond(eater, actor) else _n.feeding.hungry)


static func _refuses_drink(actor: Person, who: Person, f: Dictionary) -> bool:
	var d: Dictionary = _n.feeding
	if _lets_sleep(actor, who):
		return true
	if _too_weak_to_refuse(who) or float(who.needs.thirst) < float(d.starving):
		return false
	if f.kcal > 0.0 and _repelled(actor, who, f) or _warmth(who, actor) < float(d.dislike_warmth):
		return true
	if f.kcal > 0.0 and _wants_food(actor, who):
		return false
	return float(who.needs.thirst) >= float(d.fond_hungry if _fond(who, actor) else d.thirsty)


## Sleepers are only woken for food by their own, unless they are in real need.
static func _lets_sleep(actor: Person, p: Person) -> bool:
	var d: Dictionary = _n.feeding
	if p.activity.get("verb", "") != "sleep" or p.home == actor.home or _fond(p, actor):
		return false
	return p.health >= float(d.weak_health) and minf(float(p.needs.hunger), float(p.needs.thirst)) >= float(d.starving)


static func _fond(of: Person, to: Person) -> bool:
	return _warmth(of, to) >= float(_n.feeding.fond_warmth)


static func _warmth(of: Person, to: Person) -> float:
	var tie: Dictionary = of.relations.get(to.id, {})
	return float(tie.get("warmth", 0.0))


# --- What others hear ---

static func _event(f: Dictionary, by: Person) -> Dictionary:
	var d: Dictionary = f.duplicate(true)
	d.food = f.name
	d.fed_by = by.id
	return d


## Eating off a stall is taking, just like carrying it away.
static func _note_theft(sim: Sim, actor: Person, i: Item) -> void:
	if i.owner == "" or i.owner == actor.key():
		return
	for p: Person in sim.people.values():
		if p.key() == i.owner and p.home == actor.home:
			return
	var seen: Array = sim.witnesses(actor).map(func(p: Person) -> int: return p.id)
	sim.emit_event(&"theft", actor.id, {"item": i.id, "kind": i.kind, "owner": i.owner, "seen_by": seen})
