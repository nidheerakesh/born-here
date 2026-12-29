class_name NpcSystem extends SimSystem
## The minds of the neighbours. Each one thinks once a game minute, at a moment
## of their own, and acts only by asking for the same verbs a player has.
## This file keeps time and what must be saved. The thinking is in the files
## beside it, the numbers in data/npc.json, the words in data/lines.json.

const TENTHS: float = 10.0

## What each mind is busy with, by person id. Plain values only.
var minds: Dictionary = {}
## What a household has agreed: who cooks, who shops. By home.
var homes: Dictionary = {}
## Conversations between neighbours, and answers about to be given.
var chats: Array[Dictionary] = []
var replies: Array[Dictionary] = []
## Lines heard in town lately, so nobody repeats them.
var lately: Array[String] = []
## {who, name, born, died, age, cause, pos, by: [ids]}, one for each of the dead.
var graves: Array[Dictionary] = []
var funerals: Array[Dictionary] = []
## Homes that stand empty: {home: minute when somebody moves in}.
var empty: Dictionary = {}
## Players whose character lives on without them: {id: true}.
var driven: Dictionary = {}
## People who are playing now: {id: {kind, since, next}}.
var playing: Dictionary = {}
## Visits with food to somebody ill: {id: [times]}.
var brought: Dictionary = {}
## Scratch for one moment of choosing. Never saved.
var seen: Dictionary = {}
var ai: NpcAi = NpcAi.new()

var _slots: Array[Array] = []
var _known: int = -1


func verbs() -> Array[StringName]:
	return [&"say", &"gesture", &"play"]


func setup(sim: Sim) -> void:
	for p: Person in sim.living():
		mind(p)
		for o: Person in sim.living():  # a small town: they all know each other by sight
			if o != p:
				NpcMemory.tie(p, o.id)


func apply(sim: Sim, actor: Person, verb: StringName, args: Dictionary) -> Dictionary:
	match verb:
		&"say": return NpcSpeech.say(sim, actor, args)
		&"gesture": return NpcSpeech.gesture(sim, actor, args)
		&"play": return NpcFun.play(self, sim, actor, args)
	return not_mine()


func step(sim: Sim, game_min: float) -> void:
	if _known != sim.people.size():
		_deal_slots(sim)
	var end: int = _tenth(sim.clock.t)
	var from: int = _tenth(sim.clock.t - game_min)
	for at: int in range(from + 1, end + 1):
		for id: int in _slots[at % 10]:
			var p: Person = sim.person(id)
			if p != null and p.alive and minded(p):
				NpcMind.think(self, sim, p)
	if not replies.is_empty():
		NpcTalk.answer(self, sim)
	if not chats.is_empty():
		NpcTalk.go_on(self, sim)
	if not playing.is_empty() and end / 10 != from / 10:
		NpcFun.pass_time(self, sim)
	if ai.on:
		ai.poll(self, sim)
	if end / 100 != from / 100:
		NpcFuneral.pass_time(self, sim)
		NpcTown.pass_time(self, sim)


func on_event(sim: Sim, e: Dictionary) -> void:
	NpcSenses.on_event(self, sim, e)
	match e.type:
		&"said": NpcTalk.heard(self, sim, e)
		&"gestured": NpcTalk.saw_gesture(self, sim, e)
	if ai.on:
		ai.on_event(self, sim, e)


# --- For screens and other systems: reading only ---

## Everyone who acts by themselves: neighbours, and players who are away.
func minded(p: Person) -> bool:
	return not p.is_player or driven.has(p.id)


## Lets a player's character look after itself, or gives it back.
func drive(id: int, on: bool) -> void:
	if on:
		driven[id] = true
	else:
		driven.erase(id)
		if minds.has(id):
			minds[id].task = {}


## How much this person still grieves, 0 to 100.
func grief_of(sim: Sim, p: Person) -> float:
	return NpcMemory.grief(sim, p).get("weight", 0.0)


## What someone is up to in one word, for animation: "cook", "shop", "chat", "".
func doing(p: Person) -> String:
	for c: Dictionary in chats:
		if p.id in [c.a, c.b]:
			return "chat"
	return minds.get(p.id, {}).get("task", {}).get("do", "")


# --- Inside ---

func mind(p: Person) -> Dictionary:
	if not minds.has(p.id):
		minds[p.id] = NpcMind.fresh()
	return minds[p.id]


func home_of(home: String) -> Dictionary:
	if not homes.has(home):
		homes[home] = {"cook": {}, "shop": {}, "dishes": []}
	return homes[home]


func chat_of(id: int) -> Dictionary:
	for c: Dictionary in chats:
		if int(c.a) == id or int(c.b) == id:
			return c
	return {}


func _deal_slots(sim: Sim) -> void:
	_known = sim.people.size()
	_slots.clear()
	for n: int in 10:
		_slots.append([])
	for id: int in sim.people:
		_slots[id * 3 % 10].append(id)


func _tenth(t: float) -> int:
	return roundi(t * TENTHS + 0.001)


func to_dict() -> Dictionary:
	return {
		"minds": minds.duplicate(true), "homes": homes.duplicate(true), "chats": chats.duplicate(true), "replies": replies.duplicate(true),
		"lately": lately.duplicate(), "graves": graves.duplicate(true), "funerals": funerals.duplicate(true), "empty": empty.duplicate(),
		"driven": driven.duplicate(), "playing": playing.duplicate(true), "brought": brought.duplicate(true), "ai": ai.to_dict(),
	}


func from_dict(d: Dictionary) -> void:
	_known = -1
	minds = (d.get("minds", {}) as Dictionary).duplicate(true)
	homes = (d.get("homes", {}) as Dictionary).duplicate(true)
	chats.assign((d.get("chats", []) as Array).duplicate(true))
	replies.assign((d.get("replies", []) as Array).duplicate(true))
	lately.assign(d.get("lately", []) as Array)
	graves.assign((d.get("graves", []) as Array).duplicate(true))
	funerals.assign((d.get("funerals", []) as Array).duplicate(true))
	empty = (d.get("empty", {}) as Dictionary).duplicate()
	driven = (d.get("driven", {}) as Dictionary).duplicate()
	playing = (d.get("playing", {}) as Dictionary).duplicate(true)
	brought = (d.get("brought", {}) as Dictionary).duplicate(true)
	ai.from_dict(d.get("ai", {}))
