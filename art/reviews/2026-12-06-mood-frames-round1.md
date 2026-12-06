# Mood frames: first round (2026-12-06)

Subject: ten `meshy_text_to_image` previews (nano-banana, 16:9, 3 credits each, 30 total; balance 936 to 906). Prompts in `art/prompts/look/`. Images in `art/reviews/shots/moods/`. Direction under test: D1 Grimshaw Wet Gaslight, with D3 Pearl Dawn Haze for frame 08.

Method: scored against the rubric in `art/reviews/README.md` (criterion order and weights as listed there). Reviewer: Claude (Sonnet 5.5), one pass over each image at full resolution. No automated luma/histogram check was run, so criteria 1 and 2 are visual estimates. These are 2D concepts, so criterion 10 is read as 'will this guide 3D work'.

## Summary

| # | Frame | Score | Verdict |
|---|---|---|---|
| 01 | Soho pump wide (D1) | 78 | PASS |
| 02 | Clara under a lamp | 64 | REVISE |
| 03 | Court with laundry lines | 78 | PASS |
| 04 | Pub interior | 68 | REVISE |
| 05 | Print shop | 72 | REVISE |
| 06 | Wharf at low tide | 78 | PASS |
| 07 | Wharf at high tide | 75 | PASS |
| 08 | Dawn Golden Square (D3) | 73 | PASS |
| 09 | Chiaroscuro reveal | 78 | PASS |
| 10 | Dialog over-the-shoulder | 73 | REVISE |

Mean 74. Pass bar for concept output: 70, no criterion below 2, originality at least 3.

## Overall
- D1 and D3 hold up. Frames 01, 03, 06, 07, 08 and 09 are usable lookdev references now. 04, 05, 02 and 10 need one more pass.
- Common issues across frames: moon or lamp light too hard-edged, floor shadows close to black, setts too cobble-like, and nano-banana adds a black border or floating sparks unprompted. Add 'full-bleed, no border, no floating particles' and 'flat-topped granite setts' to `style_suffix.json`.
- Anime touch is the hardest dial. 02 is too far, 10 too far the other way. Target the middle: realistic proportions, soft skin, brighter eyes and catchlights.
- Originality: no frame reproduces a known show. The inspector bowler in 10 should become a soft hat.
- Next: re-roll 02, 04, 05, 10 after a prompt tweak (about 12 credits) and move to Clara's concept sheet.

## 01 Soho pump wide (D1): 78, PASS
Scores (1-10): 3 3 4 3 3 3 3 3 3 3

Strongest frame. Three fog planes, halo on every lamp, wet setts, cholera notice, distant cloaked figure, warm windows against teal.

Fixes, by impact:
1. Moon is huge and flat white: shrink to ~1/3 and warm it slightly so it does not outshine the lamps.
2. Setts read as rounded cobbles: ask for flat-topped granite setts with tight joints.
3. Terrace brick is plain at distance; keep soot streaks and mortar in the real material.

Use: Reference for D1 value structure and fog layering.

## 02 Clara under a lamp: 64, REVISE
Scores (1-10): 3 3 3 2 3 2 2 2 3 2

Face and teal coat read at once, with lamp bokeh and rim. The anime touch is too heavy.

Fixes, by impact:
1. Eyes are much too large and the skin is airbrushed; the bible calls for realistic proportions with only soft clarity.
2. Coat is a modern double-breasted cut with a wide-brim hat: use the approved redingote with short pelerine, split tails and a small bonnet or hat.
3. Dead-centre, front-on frontal pose; use a 3/4 walking pose off the thirds.
4. Hem is out of frame: show the 12 cm hem lift and wet skirt.

Use: Use only for the face-softness and bokeh target. Do not use as the character reference.

## 03 Court with laundry lines: 78, PASS
Scores (1-10): 3 3 3 4 3 3 3 3 3 3

Excellent brick: soot, mortar, irregular. Open door gives the brightest value and a warm pool on wet setts. Knee-high fog and teal end of court work.

Fixes, by impact:
1. Add one more warm cue in the mid-distance to link door and far end.
2. Crates and barrel are slightly clean: add soot and damp stains.

Use: Reference for court kit pieces (laundry lines, open door pool).

## 04 Pub interior: 68, REVISE
Scores (1-10): 2 3 3 3 3 2 3 3 3 2

Cosy and period-plausible: fire, beer engine, settle bench, tankards, oil lamps, cool blue windows.

Fixes, by impact:
1. Black letterbox border is baked into the image: crop it and re-prompt with 'full-bleed, no border'.
2. Warm share is above 25 percent. Cool the ceiling and far wall; keep warm to fire and lamps.
3. The woman has red hair and a broad smile: Clara is dark-haired and guarded. Remove her or restyle.
4. Faces are a little cartoonish; sit them further from camera or into shadow.

Use: Good set dressing list. Re-roll for interior lookdev.

## 05 Print shop: 72, REVISE
Scores (1-10): 3 3 2 3 3 3 3 3 3 3

Lantern lights the paper (brightest value), hanging proofs, type cases, teal coat on a hook, dust motes. Press is a convincing cast-iron form.

Fixes, by impact:
1. Hand on the press bar fuses into the lever: anatomy fault. Remove the hand or fix it.
2. Fog and depth are weak: the room is one flat plane; add a back-room opening with a haze layer.
3. Cool window light is too uniform teal; add a warm bounce from the lantern on the nearby wall.

