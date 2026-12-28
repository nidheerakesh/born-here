# Plan: milestone 1

Contracts are in `contracts.md`. Each task has its own branch and touches only its own files.

| # | Task | Owns | Needs | Proved by | State |
| --- | --- | --- | --- | --- | --- |
| 0 | Foundation | `sim/core`, `game/world.gd`, `tools`, `tests/core`, docs | - | `tools/test.sh core`, grey-box screenshot | done |
| 1 | Cooking rules | `sim/cooking`, `data/ingredients.json`, `tests/cooking` | 0 | 22 reference dishes, 4 new ones, 4,000 random tries | wave 1a |
| 2 | Body and health | `sim/needs`, `data/needs.json`, `data/illness.json`, `tests/needs` | 0 | 30 sensible days above 80 health, 12 h of warning before any death | wave 1a |
| 3 | Things, money, work | `sim/economy`, `data/items.json`, `data/jobs.json`, `data/prices.json`, `data/shops.json`, `data/start.json`, `tests/economy` | 0 | 10,000 transfers, 30 stable days | wave 1a |
| 4 | NPC minds | `sim/npc`, `data/people.json`, `data/ai.json`, `tests/npc` | 1, 2, 3 merged | 30 days with no model, broken-model test, memory test | wave 1b |
| 5 | Town art | `art/blender/town`, `art/export/town`, `docs/credits.md` | 0 | Scale, material and collision test, screenshots | wave 1b |
| 6 | People and animation | `art/blender/people`, `art/export/people`, `game/people` | 0 | `animation.md`: measured clips, contact sheets, videos to the user | next free slot |
| 7 | Player, camera, screen | `game/player`, `game/ui` | 3 | Cross town, buy, store; no hints in any text | wave 2 |
| 8 | Kitchen in 3D | `game/kitchen` | 1 | Weights match, 340 pieces, burn while away | wave 2 |
| 9 | Living town | `game/town`, `game/main.*` | 3, 4, 5 | One market day watched | wave 2 |
| 10 | Save and bot | `sim/core/save*`, `tools/bot`, `tests/world` | 1-4 | 50 bot lives, identical load | wave 2 |
| 11 | Final checks | - | all | Section 9 story, Linux build | last |

After each task: run its tests, fresh reviewer, fix, merge, full test run.
