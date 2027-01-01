class_name Words extends RefCounted
## Every word the screens and prompts can show. They say what is there and what is true, and never
## what would be good to do. tests/game/test_words.gd reads all of it.

const TITLE: String = "Born Here"
const START: Dictionary = {"new": "New life", "go_on": "Go on", "settings": "Settings", "leave": "Leave"}
const NO_LIFE: String = "No life has been kept yet"
const UNREAD: String = "The kept life cannot be read"
const NOT_KEPT: String = "This life is not kept: the file cannot be written"
const LIVES: Dictionary = {"title": "Lives", "row": "%s, day %d", "unread": "A life that cannot be read", "delete": "Delete", "sure": "Delete %s?", "no": "No", "back": "Back"}
const BUILDING: String = "The town, %d%%"
const MAKE: Dictionary = {"title": "Who are you?", "name": "Name", "sex": "Sex", "f": "Woman", "m": "Man", "face": "Face", "tone": "Skin", "hair": "Hair", "hair_colour": "Hair colour", "eyes": "Eyes", "build": "Build", "outfit": "Clothes", "begin": "Be born", "back": "Back", "no_name": "The name is empty"}
const PAUSE: Dictionary = {"title": "Paused", "go_on": "Go on", "settings": "Settings", "leave": "Start screen", "keys": "Keys", "saved": "Kept %s"}
const SETTINGS: Dictionary = {"title": "Settings", "level": "Graphics", "chip": "Graphics chip: %s", "mouse": "Mouse speed", "invert": "Turn up and down round", "full_screen": "Full screen", "keys_shown": "Keys beside prompts", "back": "Back", "keys": "Keys", "pad": "Gamepad", "yes": "Yes", "no": "No"}
const BODY: Dictionary = {"hunger": "Food", "thirst": "Water", "energy": "Energy", "temp_c": "Warmth", "hygiene": "Clean", "health": "Health"}
const TALK: Dictionary = {"to": "To %s", "all": "To everyone near", "empty": "Nothing said"}
const NURSED: Dictionary = {"title": "The clinic", "cause": "%s", "bill": "Bill: %d coins", "owed": "Still owed: %d coins"}
const SIGNS: Dictionary = {"cough": "coughing", "shiver": "shivering", "sweat": "sweating", "vomit": "being sick", "limp": "limping", "faint": "about to faint", "pale": "pale", "wince": "in pain"}
const CONDITIONS: Dictionary = {"cold": "a cold", "fever": "a fever", "food_poisoning": "food poisoning", "exhaustion": "exhaustion", "burn": "a burn", "cut": "a cut", "starvation": "starvation", "dehydration": "dehydration"}
const FIXTURES: Dictionary = {"stove": "Stove", "counter": "Counter", "tap": "Tap", "bed": "Bed", "desk": "Desk", "stall": "Stall", "field": "Field", "seat": "Bench", "water": "Water", "door": "Door", "cabinet": "Cabinet", "ball": "Ball"}
const WHERE: Dictionary = {"hands": "hands", "bag": "bag"}
const HEATS: Array[String] = ["off", "low", "medium", "high"]
const DOING: Dictionary = {"sleep": "asleep", "faint": "fainted", "nursed": "being nursed", "work": "at work", "sit": "sitting", "ball": "playing ball", "music": "making music", "swim": "swimming", "fish": "fishing"}

## Why the simulation said no, as a plain fact.
const NO: Dictionary = {
	"no_such_item": "It is gone", "no_such_person": "Nobody there", "no_such_place": "No such place", "no_such_verb": "That cannot be done", "bad_args": "That cannot be done",
	"too_far": "Too far away", "too_heavy": "Too heavy", "hands_full": "Both hands are full", "fixed": "It is fixed in place", "not_carrying": "Not in your hands",
	"full": "No room for more", "closed": "Closed", "not_for_sale": "Not for sale", "no_money": "Not enough coins", "not_wanted": "The shop does not buy this now",
	"shop_has_no_money": "The shop has too few coins", "not_yours": "This belongs to somebody else", "cannot": "That does not work", "in_use": "Somebody is using it",
	"not_a_vessel": "It holds no food", "nothing_there": "Nothing in it", "bad_op": "That does not work", "not_food": "Not food", "refused": "%s shakes their head",
	"asleep": "Asleep", "dead": "Dead", "no_job": "No work free here", "not_here": "Not here", "too_ill": "Too ill for it", "bad_kind": "That does not work", "not_needed": "Nobody here is ill"}