Use: Keep as composition reference; re-roll for the hand.

## 06 Wharf at low tide: 78, PASS
Scores (1-10): 3 3 4 3 3 3 3 3 3 3

Three haze planes (bridge, spires, shore), glistening mud, chains and piles, jib crane silhouette, brazier as the only warm accent.

Fixes, by impact:
1. Skyline spires are Gothic cathedral spikes: swap for Thames-side church spires and warehouse chimneys.
2. Boats read as rowing skiffs: ask for flat-bottomed lighters.
3. Moon disc is a hard circle; soften it.

Use: Reference for riverfront palette (D1) and depth planes.

## 07 Wharf at high tide: 75, PASS
Scores (1-10): 3 3 3 3 3 3 3 3 3 3

Black water with lamp streaks, foam at piles, ship's lantern, warehouse door with warm slice of light, woman in teal at the quay edge.

Fixes, by impact:
1. Water is dark but reflections are sparse: extend lamp streaks to the foreground.
2. Knee-height fog bank is missing on the quay: add it.
3. Distant lamp is tiny and has no halo: bigger halo.

Use: Reference for night water mood.

## 08 Dawn Golden Square (D3): 73, PASS
Scores (1-10): 3 3 3 3 3 3 3 2 3 3

Pearl-grey haze with pink glow, plane trees, lamplighter with pole, last lamps dim amber, no black shadows. Matches D3.

Fixes, by impact:
1. Railings fill the foreground and wall off the scene: use a lower, thinner section or shoot through a gate.
2. Pavement is flat and a little glassy; add grit and edge damp.
3. Add a visible lamp halo on the farthest lamp.

Use: Reference for D3 day palette.

## 09 Chiaroscuro reveal: 78, PASS
Scores (1-10): 3 3 3 3 4 3 3 3 3 3

Silhouetted figure under one lamp, beam shafts in fog, blue-violet shadow not black, oxblood stain on lit brick. Top hat points to Slade.

Fixes, by impact:
1. Lamp beam is a hard spotlight cone, unphysical: soften the edge and let the glow wrap the post.
2. Stain looks sprayed and drips are tidy: use a dried splash with soot over it.
3. Foreground setts fall to near black: lift the shadow floor.

Use: Reference for reveal beats; keep the one-lamp rule.

## 10 Dialog over-the-shoulder: 73, REVISE
Scores (1-10): 3 3 3 3 3 2 3 3 3 3

Best face frame: natural skin, catchlights, warm key with cool fog fill, lamp bokeh discs. This is the face-realism target.

Fixes, by impact:
1. Anime touch is almost absent: lift eye brightness a little and soften skin gradient.
2. Floating orange sparks read as embers or noise: remove.
3. The foreground man wears a bowler: we switched the inspector to a soft hat.
4. Bonnet is fine for a crowd member; Clara's headwear is separate.

Use: Use as realism ceiling for dialog close-ups.

# Round 2 re-rolls (2026-12-06)
Frames 02, 04, 05, 10 re-generated with the updated `style_suffix.json` (full-bleed, no particles) and per-frame fixes. 12 credits (balance 906 to 894). Files are `*_r2.png` next to the originals. Visual estimates only; no automated luma check.

| # | Frame | Round 1 | Round 2 | Verdict |
|---|---|---|---|---|
| 02 | Clara in the street | 64 | about 78 | PASS |
| 04 | Pub interior | 68 | about 74 | PASS with crop |
| 05 | Print shop | 72 | about 76 | PASS with crop |
| 10 | Dialog close-up | 73 | about 74 | REVISE (hat only) |

- **02:** Large gain. The approved costume came through: teal redingote, short pelerine, split tails over a dark-grey skirt, small bonnet, hem off the ground. Proportions are realistic with a light anime softness in the eyes; three-quarter pose on the left third. Remaining: lamp is dim and there is no strong shoulder rim; setts are still cobble-like even with the new wording. Use as the costume and face reference for W2-A0.
- **04:** Warm share is now fire and lamps only, the room is cool, Clara-like woman is dark-haired and guarded, patrons are in shadow, brass beer engine and pewter read well. The thin black bars at top and bottom came back despite the prompt: crop them in post. Fire is slightly clipped.
- **05:** Hand anatomy fixed, back-room doorway adds a haze plane, lantern bounce warms the brick, teal coat on the hook. Bars again: crop. Dust motes now read as snow; fine at this size.
- **10:** Face, catchlights, bokeh and teal haze are good, no stray sparks, and the anime/real balance is closer to target. The foreground man is still in a bowler even though the prompt asked for a soft felt hat: the model ignores hat type. Next time use "soft brimmed felt hat, no crown dent" in a simpler prompt, or accept it as a background figure since the inspector is not yet designed in images.

## Prompt lessons for the library
- `no border or letterbox` is only partly respected (2 of 4 frames still show bars). Plan to crop frames to 16:9 inner area in post.
- Costume detail written as garment parts (pelerine, split tails) worked well; adjective-only descriptions drift.
- Hat styles are unreliable in nano-banana; for character sheets use `nano-banana-pro` (9 credits) or image-to-image from the 02_r2 frame.
