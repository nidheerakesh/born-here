# Plan: milestone 1

Contracts are in `contracts.md`. Each task has its own branch and touches only its own files.

| # | Task | Owns | Needs | Proved by | State |
| --- | --- | --- | --- | --- | --- |
| 0 | Foundation | `sim/core`, `game/world.gd`, `tools`, `tests/core`, docs | - | `tools/test.sh core`, grey-box screenshot | done |
| 1 | Cooking rules | `sim/cooking`, `data/ingredients.json`, `tests/cooking` | 0 | 22 reference dishes, 4 new ones, 4,000 random tries | merged |
| 2 | Body and health | `sim/needs`, `data/needs.json`, `data/illness.json`, `tests/needs` | 0 | 30 sensible days above 80 health, 12 h of warning before any death | merged |
| 3 | Things, money, work | `sim/economy`, `data/items.json`, `data/jobs.json`, `data/prices.json`, `data/shops.json`, `data/start.json`, `tests/economy` | 0 | 10,000 transfers, 30 stable days | merged |
| 4 | NPC minds | `sim/npc`, `data/people.json`, `data/ai.json`, `tests/npc` | 1, 2, 3 merged | 30 days with no model, broken-model test, memory test | merged |
| 5 | Town art | `art/blender/town`, `art/export/town`, `docs/credits.md` | 0 | Scale, material and collision test, screenshots | merged, second round in progress |
| 6 | People and animation | `art/blender/people`, `art/export/people`, `game/people` | 0 | `animation.md`: measured clips, contact sheets, videos to the user | in progress |
| 7 | Player, camera, screen | `game/player`, `game/ui` | 3 | Cross town, buy, store; no hints in any text | in progress |
| 8 | Kitchen in 3D | `game/kitchen` | 1 | Weights match, 340 pieces, burn while away | wave 2 |
| 9 | Living town | `game/town`, `game/main.*` | 3, 4, 5 | One market day watched | in progress, with 7 |
| 10 | Save and bot | `sim/core/save*`, `tools/bot`, `tests/world` | 1-4 | 50 bot lives, identical load | wave 2 |
| 11 | Final checks | - | all | Section 9 story, Linux build | last |

## Added to milestone 1

| Piece | What it is | Where |
| --- | --- | --- |
| Collapse instead of death for players | Nursed at the clinic, at a cost | Body and health |
| Name and look | One screen: name, sex, face, skin, hair, clothes. Your mother looks related | 7, with 6 |
| Built-in replies | Short lines from mood, memory and what is near, with the AI off | 4 |
| Funerals | People who cared gather, and a grave stays | 4, 5, 9 |
| New neighbours | A new person moves in some days after a home falls empty, so the town never dies out | 4 |
| Practice | Work done raises quality and wage a little. Cooking stays in your own hands | 3 |
| Rain | Rain in the rules: wet people get cold, fields grow better | Its own system, 9 |
| Fun | Sitting together, a ball, music, swimming and fishing at a pond | 4, 5, 6, 9 |

After each task: run its tests, fresh reviewer, fix, merge, full test run.

# Later, needs a yes: milestone 2, the shared town

A friend creates a town and invites up to 20 people. The creator sets its rules and can remove someone.

- Time runs while anyone is playing. Whoever is away is safe at home.
- New players are born to NPC parents and grow up in about a week, with school, games, small jobs and mischief. Then they stay adult.
- Love, marriage and divorce between adults, and NPC children.
- Buying and wearing clothes, moving home, growing food, keeping animals.
- Private invitations, backups of the town, and a way to block someone.

# Later, needs a yes: milestone 3, building the town

- A town hall with a catalogue of what can be built: homes, shops, a cafe, a petrol station, a car dealership and more, each with its price and size.
- Owners stock their business, set prices, hire players or NPCs, and keep what it earns. Every business brings new jobs.
- Cars, which the petrol station and dealership need.
- Land, snap-together building, elections, crime, police and jail.

Still open for milestone 3: what an elected leader may decide when the creator sets the town's rules.
