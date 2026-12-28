# Decisions

Small things decided along the way. Newest last. Any of these can change.

| # | Decision | Why |
| --- | --- | --- |
| 1 | The game is called Born Here | You asked for a new name that is not Malayalam |
| 2 | NPC names are short and common across India. "Amma" stays, since your story uses it | Same request |
| 3 | The ten NPCs are Amma and nine people in four houses | "10 NPCs" and "four NPC houses" |
| 4 | "Workplace" is the farm. The tea stall is its own small building | The four jobs need four places |
| 5 | The simulation ticks every 0.1 game minutes (0.25 real seconds) and the screen smooths between | Same result at any frame rate, and ready for a server |
| 6 | While the lone player sleeps, time runs faster | A night is about 20 real minutes, too long to wait alone. Only the client does this, so milestone 2 can drop it |
| 7 | Saves use Godot's binary value format, not JSON | JSON turns whole numbers into decimals and loses the identical-world check |
| 8 | Scripts must have types; Godot treats a missing one as an error | Makes the static types rule automatic |
| 9 | Blender runs as its Python module (`bpy` 5.3.1), not the `blender` program | Same export, and it installs without touching the system |
| 10 | Three agents at a time | The build machine has 15 GB of RAM |
| 11 | A person's memories, the ledger and similar lists have a length limit | Saves must not grow forever |
| 12 | People use real motion capture and CC0 anatomical bodies, finished by hand, to the standard in `animation.md` | You asked for good animation, not generic code-made motion |
| 13 | Animation clips are shown to you as video before they count as finished | Movement can only be judged by watching it |
| 14 | Sculta models hard objects (vessels, stove, furniture, stalls). Blender keeps people and all animation | You asked for Sculta. Its own docs leave rigging, skinning and keyframes to Blender |
| 15 | Rent on the player's home is Rs 540 every 6 days, and pots, pans and knives wear out | With lower rent a daily worker piled up money without limit after the first day |
| 16 | Working somewhere else with a vacancy is how you change jobs | Needs no menu |
| 17 | A dead person's money and things go to the adults of their home | Families should not go broke while the money sits unused |
