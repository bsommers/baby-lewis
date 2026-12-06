# Cast bible - index, lineup and approval

Files: `clara.md`, `inspector_hale.md`, `mrs_okafor.md`, `finn.md`, `slade.md`, `thugs.md`, `crowd.md`. Prompts: `art/prompts/characters/<id>.json`. All characters are original; no likeness, costume signature or name echo of any other show.

## Cast lineup (relative heights, to scale, 7.5 heads unless noted)
| id | Height | With hat/hair | Silhouette word | Key colour |
|---|---|---|---|---|
| slade | 1.78 m | 1.96 m (top hat) | thin chimney | black-green `#1E2623` |
| inspector_hale | 1.82 m | 1.96 m (bowler) | tall rectangle | charcoal-brown `#3D3A38` + ochre `#A07A2E` |
| thug_a / thug_b | 1.80 / 1.74 m | cap +5 cm | flat-cap barrel | oxblood `#7A1E22` / grey-green `#5C6256` |
| clara | 1.68 m | bun +3 cm | fitted flare with "T" shoulders | teal `#1F5C5A` |
| mrs_okafor | 1.62 m | headwrap +6 cm | wide A-triangle | plum `#5A3A55` + indigo `#2E3B6B` |
| finn | 1.45 m | hair +4 cm | small slouching sack | olive-khaki `#6B6A4A` |

Colour-key strip (left to right in the lineup sheet): `#1E2623` `#3D3A38` `#7A1E22` `#1F5C5A` `#5A3A55` `#6B6A4A`, fog `#6E7F86` as the swatch background. Teal is reserved for Clara; oxblood for enemies; plum for Okafor.

## Silhouette test (pass/fail)
1. Render all six as flat black fills at 256 px height on a fog-grey `#6E7F86` card, then at 30 m in the engine.
2. Five blind viewers name each of the five named characters (Clara, Hale, Okafor, Finn, Slade) from the fill alone; >= 4/5 correct for each, no two confused.
3. Fill pixel-area ratios: Okafor widest at the hips, Hale widest at the shoulders, Slade narrowest and tallest, Finn smallest, Clara a waist indent plus tail flare.
4. Crowd test: 20 crowd figures plus Clara at 30 m in fog, Clara found in < 2 s.

## Consistency rules
- Every character is built from our own three-view sheet (front/side/back from the same `desc` text in the JSON); never from text alone.
- Same outfit, colours (hex in the bible), and proportions across the three views; a view that adds or drops hats, buttons, props or changes the coat length is rejected.
- Face: idealised only for Clara; character faces for the rest (spec 05). Eyes ~8% larger on young cast.
- No outlines, no cel shading; the shader handles the soft anime tint.
- Cloth that moves (coat tails, pelerine, skirt, shawls, strands) is a separate skinned mesh with named bone chains; no baked cloth.
- Palette stays inside the spec 04 table; Clara never wears oxblood, crowd never wears teal/plum/oxblood/ochre scarf.
- Every sheet is stored in `assets/concepts/<id>/` with its prompt and seed; no real-person likeness.

## Approval checklist for W2-A0 (per character, all must be ticked)
- [ ] Three views present and consistent (outfit, colours, props, proportions).
- [ ] Silhouette test passed (see above).
- [ ] Height and head-count match the lineup table.
- [ ] Hex colours match the bible within a visible tolerance; palette rules obeyed.
- [ ] Signature details visible: Clara (missing button, ink fingers, hatpin, satchel), Hale (ochre scarf, bowler), Okafor (headwrap, apron, keys), Finn (jacket over hands, bare muddy feet), Slade (frayed cuffs, cane), thugs (oxblood waistcoat vs grey-green, weapon glint).
- [ ] No likeness or costume echo of any other show; no modern items.
- [ ] Faces readable at 256 px head crop; expressions list implementable.
- [ ] Cloth panels separable; bone budget estimate within spec 05.
- [ ] Prompt JSON validates and the animation list matches spec 05.
- [ ] Owner sign-off recorded before any Meshy credits are spent.
