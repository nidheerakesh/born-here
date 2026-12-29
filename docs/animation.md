# Animation standard

The people look and move like characters in a big-studio animated film, in the way Pixar's do: simple shapes, big readable feelings, weight you can feel. They are our own characters. Nobody from an existing film is copied, by face, body or clothes.

Motion that is keyed from code alone, with even timing, mirrored arms and poses that start and stop together, is not accepted. Neither is plain motion capture: real people move too little to read from a game camera.

## How people look

- **Shapes first.** Each person is one clear shape you know from a black outline: Rosa is round and short, Omar is a barrel on thin legs, Kofi is long and loose, Yuki is a small bent comma. No two adults share a body.
- **Heads and hands are bigger.** An adult is about 5.5 heads tall, a child about 4. Hands are a fifth larger. Necks and ankles are slim.
- **Eyes carry the acting.** Close to twice real size, large iris, wet highlight, thick lids that change shape. Brows are bold forms of their own and can be seen from across a room.
- **Simple surfaces.** Smooth warm skin with soft red at nose, cheeks, ears and fingertips. No pores or photo detail. Hair is a few sculpted locks, not strands. Clothes have thick edges and few big folds.

## How people move

1. **Pose to pose.** Every clip is built from strong key poses with one clear line through the whole body. Recordings give timing and weight, then the poses are pushed well past real, about half as much again.
2. **Anticipation, action, settle.** A move winds up the other way first, goes past its end, and comes back.
3. **Overlap.** Eyes go first, then head, chest, arms, hands. Nothing arrives together. Hair, skirts, aprons, bellies and cheeks drag behind and settle last.
4. **Squash and stretch.** The spine and face stretch in fast parts and squash on contacts, up to a tenth, and volume stays the same.
5. **Timing has contrast.** Quick changes between held poses. A held pose still breathes and drifts.
6. **Arcs, never straight lines.** Never the same on the left and right.
7. **Thought before action.** The eyes change and the brows move before the body does. Every clip has face acting of its own.
8. **Everyone has their own way.** Rosa's cough folds her up and she waves it off. Omar talks with his whole chest. Kofi's arms are always a beat late.

Children are treated with the same care and never made to look adult. Sad things are played softly, not for laughs.

## Sources

| What | From | Terms |
| --- | --- | --- |
| Bodies, faces, ages, skeleton, skin weights | MakeHuman and MPFB asset data | CC0 |
| Body motion | CMU Graphics Lab Motion Capture Database, BVH conversion by B. Hahne | Free for any use, acknowledged in `credits.md` |
| Hair, clothes | Made for this game in Blender | Ours |
| Hard props (pots, spoons, tools) | Made for this game in Sculta | Ours |
| Hands, face, breathing, contact | Made for this game on top of the recordings | Ours |

The raw libraries stay outside this repository. Scripts in `art/blender/people/` read them from a path and write finished `.glb` files.

## Which recording for which clip

Starting points. Watch them and choose the best take, using only the useful seconds.

| Clip | Takes to try |
| --- | --- |
| idle | 40_10, 40_11, quiet parts of 18_08 and 19_08. At least three idles |
| walk, turn | 07_01, 08_01 to 08_03, 16_15, 16_17 to 16_20, 91_29 |
| run | 09_01, 16_41 to 16_44 |
| walk: tired, sad, shy, aching, limping, brisk | 91_10, 91_13, 91_14, 91_20, 91_21, 91_24, 91_22 |
| sit, stand up | 13_01 to 13_06, 14_27 to 14_32, 75_17 to 75_20 |
| pick up, put down | 69_68 to 69_75, 26_09, 80_08 |
| carry | 70_01 to 70_13, 79_89 for holding close |
| chop | 79_10, 80_02 |
| stir | 79_13, 80_16 |
| knead | 80_17 |
| eat | 79_12, 79_42, 80_24, 80_33 |
| drink | 13_09, 14_37, 79_38, 80_40 |
| talk, argue | 18_08 to 18_11, 19_08 to 19_11 |
| wave, point | 13_26 to 13_28, 14_24 |
| shake hands, comfort | 18_01, 19_01, 22_03, 23_03 |
| laugh, cry, sad, cold | 79_70, 80_44, 79_72, 80_45, 79_71, 79_68 |
| farm work | 79_04, 80_05 |
| sweep, wash | 13_23, 79_55, 02_10 |
| pour, give, feed someone, cough, faint, sleep, lie down, wave off | No good take: build from the nearest recorded body motion and hand-key the rest |

## What every clip must pass

1. **Feet.** A planted foot moves less than 1 cm until it lifts, in the clip and at the speed the game walks. Feet never go through the floor.
2. **Hands.** Wherever a hand touches something (knife, spoon, pot handle, bowl, another person's shoulder), it is held there with IK to within 1 cm, fingers closed around it and not through it.
3. **Weight.** Hips lead, the body leans before it steps, heavy things pull the shoulders down. Nothing starts or stops all at once.
4. **Loops.** No visible jump, and no loop shorter than 3 seconds for anything a person does for long. Idles run at least 8 seconds.
5. **Hands and face are alive.** Fingers are never flat or splayed. Eyes blink and look. Chest breathes, faster after running or when ill.
6. **No clones.** Two people doing the same thing start at different points, at slightly different speeds, with their own posture. No arm-swing mirroring.
7. **Clean.** No knee pops, shoulder collapses, candy-wrapper wrists or clothes passing through the body in the poses the game uses.
8. **Layers.** Action + mood + body + reaction. The same walk looks different when tired, happy, old or ill, using the recorded styles above, not only a slower speed.
9. **Joins.** Clips blend in 0.15 to 0.4 seconds with feet in step. Sit, sleep and pick up have proper start, hold and end parts.

## How it is judged

- A measuring script reports foot slide, floor contact, hand gap, loop jump and joint limits for each clip, and fails on the numbers above.
- A contact sheet of 12 frames, front and side, is made for each clip and looked at by eye by someone who did not make it.
- A short video of each clip on an adult, an elder and a child, at game camera distance and close up, goes to the user before the clip set is called finished.
