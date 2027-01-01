# Contracts

The shared parts every system builds on. Only the lead changes this file.
If you need a change, stop and say why.

## Units

Grams, millilitres, metres, °C, game minutes, whole coins. Needs, health and food scores run 0 to 100, and more is always better.
Time: 1 real second = 0.4 game minutes, a day = 1440 game minutes = 1 real hour, a year = 24 days. `sim.clock` has `t`, `day()`, `hour()`, `between(from, to)`.

## The simulation

`Sim.new_game(seed)` makes a world. `sim.submit(actor, verb, args)` asks for something and returns `{ok, why, data}`. `sim.step(game_min)` moves time on in fixed ticks of `sim.tick_min` (0.1). Long tests may set `sim.tick_min = 1.0`, so every system must behave the same at any tick from 0.1 to 1.0. Use `sim.rng` for chance, never `randf()`.

A client may read anything and change nothing. Inside `sim/`, use only these to change shared things:

| Need | Call |
| --- | --- |
| New thing | `sim.make_item(kind, amount, where, owner, why)` |
| Thing is used up | `sim.destroy_item(item, why)`, only when empty |
| Move a whole thing | `sim.move_item(item, where)` |
| Part of a stack | `sim.split_item(item, amount)`, `sim.merge_items(into, from)` |
| Money | `sim.pay(from, to, amount, why)`, returns false if it cannot |
| Tell the world | `sim.emit_event(type, actor, data)` |

`where` is one of `Sim.at_place(place, pos)`, `Sim.in_hands(p)`, `Sim.in_bag(p)`, `Sim.in_item(item)`.
Look things up with `carried`, `contents`, `lying_in`, `item_pos`, `item_place`, `can_reach`, `can_reach_fixture`, `near`, `witnesses`.
Account keys are `"p:3"` for a person, `"shop:market"`, `"org:clinic"`, and `Sim.OUTSIDE` for the world beyond the town. The sum of all accounts is always zero.

## Systems

Extend `SimSystem` (`sim/core/system.gd`): `verbs`, `setup`, `apply`, `step`, `on_event`, `to_dict`, `from_dict`. They load from `data/systems.json`. Reach another system with `sim.system(&"cooking")`. Anything a system remembers outside `Person.` and `Item.` must go through its own `to_dict` and `from_dict`, using plain values only. A world that is saved and loaded must carry on exactly as if it had not been.

Return `done(data)`, `fail(why)`, or `not_mine()` when another system may answer the same verb. `apply` changes nothing when it fails.

## Person and Item

Fields are in `sim/core/person.gd` and `sim/core/item.gd`. Notes:

- `needs`: hunger, thirst, energy, hygiene, mood (0 bad, 100 good) and temp_c. Owned by needs. Others change mood only through events.
- `conditions`: `{id, severity 0-100, since, signs: [..], seen_since}`. Signs are plain words the client can show and play: cough, shiver, sweat, vomit, limp, faint, pale, wince.
- Condition ids: cold, fever, food_poisoning, exhaustion, burn, cut, starvation, dehydration. Cause one with `sim.system(&"needs").harm(sim, person, id, severity, why)`.
- `activity`: `{verb, since, ...}` while busy with sleep, faint, nursed or work, else empty.
- `relations`: `{person_id: {kind, warmth -100..100, ...}}`. `memories`: `{t, what, who, feeling, ...}`. Owned by npc, for players too.
- An item is always in exactly one place. `amount` is in the unit given in `data/items.json`.

## Food

Owned by cooking. An item whose definition has `vessel: true` (pot, pan, steam, bowl, plate, board) holds food in `item.state.vessel`, which is the prototype's vessel: `{id, items: [lots], water, milk, oil, T, heat, ...}`. Raw stacks (rice, eggs) are ordinary items until added to a vessel, and then the item loses that weight and the vessel gains it.

- `cooking.facts(sim, item) -> {name, grams, kcal, water_ml, taste, gentle, safe, spice, salt, temp_c, kinds, raw}` for all of the food in it. `{}` if there is none. `spice` and `salt` are percent by weight. `raw` is `{kind: how cooked 0-1}` for risky things (egg, fish, chicken, flour).
- `cooking.take_share(sim, item, share) -> facts` of the part removed. The vessel stays, the food goes.
- Each vessel kind has a capacity in millilitres in `data/ingredients.json`. Adding, filling or pouring moves what fits and leaves the rest; it fails with `full` only when nothing fits.
- `Item.grams()` on a vessel does not count the food in it. Add `facts(...).grams` when weight matters.

