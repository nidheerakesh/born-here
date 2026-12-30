# Decisions

Small things decided along the way. Newest last. Any of these can change.

| # | Decision | Why |
| --- | --- | --- |
| 1 | The game is called Born Here | You asked for a new name that is not Malayalam |
| 2 | People come from all over the world: Rosa (your mother), Omar, Lena, Kofi, Grace, Jonah, Yuki, Kenji, Ines, Sam | You asked for a global setting |
| 3 | The ten NPCs are your mother and nine people in four houses | "10 NPCs" and "four NPC houses" |
| 4 | "Workplace" is the farm. The cafe is its own small building | The four jobs need four places |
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
| 15 | Rent on the player's home is 540 coins every 6 days, and pots, pans and knives wear out | With lower rent a daily worker piled up money without limit after the first day |
| 16 | Working somewhere else with a vacancy is how you change jobs | Needs no menu |
| 17 | A dead person's money and things go to the adults of their home | Families should not go broke while the money sits unused |
| 18 | The town is a place where people from everywhere live together, not one country. Mixed faces and names, everyday modern clothes, plain houses, food from many cuisines | You asked for global, not Kerala |
| 19 | Money is called coins. All amounts are as in your brief (start with 140) | Belongs to no country |
| 20 | Dishes have plain English names: kanji is now rice porridge, payasam is rice pudding | Same request |
| 21 | Players never die. What would have killed them ends with being nursed at the clinic: a day lost, weak, 240 coins to pay, the rest taken from wages | You chose NPC-only death. This is the one difference between players and NPCs in the rules |
| 22 | Players stay adult for good. Children, players or NPCs, grow up in about a week. Adult NPCs do not age, and die only of illness, hunger or accidents | Your answers. Replaces ageing and old age |
| 23 | Every player is born to NPC parents. Players can have children, who are NPCs | Your answer. Replaces being born to other players and rebirth in the family line |
| 24 | Friends create a town. Its creator decides its rules, up to 20 players | Your answers |
| 25 | The town's time stands still while nobody is playing. Friends who are away are safe at home, and nothing happens to them | My choice: without old age nobody needs time to run on. Replaces the clock that never stops |
| 26 | Players may steal from and fight each other. Nobody can die of it, and children are always protected | Your answer |
| 27 | Adults may love and marry NPCs or other players of any sex. Between players both must agree by what they do, and either may leave at any time. Nothing sexual is shown | Your answer |
| 28 | Milestone 1 also gets: name and look, neighbours' built-in replies, rain that matters, funerals, practice at jobs, and sitting together, ball, music, swimming and fishing | You chose all eight missing pieces. Your own death and ageing became the rows above |
| 29 | The build list at the town hall shows what can be built and what it costs, never what you should build | You asked for a list of things to build. It is a catalogue, so the no choice menus rule holds |
| 30 | People look and move like characters in a Pixar-style animated film: big heads and eyes, clear shapes, pushed poses, squash and stretch, faces that act. The town keeps rounded, slightly oversized shapes and rich colour to match. All characters are our own | You asked for Pixar-style animation. Replaces the realistic look |
| 31 | Everyone has the "Soft film" look: about 5.5 heads tall, big round eyes, small soft nose, full cheeks, sculpted hair | You chose design A out of four |
| 32 | The game also runs in a browser at bornhere.nidhee.tech, from one container that holds the page and the game. The portfolio at nidhee.tech stays as it is | You asked for a container on your domain |
