# Critique rubric

Use for concept images (look prompts), Meshy outputs (props, characters), turntables and district screenshots. Source of truth: art/bible/look-bible.md and spec/04. Review files: `art/reviews/<date>-<subject>.md` with verdict, scores, and specific fixes.

## Scoring
Score each criterion 0-4 (0 fail, 1 weak, 2 acceptable, 3 good, 4 exemplary). Weights apply to the weighted total (max 100).

| # | Criterion | Weight | Test (observable) |
|---|---|---|---|
| 1 | Palette fidelity | 12 | Dominant hues within bible palette; warm area <= 25%; teal only on Clara; no neon. Sample 5 colours; each within about 12 deg hue of a bible role |
| 2 | Value structure | 14 | No region below lum 5% over >2% of frame; lamp pool >= 3x surround; squint test reads 3 values; histogram mid-heavy not crushed |
| 3 | Fog and depth | 12 | >= 3 distinct depth planes; halo on every lit lamp; fog warm near lights, teal away; no uniform wash |
| 4 | Materials | 12 | Brick soot/mortar visible, setts irregular and wet, no tiling visible at 5 m, no plastic sheen, no flat colour planes >10% of frame |
| 5 | Silhouette / readability | 12 | Subject legible as black fill at 128 px; Clara visible at 20 m (contrast >= 1.6:1, rim); props identifiable |
| 6 | Anime touch (restraint) | 8 | Bloom soft, lamps not clipped >2x head; rim/catchlight present; NO outlines, flat fills, chibi proportions |
| 7 | Period correctness | 8 | 1854 objects only: gas, cast iron, setts, sashes; no modern signage, electric, plastic |
| 8 | Composition | 8 | Rule of thirds or intentional centre; leading lines; light bread-crumb in view; no dead-centre tunnel |
| 9 | Originality | 6 | Passes "could a viewer name a TV show?" test; no lookalike hat/coat/hair; no stills reproduced |
| 10 | Production fit (3D/tech) | 8 | Meshy: clean silhouette, plausible scale, tris <= class budget (hero 15k, standard 5k, clutter 1.5k), texture 2K/1K, no floating bits; screenshot: frame time ok, no artefacts |
Weighted score = sum(score/4 * weight).

## Pass bar
- **Concept / prompt output:** >= 70, no criterion below 2, criterion 9 must be >= 3.
- **Meshy output:** >= 75, criteria 4, 5, 7, 10 each >= 3; reject any with melted detail, wrong scale, or broken topology.
- **District screenshot (gate):** >= 80, criteria 2, 3, 4 each >= 3, none below 2; must also close all findings flagged G1-G11 in look-bible section 0 that apply.
- **Auto-fail (any):** outlines or flat cel fills; crushed black >15% of frame; modern object; reproduction of a TV drama look; clipped lamp blobs >2x head; visible tiling at 5 m.

## Review procedure
1. State subject, bible section, and viewing conditions (resolution, camera, time of day).
2. Score each criterion with one evidence sentence.
3. Verdict: PASS / REVISE / REJECT. REVISE lists at most 5 concrete fixes ordered by weighted impact (e.g. "raise ambient to 0.08, add halo volumetric 2.5 to lamps 3-6").
4. Compare to previous round; record delta.
5. Check the checklist from spec/04 look-dev list.
