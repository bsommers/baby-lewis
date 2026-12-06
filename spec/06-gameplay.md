# 06 — Gameplay

## Moment-to-moment
| Mode | Verbs | Camera |
|---|---|---|
| Explore | walk/run/sprint, vault, climb, talk, examine | over-shoulder explore |
| Examine | rotate object, zoom, mark detail → clue | close-up orbit |
| Dialog | choose line, **press** (push on a statement), **present evidence** (contradict with a clue) | authored shots |
| Deduction | link 2–3 clues/facts on the board → deduction; wrong links cost "composure" (no fail state, but the hint gets weaker) | 2D overlay over a blurred scene |
| Brawl | light/heavy strike, shove, grab, counter (timed), dodge, improvised weapons (bottle, chair, oar) | combat wide |
| Chase | sprint, vault, slide under, shoulder through crowds, shortcut choices | chase cam |
| Tail / stealth | keep distance, break line of sight, hide in crowds or doorways; suspicion meter | explore cam, lower |

## Investigation design rules
- Every clue has **one physical location**, a **casebook text** and a **tag** (who, what, where, when, how, why).
- Deductions need 2–3 inputs, and at least one must come from dialog or examination, not just pickup.
- The case graph must be **solvable by more than one route** for each critical deduction. `mystery.validate` enforces at least 2 independent routes to every fact that gates progress.
- No pixel hunting: clue spots shimmer faintly when Clara is within 2 m and *looking*. The "Keen Eye" toggle shows them at 6 m.
- **Composure** replaces a fail state. Wrong accusations or presentations lower it. At zero, the suspect walks out and you take the longer route (another witness). There is no game over.

## Combat (light brawler)
Built on `combat3d` frame data (JSON). Clara is not a fighter. She wins by counters, environment and dirty tricks.
| Move | Startup | Active | Recovery | Notes |
|---|---|---|---|---|
| Jab | 6f | 3f | 10f | chainable ×2 |
| Cross | 10f | 4f | 16f | stagger |
| Shove | 8f | 4f | 14f | pushes into props/water |
| Counter | window 8f after enemy active starts | — | — | parry + throw; the core skill |
| Dodge | 3f | i-frames 4–14f | 8f | |
| Improvised | 14f | 6f | 22f | breaks the item |
Enemies telegraph with a lamp-glint on the weapon or a shoulder dip. Max 3 attackers active; the others circle. Environmental finishers: into the river, over railings, into barrels.

## Chase
- Runner AI follows an authored spline with branch points. Obstacles (carts, crowds, laundry) slow both.
- Clara can take shortcuts the player discovers: alleys, roofs over the print shop, the river stairs.
- Lose condition: distance > 40 m for 6 s. The suspect then shows up later at a known haunt, so the story continues.

## Progression
No XP grind. Clara gains **notebook techniques** from story beats: Keen Eye, Steady Hand (lockpick timing), Street Talk (cheaper presses), Counterpunch (wider counter window).

## Controls (default)
| Action | KB/M | Pad |
|---|---|---|
| Move / camera | WASD / mouse | LS / RS |
| Sprint | Shift | L3 |
| Interact / examine | E | A / ✕ |
| Light / heavy | LMB / RMB | X / Y |
| Counter | Space (timed) | B / ○ |
| Dodge | Alt / C | RB |
| Casebook | Tab | View |
| Deduction board | Q | Menu → board |

## Accessibility
Subtitles (on by default, speaker names coloured), hold-to-toggle for every hold input, a counter-timing assist, high-contrast clue shimmer, motion-blur off by default, and a fog-density slider that clamps to a minimum for readability.
