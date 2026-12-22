# Clara, Meshy model in the game (round 4, 0 credits)

Sheets in `clara-meshy-r4/`: `clips.png` (shared clips, springs settled), `faces.png`, `in-game.png` (`main.tscn`: idle, side run, sprint, forward).

**Verdict: in the game as the player.** Still short of the concept art.

Done: coat spring chains and sockets; 25 face shapes with a split mouth; wired into `player.tscn` (locomotion blend by speed, roll retimed to the dodge).

Fixed on the way, both also affecting the procedural Clara: sockets never bound to their bones; the AnimationTree never left `Start`, so nothing played until `travel()` was called.

Corrects r2 and r3: they called the procedural Clara the in-game character. The playable scene only had a placeholder capsule.

Open:
1. The grey underskirt turns angular when she runs (it follows the leg bones; only the coat has springs).
2. Mouth interior is flat dark with no teeth; expressions are subtle at gameplay distance.
3. No finger bones.
4. Hem edges jagged, braid trim flat, ponytail instead of the concept's bun.
5. Nothing drives speech yet.

Later the same day: the three hair holes are closed and she blinks every 2 to 6 s (`ClaraBlink`). Checked on the local machine (build machine unreachable).

Jump and fall added later: UAL `Jump_Start` (trimmed), `Jump` loop, `Jump_Land` (trimmed); sheet `clara-meshy-r4/jumps.png` (top: standing, bottom: running).

Skirt fix (open item 1): the skirt is one shell of large triangles with no legs under it, so it is now weighted by position (hips, thighs, coat spring chains; no shins above the hem). Sheet `clara-meshy-r4/skirt.png` (top: standing jump, bottom: running). Trade-offs: the coat swings much less than before (spring share 0.75 to 0.25), and a small flat flap of petticoat still shows by the front boot in some running frames. Separate eight-bone skirt springs were tried first and tore the hem into spikes. Checked on the local machine (build machine unreachable).

2026-12-21 skirt weights again: `clara-meshy-r4/skirt-2026-12-21.png` (top: before, bottom: after; idle, walk, jog, sprint, crouch, back). 91 hem and lining vertices were taken for stocking and tied to the shins, which pulled out the flaps; boots and stockings are separate shells, so the whole skirt shell is now cloth. The front follows the thigh more, the left-to-right blend is wider. Trade-offs: the hem flares higher in the jog and crouch, and at full sprint the stocking top still shows slightly in front of the hem.
