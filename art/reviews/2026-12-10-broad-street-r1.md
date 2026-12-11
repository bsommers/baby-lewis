# Broad Street block (round 1, 0 credits)

Sheet: `broad-street-r1/sheet.jpg` (start, pump corner, from above, court and pub). All from `main.tscn`.

**Verdict: playable first block.** Not yet scored against the district screenshot gate (80).

In: 64 m of street built from `game/data/districts/soho_broad_street.json`; shopfronts, pub, shut shops with lime crosses, brewery gate, a court with laundry, a side street with the pump, notices, clutter, railings, gas lamps (one dead), fog banks, solid collision.

Look-dev gaps from the look bible: addressed G1, G2, G4, G5, G6, G8, G11; partly G3 (fog layers are faint) and G10 (lamp pools are weak on walls). G7 (river) is not part of this block.

Measured: 5.6 ms GPU median, 6.7 ms p95 at 2560x1440 on an RX 7900 XTX; 1,404 draw calls.

Open:
1. Round 2 (0 credits) added `worn_surface.gdshader`: wood grain, board seams and peeling paint on shopfronts, doors and shutters; stucco with damp, craze and spalling to brick; streaked stone; cracked paving flags on the pavements. Still missing: posters beyond the six notices, and the effect is subtle at street distance.
2. Shop interiors are uniform amber with silhouette stock.
3. Round 3 (0 credits) added chimney smoke (GPU particles on ~45% of stacks), camera-following drizzle (1,500 streaks) and three more fog banks (street-level at both ends, high haze). Smoke and rain are deliberately faint. Still missing: people, sound. Frame time not re-measured since round 1.
4. The pump, barrels and sacks are simple shapes; hero props are phase P2.
5. Round 4: the far end is now a lit pub ("THE LAMB") on the corner with a dark lane either side, each closing on a blind house with a lantern (ground extended 10 m for the lanes). The lanes are very dark and not yet walkable for any purpose; the near end (behind the spawn) is still two blind parapet houses.