Raw food goes off: `item.state.fresh` runs from 1 to 0 (missing means 1) and `item.state.spoiled` is true once it is unsafe. Ready-made food has a `ready` block in `data/items.json` with its values per gram.

`data/items.json` belongs to economy, `data/ingredients.json` to cooking. A food kind uses the same name in both.

## Shops and work

On `sim.system(&"economy")`: `price_of(sim, item, amount)`, `stock(sim, shop)`, `offer_for(sim, shop, item, amount)`, `is_open(sim, shop)`, `staffed(sim, place)`, `vacancies(sim, place)`, `rent_owed(home)`, `weight_of(sim, item)`. Stacks merge, so go on with the `item` id a verb returns in `data`. When someone dies, economy pays the wages still owed, then their money and things go to the living adults of their home, or out of town if there are none. `Person.skills[job]` runs from 0 to 100 and is written by economy; it lifts the wage, so `vacancies()` shows the base wage and `got_job` the person's own. `item.state.wear` and `item.state.lent` are economy's. Moving clears `work`, so a worker who walks calls it again.

## Neighbours

`sim.system(&"npc")` thinks for everyone with `kind` npc, through the same verbs as players, and brings newcomers in with `sim.add_person`. Screens may read: `minded(id)`, `drive(id)`, `grief_of(id)`, `doing(id)` (plain words for what somebody is doing) and `graves`. `manner` in `data/people.json` says how a person moves, for animators.

## Fixtures

Fixed objects such as `home/stove` are in `sim.map.fixtures` as `{kind, place, pos}`. Kinds: stove, counter, tap, bed, desk, stall, field, seat, water (where you can swim or fish). What changes about one is in `sim.fixture_state[id]`, for example `{"heat": 2, "vessel": 14}`.

## Verbs

Arguments and types are in `data/verbs.json` and are checked before a system sees them. Any verb can fail with `no_such_verb`, `no_such_person`, `bad_args`, `dead`, `asleep`, `cannot`.

| Verb | Arguments | What happens | Fails with |
| --- | --- | --- | --- |
| `move_to` | pos or place, run, find_way | Walks there over time. A player with `pos` goes straight, at most round a corner, and stops at walls, unless `find_way` is true; everyone else uses the paths | `no_such_place` |
| `take` | item, amount, slot hands/bag | Picks up all or part. Taking what is someone else's works, and is a `theft` event | `no_such_item`, `too_far`, `too_heavy`, `hands_full`, `fixed` |
| `put` | item, amount, into or pos | Puts down or into a container | `no_such_item`, `not_carrying`, `too_far`, `full` |
| `give` | item, to, amount | Hands over, ownership goes too | `no_such_person`, `too_far`, `not_carrying`, `too_heavy` |
| `buy` | item, amount | Pays the shown price, goes to the bag | `not_for_sale`, `closed`, `no_money`, `too_far`, `too_heavy` |
| `sell` | item, shop, amount | The shop pays if it wants it and can | `not_wanted`, `closed`, `shop_has_no_money`, `not_yours`, `too_far` |
| `use` | object, set, item | Works a fixture. Stove: heat 0 to 3, with `item` puts a vessel on it. Tap: with `item` fills it by `set` ml, without it washes hands and body (answered by needs). Field: farm work | `too_far`, `cannot`, `in_use`, `full` |
| `cook` | op, vessel, item, into, lot, share, amount | One hand movement, see below | `not_a_vessel`, `too_far`, `nothing_there`, `bad_op`, `full` |
| `eat` | item, share, eater | Eats, or feeds `eater` when close. An awake person who feels well may refuse | `no_such_item`, `not_food`, `too_far`, `full`, `refused` |
| `drink` | item or object, ml, drinker | From a vessel or a tap | `nothing_there`, `too_far`, `refused` |
| `sleep` | object, wake | Lies down, or gets up with `wake` | `in_use`, `too_far` |
| `work` | stop | Works the actor's job, or stops. Working at another place with a vacancy leaves the old job, which pays what it owes, and takes that one | `no_job`, `not_here`, `closed`, `too_ill` |
| `say` | text, to | Speech, at most 200 characters, never a command | `too_far` |
| `gesture` | kind, to | wave, nod, shake_head, point, hug, bow, laugh, cry | `bad_kind`, `too_far` |
| `play` | kind, object, stop | Fun: sit, ball, music, swim, fish. `activity` is `{verb: "play", kind, object?, since}` | `not_here`, `closed`, `too_ill`, `too_far`, `in_use`, `bad_kind`, `cannot` |
| `visit_clinic` | none | Sees the clinic: pays the fee. The sickest of the actor and those of the same home standing close is treated | `not_here`, `closed`, `no_money`, `not_needed` |

