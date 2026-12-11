# Broad Street block (round 1, 0 credits)

Sheet: `broad-street-r1/sheet.jpg` (start, pump corner, from above, court and pub). All from `main.tscn`.

**Verdict: playable first block.** Not yet scored against the district screenshot gate (80).

In: 64 m of street built from `game/data/districts/soho_broad_street.json`; shopfronts, pub, shut shops with lime crosses, brewery gate, a court with laundry, a side street with the pump, notices, clutter, railings, gas lamps (one dead), fog banks, solid collision.

Look-dev gaps from the look bible: addressed G1, G2, G4, G5, G6, G8, G11; partly G3 (fog layers are faint) and G10 (lamp pools are weak on walls). G7 (river) is not part of this block.

Measured: 5.6 ms GPU median, 6.7 ms p95 at 2560x1440 on an RX 7900 XTX; 1,404 draw calls.

Open:
1. Surfaces are flat colour apart from brick and setts: no wood grain, stucco wear or posters beyond the six notices.
2. Shop interiors are uniform amber with silhouette stock.
3. No people, sound, smoke from chimneys or drizzle.
4. The pump, barrels and sacks are simple shapes; hero props are phase P2.
5. The ends of the street are blind house fronts.