const NO_BY_VERB: Dictionary = {
	"eat full": "Full", "drink refused": "Already full of water", "give asleep": "%s is asleep", "work closed": "Outside working hours", "play closed": "Too dark for it",
	"cook cannot": "That does not go in", "put cannot": "That does not go in", "take cannot": "It would spill", "visit_clinic not_needed": "Nobody here is ill", "sleep asleep": "Already asleep"}
const DOOR_KEPT: String = "The door stays open"
const DOOR_FREE: String = "The door is free"
const NOTHING: Dictionary = {"front": "Nothing in reach", "highest": "The flame is at its highest", "hand": "Nothing in hand", "eat": "Not food", "slot": "Nothing there", "asleep": "Asleep", "fainted": "Fainted", "nursed": "In the clinic bed", "work_none": "No work free here", "no_other": "Nothing in hand"}


# --- Things ---

static func thing(i: Item) -> String:
	var kind: String = i.def().get("name", i.kind)
	if i.def().get("vessel", false):
		var f: Dictionary = (World.sim.system(&"cooking") as Object).call("facts", World.sim, i)
		if not f.is_empty():
			return "%s (%s)" % [f.name, kind.to_lower()]
		if ThingFacts.water_in(i) > 1.0:
			return "Water (%s)" % kind.to_lower()
	return kind


## As it reads inside a line: "rice porridge".
static func plain(i: Item) -> String:
	var t: String = thing(i).get_slice(" (", 0)
	return t.left(1).to_lower() + t.substr(1)


static func amount(i: Item, much: float = -1.0) -> String:
	var a: float = i.amount if much < 0.0 else much
	var d: Dictionary = i.def()
	if d.get("unit", "g") == "count":
		return ""
	if d.has("piece_g"):
		var n: int = maxi(roundi(a / float(d.piece_g)), 1)
		return "%d" % n
	if a >= 1000.0:
		return "%s %s" % [String.num(a / 1000.0, 1), "kg" if d.unit == "g" else "l"]
	return "%d %s" % [roundi(a), d.unit]


## A line of what is carried: "Rice 150 g".
static func carried(i: Item) -> String:
	var a: String = amount(i)
	var off: String = ", gone off" if i.state.get("spoiled", false) else ""
	return (thing(i) + (" " + a if a != "" else "") + off)


## The tag on a stall. The name comes with the prompt, when you stand before it.
static func price_card(row: Dictionary) -> String:
	return coins(int(row.price))


static func coins(n: int) -> String:
	return "%d coin%s" % [n, "" if n == 1 else "s"]


# --- People ---

## What anyone can see about somebody: "coughing, pale".
static func looks(p: Person) -> String:
	var out: Array[String] = []
	var a: String = p.activity.get("verb", "")
	if a == "play":
		a = p.activity.kind
	if DOING.has(a):
		out.append(DOING[a])
	for s: String in signs(p):
		out.append(s)
	return ", ".join(out)


static func signs(p: Person) -> Array[String]:
	var out: Array[String] = []
	for c: Dictionary in p.conditions:
		for s: String in c.get("signs", []):
			if SIGNS.has(s) and SIGNS[s] not in out:
				out.append(SIGNS[s])
	return out


# --- Time and place ---

static func clock(c: Clock) -> String:
	var m: int = int(c.minute_of_day())
	return "Day %d  %02d:%02d" % [c.day() + 1, m / 60, m % 60]


static func place(id: String) -> String:
	return World.sim.map.places[id].name if World.sim.map.places.has(id) else "Street"


## What hangs on the door: "Market, open" or "Clinic, closed".
static func door(place_id: String) -> String:
	var open: int = ThingFacts.open_now(place_id)
	return place(place_id) + ("" if open < 0 else (", open" if open == 1 else ", closed"))


# --- When it does not work ---

static func no(verb: StringName, why: String, who: String = "") -> String:
	var t: String = NO_BY_VERB.get("%s %s" % [verb, why], NO.get(why, NO.cannot))
	return t % (who if who != "" else "Nobody") if t.contains("%s") else t