`cook` ops: `add` item to vessel by `amount`; `take` a `share` of `lot` from vessel `into` another vessel; `pour` vessel `into` another; `stir`; `cut` a `share` of a lot, a whole lot, or everything; `crack`; `flatten`.

## Events

`{type, t, actor, place, data}`, sent on `sim.event` and to every system's `on_event`.

| Type | Data |
| --- | --- |
| `entered`, `arrived` | from, to / none |
| `item_made`, `item_gone` | item, kind, amount, why (`broke` when worn out, `taken_for_rent` when a landlord takes it) |
| `took`, `put`, `gave`, `bought`, `sold` | item, kind, amount, price, to |
| `theft` | item, kind, owner, seen_by: [ids]. Always sent; `seen_by` is empty when nobody saw. People may only react to what they saw. Not sent within one household |
| `paid`, `unpaid` | amount, why (wage, rent, pension), from, to; unpaid rent has home, days_late |
| `got_job`, `lost_job` | job, wage_per_hour (this person's own, may be a fraction) / job, why (absent, ill, poor_work) |
| `shop_opened`, `shop_closed` | shop |
| `cooked` | vessel, name, taste |
| `ate`, `drank` | the food facts, plus food (its name) and fed_by. The actor is the eater |
| `fell_ill`, `got_worse`, `got_better`, `recovered` | condition |
| `fainted`, `died` | cause |
| `slept`, `woke` | none / slept_min |
| `rescued` | cause, bill, owed. A player who would have died is nursed at the clinic for a day (`activity.verb` is `nursed`) and `woke` follows |
| `treated` | condition, fee, paid_by. The actor is the patient |
| `said`, `gestured` | text or kind, to |
| `played` | kind, minutes, with: [ids] |
| `caught` | item, kind, amount |
| `remembered` | what, who, feeling. Somebody thought of it again |
| `funeral` | name, began, place, pos, came: [ids]. `began` is true at the start and false at the end |
| `moved_in` | home, name. A new neighbour |

## The client

`World` (`game/world.gd`) holds `sim`. Scenes read `World.sim`, call `World.ask(verb, args)` for the player, and listen to `World.event`. The simulation ticks 4 times a second, so scenes smooth between positions themselves.

## The town

Positions, sizes, doors, fixtures and paths are in `data/places.json`, owned by the lead. `data/floors.json` holds where a person fits inside each building; run `tools/floors.sh` after a building's model changes (a test tells when it is old). `sim.map.route(from, to)` goes by doors, round walls and furniture; `sim.map.can_stand(pos)` and `sim.map.standing(pos)` answer for one spot. Models are built around their place's centre at floor level, facing the way their door does, so they can be put at `pos` with no offset. `size[1]` is the height of the walls; roofs rise higher. Open doors and place prompts at the model's own `door` part, because porches set some doors back from the `door` point.

## Tests

`tests/<folder>/test_*.gd` extends `TestCase`. `tools/test.sh <folder>` runs one folder, `tools/test.sh` runs all, side by side. A test file should finish in under 30 seconds. `tools/shot.sh <scene> <out.png> [frames] [key=value]` takes a screenshot; a scene may have `shot(options)` to set itself up.

## Weather

System `weather` (`sim/weather/`, numbers in `data/weather.json`). The same weather for the whole town, made from the town's own random numbers, so that saves and repeats agree.

- `facts(sim)` gives `{rain: 0 to 1, cloud: 0 to 1, wet_ground: 0 to 1}`.
- `wetness(sim, person)` gives 0 (dry) to 1 (soaked). Under a roof nobody gets wet. Wet people dry by themselves, faster in a warm room.
- Events `rain_started` and `rain_stopped`, with no actor.
- Wet people lose warmth; the needs and illness rules do the rest. Rain helps the fields grow.
- Nothing ever announces rain before it comes, except the sky.
