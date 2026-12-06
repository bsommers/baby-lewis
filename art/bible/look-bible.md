# Fog & Gaslight: Look Bible (W1-V)

Base look from spec/04: photoreal PBR, soft bloom, light anime touch (face ramp, rim, catchlights, painterly haze), no cel outlines, no flat fills, no exaggerated proportions. Originality rule (spec/02): nothing here may resemble *Miss Scarlet and the Duke* or any TV drama.

## 0. Gaps in the first look-dev renders (art/reviews/shots/w1f)
| # | Observed (file) | Spec target | Fix owner |
|---|---|---|---|
| G1 | Walls read as huge flat tan/olive planes under the first storey, brick only in a thin band (street_wide, lamp_close) | brick everywhere, soot, mortar recess, stucco only on ground floors with edge wear | kit materials |
| G2 | Lamps are glowing cubes, evenly spaced, same height, no halo in fog (all) | halos around every lamp, anisotropy 0.6, tapered lantern with glass panes, cross-bar, irregular spacing | props / fog |
| G3 | Fog is a uniform dark blue wash, no layering; distance does not step through 3-4 planes (street_wide) | haze tinted teal-to-amber by distance, fog banks in volumes | env |
| G4 | Image is near-black: ~70% of frame under value 15%; windows are the only mid-values (street_wide, river) | no crushed black, shadows blue-grey `#1B2430`, lit faces and ground pools | grade, ambient floor |
| G5 | Windows are flat orange quads with a cross, no glazing bars, no curtain or interior mapping (street_wide) | 6-over-6 sashes, dirt, interior mapping, some lit warm, most dark | kit |
| G6 | Cobbles: regular grid of identical specular dots; reads as a metal mesh (street_wide, character_mid, river) | irregular granite setts, mud in joints, SSR puddles not dot glints | ground material |
| G7 | River: a flat dark slab with cylinder bollards, no foreshore, no hulls, no skyline (river) | murky Gerstner water, mud, piles, lighters, bridge silhouette | riverfront |
| G8 | Rooflines are straight and identical, no chimneys, no varied heights (all) | chimney stacks, pots, mixed parapet/gable, smoke | kit |
| G9 | Clara is a capsule with an egg head; no teal-coat read against lamps, no rim (character_mid, street_wide) | teal coat, thin rim light, 20 m readability | character (W1-K) |
| G10 | Single flat lighting recipe everywhere; no pools of light, no cast shadows from lamps on walls (all) | warm pools, cool surround, lamp pool value >= 3x surround | lighting |
| G11 | Street is a perfect straight tunnel; no clutter, no puddle sheen, no notices, no laundry (street_wide) | dressing density per district doc, kinks and jetties in the street plan | layout |

## 1. Directions (diverge)
All stay inside the spec look. Hex values are the dominant key/fill/accent.

### D1. Grimshaw Wet Gaslight
- **Mood:** after a rainstorm, the street is a dark mirror. Calm, lonely, romantic, a little uneasy. Moonlit wet streets as Atkinson Grimshaw painted them: a hush with one human figure.
- **Key / colour:** lamp `#FFB45A` pools against cool moon `#7F95B0` ambient on `#1B2430` shadow. Warm-cool ratio 1:3 by area.
- **Fog:** thin and low at street level (density ~0.03), thickening past 40 m into a silver-teal wall; lamp halos tight and bright.
- **Anime tint:** bloom streaks on wet-cobble reflections, soft rim on Clara, painterly haze steps at distance, eye catchlights.
- **Risk:** reads as just "dark and wet"; needs strong silhouettes or it becomes the current near-black render (G4).
- **Frames:** (a) Wide, Broad St from the pump looking north, 24 mm, lamps doubled in puddles, light drizzle, one figure. (b) Medium-low, Clara crossing a court, 35 mm, a single lamp rim-lighting her coat, mist. (c) Close, a gloved hand on the pump handle, 85 mm, lamp bokeh across wet setts, no rain.

### D2. Amber Lantern Tunnel
- **Mood:** cosy dread. The fog closes the world to a few lit metres; every light is a small refuge. Intimate, warm, slightly claustrophobic.
- **Key / colour:** saturated amber `#FFB45A` and `#E08A3A` with deep brown shadows `#2A1A14`, thin cold fill `#2C3B4A`.
- **Fog:** dense (0.06), amber-lit within 8 m, falls to near-black at 15 m; visibility is gameplay.
- **Anime tint:** fat bloom, lens light smear streaks, warm face ramp.
- **Risk:** monochrome orange; loses the teal-grey fog body and the Clara coat contrast.
- **Frames:** (a) Alley mouth, 28 mm, lantern at head height, fog glowing like a lampshade. (b) Pub doorway from outside, 35 mm, warm slab of light on the setts, steam. (c) Over-the-shoulder at a window, 50 mm, candle and a face, fog beyond.

### D3. Pearl Dawn Haze
- **Mood:** the fog at 5 a.m., lamps being put out, the city grey-pink and exhausted. Hope and fatigue; fits pre-case and resolution beats.
- **Key / colour:** diffuse sky key `#C8D0D0`, last lamps `#FFB45A` weak, fill `#6E7F86`, teal accent `#1F5C5A` stands out.
- **Fog:** very high albedo, density 0.04, huge visible depth ramp with 5+ planes of tonal steps; no black anywhere.
- **Anime tint:** clearest here: layered pastel backdrop depth, soft gradients, luminous sky.
- **Risk:** low contrast; lamps stop mattering; can look like a generic grey game.
- **Frames:** (a) Golden Square seen over railings, 35 mm, plane trees as soft silhouettes, a lamplighter's pole. (b) Riverside stairs, 50 mm, low tide, lighters as grey shapes. (c) Two-shot at the print shop door, 50 mm, window light rising, hair strands lit.

### D4. Ink and Chiaroscuro
- **Mood:** noir-leaning thriller. Hard-edged pools of light, deep but never black shadow, pronounced silhouettes. Suspense, confrontation.
- **Key / colour:** single lamp key `#FFB45A` at 8:1 over shadow `#161E2A`, oxblood `#7A1E22` accents on a prop or stain.
- **Fog:** light, shaft-shaped; god-rays through gaps in rooftops; fog mostly visible only inside the light cone.
- **Anime tint:** strong rim light and shadow-side colour (blue-violet) on faces; razor silhouette backlighting.
- **Risk:** drifts to cel-like hard shadows or crushed black; hard to keep ambient floor honest.
- **Frames:** (a) Court, 28 mm low angle, a silhouetted suspect under a lone lamp, beam through fog. (b) Fight, 35 mm, cast shadows twice life size on a wall. (c) Reveal push-in, 85 mm, half-lit face, fog edge.

### D5. London Particular (Sulphur Pea-souper)
- **Mood:** the real thick yellow-green fog of coal smoke. Stifling, sickly, acrid. Strongest "London is a character" and cholera-miasma theme.
- **Key / colour:** fog `#8A8E5C`-to-`#A89A58` sulphur, lamps `#FFC46A` smothered to dim orange discs, shadow `#26261E`.
- **Fog:** extremely dense (0.09); sound and silhouette are the only cues; spot features drop out in under 10 m.
- **Anime tint:** soft colour-grade and haze bloom; face clarity stays high so Clara pops.
- **Risk:** hostile to readability and play; colour can look jaundiced or like a video-game filter.
- **Frames:** (a) Crossing the Strand-like thoroughfare, 35 mm, vehicles as ghosts. (b) Lamp-post at 10 m, 50 mm, disc only. (c) Clara tying a scarf, 70 mm, breath and fog merge.

### D6. Layered Backdrop Haze (anime-film depth)
- **Mood:** story-book London; deep layered rooftops, chimneys, domes in pale tonal steps; wistful, adventurous.
- **Key / colour:** teal-to-amber atmospheric perspective: near `#3A2620`, mid `#4B5A66`, far `#8DA0A8`, sky `#D9B98A` glow low.
- **Fog:** banded, with sharp clear gaps between banks so skyline reads; softly lit from within by lamps.
- **Anime tint:** highest: painted-feel skyline cards, bloom halos with star-glints, cloud-like fog.
- **Risk:** falls toward illustration/diorama and away from photoreal base; backdrop cards can look flat in motion.
- **Frames:** (a) Wapping stairs, 24 mm, St Paul's dome far, lighters near, three haze planes. (b) Rooftop chase, 28 mm, chimney pots, smoke ribbons. (c) Clara on a bridge approach, 50 mm, gas lamp chain going into pink haze.

### D7. Cold Moon Foreshore
- **Mood:** harsh, exposed, uncanny. Low-tide river, frost, moon through thin cloud, mud glistening.
- **Key / colour:** moon `#9DB4D0`, mud sheen `#2E3A36`, a single brazier `#FF8A3A`, sky `#1B2430`.
- **Fog:** low ground-hugging bank 1.5 m deep, clear above it; the moon visible.
- **Anime tint:** moonlit rim, glinting reflections, tiny sparkles on wet mud.
- **Risk:** palette too cold; Soho continuity; weakly suited to interiors.
- **Frames:** (a) Foreshore chain, 24 mm, brazier and mudlark footprints. (b) Wharf edge, 35 mm, fog bank at knee level. (c) Hull-side, 50 mm, Clara crouched examining a body.

## 2. Convergence: recommended pair
**Primary: D1 Grimshaw Wet Gaslight.** It is the spec's own closest reference, supports wet cobbles/SSR/bloom, keeps warm-vs-cool legibility for Clara's teal coat, and is cheap to implement with the planned Godot settings. It also gives clean per-district recipes.
**Secondary (day/pacing variant): D3 Pearl Dawn Haze**, used for morning scenes, print-shop daytime and resolutions, plus a few D4 hard-pool moments for fights and reveals, so the game has tonal range without a second identity. D6's skyline cards and D5's sulphur tint (small amount, riverfront) are borrowed as ingredients, not directions.
Rejected as main looks: D2 (monochrome), D5 (unreadable), D6 (drifts from photoreal), D7 (too cold; use inside riverfront recipes).

## 3. Bible for D1: Grimshaw Wet Gaslight

### 3.1 Palette
| Role | Hex | Use / limits |
|---|---|---|
| Gaslight | `#FFB45A` | lamp heads, lit windows, faces under lamps; max 12% of frame |
| Gaslight deep | `#E08A3A` | lamp pools on stone/brick, brazier edge |
| Fog body | `#6E7F86` | fog albedo, mid distance |
| Haze far | `#8DA0A8` | farthest planes, sky glow |
| Moon fill | `#7F95B0` | directional fill on tops of roofs and wet surfaces |
| Night shadow | `#1B2430` | ambient floor; darkest allowed region is `#12181F` (lum >= 5%) |
| Brick | `#6B3B2E` / `#3A2620` | red / sooted; yellow stock `#8A7650` rare and sooted |
| Stucco | `#A89F8C` (dark `#5C564A`) | ground floors only |
| Slate/roof | `#2B3138` | roofs, wet sheen from moon |
| Thames | `#2E3A36` | water, foreshore mud |
| Iron | `#1E2226` | lamps, railings, pump; edges lifted by rim |
| Clara teal | `#1F5C5A` | the only saturated cool; keep it unique to her and sparingly to her props |
| Danger oxblood | `#7A1E22` | max one spot per frame, under 2% area |
| Paper/ink | `#D8C9A8` / `#14110F` | print shop, notices |
Rule: warm mass total <= 25% of frame; cool/neutral >= 70%; teal appears only on Clara and rare doors/signs.

### 3.2 Value structure and silhouette
- Three-value read: background haze (mid-light, 55-70% lum) > midground (30-45%) > foreground and shadows (10-25%), with lamp pools as 60-90% peaks. Squint test: the street must read as light pool / wall mass / sky haze.
- Clara's silhouette (teal coat, hat or hair) must hold at 20 m in fog: contrast >= 1.6:1 against the surrounding value, rim light on shoulder edge.
- Rooflines vary in height each 6-10 m (gable, parapet, chimney group, dormer). Never more than three identical frontage bays in a row.
- Hero silhouettes (pump, lamp, press, crane, lighter) must be identifiable in pure black fill at 128 px.
- Leading lines: setts, kerb and lamp chain converge on an off-centre vanishing point (rule of thirds); avoid the dead-centre tunnel of G11.

### 3.3 Lighting recipes (starting values; tune in look-dev)
| Scene | Key | Fill/ambient | Fog | Notes |
|---|---|---|---|---|
| Soho street, night | lamps 2000 K, energy 1.2, range 8 m, spacing 18-26 m jittered, volumetric 2.5 | moon dir. light `#7F95B0`, energy 0.06, ambient `#1B2430` | density 0.035, anis 0.6, length 64 | wet 0.7; 3-4 lit windows per 30 m, shop signs; lamp pool about 3x surround |
| Court / alley | one lamp or a window slit at a corner, energy 0.9, range 5 m | low bounce from SDFGI, tint warm from nearest wall | pooling volume density 0.07, height 2 m | clothes lines hide the sky; light lands on a single feature |
| Pub interior | fire `#FF8A3A` energy 2, 3 oil lamps 2000 K, candles; window spill | VoxelGI bounce, dark wood `#2A1A14` | smoke volume, density 0.05, no fog elsewhere | faces warm-lit, back-wall pool; window shows cool street `#2C3B4A` |
| Print shop | north window: cool daylight/moon `#9DB4D0`, energy 1.0 | warm lantern `#FFB45A` at desk, energy 1.0 | dust motes only, density 0.01 | paper is the brightest value; ink black `#14110F`; teal reserved for Clara |
| Wharf, low tide | moon dir. 0.08 + 2 lamps + brazier `#FF8A3A` | `#1B2430` ambient | river density 0.05, ground bank 1.5 m deep, drifting | exposed mud sheen `#2E3A36` with SSR; chains and piles rim-lit by moon |
| Wharf, high tide | lamps reflected in water, ship lantern | same | density 0.05, bank above water 0.5 m | water shows lamp streaks, hull silhouettes, foam at piles |
| Dawn variant (D3) | sky glow `#C8D0D0` | `#6E7F86` | density 0.04 high albedo | lamps dim and warm, no black |

### 3.4 Fog grammar
1. **Three planes minimum.** Foreground detail clear (0-10 m), midground softened (10-35 m), far silhouettes only (35 m+). Tone steps: each plane 8-12% lighter and 6% cooler.
2. **Halo rule.** Every lit lamp has a visible volumetric halo; halo radius about 1.5 m at 15 m view distance. No halo = unlit lamp (gameplay cue).
3. **Banks, not wash.** Use fog volumes: pooling in courts, drifting along river, thinner on main streets; always leave one clearer corridor that points the player.
4. **Fog is warm near lights, teal away from them.** Light scattering tinted by nearest light.
5. **Visibility tiers.** Soho street 45 m, courts 20 m, river 30 m; never below 12 m except scripted.
6. **Movement.** Slow drift 0.05 m/s with noise; breath fog for Clara on cold scenes.
7. **Skyline** only as haze-grey silhouettes on matte cards, 2-3 value steps, chimney smoke at 1-2 spots.

### 3.5 Materials language
- **Brick:** sooted yellow-brown/red mix, recessed mortar (height), rising damp base 1 m, soot streaks under sills/cornices, poster glue ghosts. Gloss rough 0.85 dry / 0.45 wet.
- **Stone setts:** irregular granite, 8-12 cm gaps filled with mud, slight crown to the road, tilted setts; roughness 0.5 dry, 0.15 in puddles (SSR); horse dung and straw in gutters.
- **Iron:** cast, black-green, with worn edges lifted to `#5A6068`; rust at joints only; never chrome.
- **Wood:** damp, dark, swollen; pub oak with hand polish; wharf timber slimy green `#3A4A3A` at waterline.
- **Glass:** dirty, wavy, interior mapping; lit panes slightly overexposed centre-to-edge falloff.
- **Cloth (Clara):** wool with visible weave, damp darkening at hem, teal `#1F5C5A`.
- **Skin and hair:** 3-step ramp at 30%, Kajiya-Kay hair band, rim 0.15, catchlight (spec/04).
- **Water/mud:** dark, short visibility, foam at piles, sheen on mud with footprint decals.
- Wetness uniform 0.6-0.8 at night, 0.3 at dawn.

### 3.6 Composition rules
**Third-person exploration (boom 3.2 m, shoulder 0.45 m, slight low angle):**
- Clara fills 18-28% of frame height; head sits on upper third; lead room toward travel direction.
- Keep the next lamp or lit window within the forward 40 degrees (a "light bread-crumb" every 20-30 m).
- No flat wall faces behind Clara; always an angled facade, railing, or cart to create depth. Lens 35 mm equivalent, FOV about 60.
- Camera keeps a lit-edge on Clara: if rim vanishes, add a rim assist light (energy 0.4) attached to camera.
**Dialog (authored):**
- Two-shot 50 mm eye-level; OTS reverse 70-85 mm with the listener at 30% of the frame edge-blur; push-in 1.0 -> 1.15x over 6 s.
- DOF on eyes; background becomes lamp bokeh (warm discs) which is the main anime tint moment; key light 45 degrees warm, cool fill from fog side; catchlight visible.
- Never dialog in pure silhouette; faces at lum >= 35%.
**Combat (4.5 m boom):** frame both fighters plus one light source and one wall; shadows cast on wall 1.5x for drama (D4 allowances).
**Chase:** lower camera, FOV +8 on sprint, lamps as rhythm.
**Test every shot with the checks in art/reviews/README.md.**

### 3.7 Signature motifs
1. Lamp halo chain converging into fog (never evenly spaced).
2. Lamp reflections in puddles, doubled.
3. Teal coat against amber and grey.
4. Pasted cholera notices and chalk marks catching the light.
5. The pump handle and the river as threads of the plot.
6. Press ink and paper, ink-black hands, hanging proofs.
7. Breath, steam, pipe smoke merging with fog.
8. Light spill from a doorway across wet setts.

### 3.8 Do / Don't
**Do:** soft bloom; teal-to-amber haze; real brick/cobble irregularity; clutter at doors and kerbs; one saturated accent per frame; shadow colour blue-grey; face clarity; layered depth; period-correct objects (gas, not electric; no street-name modern signs).
**Don't:** cel outlines, flat fills, chibi proportions, crushed black, pure white lamps larger than 2x lamp head, uniform lamp spacing, cube lanterns, emissive cartoon windows, tiling visible at 5 m, neon-teal, modern objects, anachronistic hats or tight-lacing exaggeration.

### 3.9 Originality rule
- No reproduction of any frame, set, costume, hair or colour script from *Miss Scarlet and the Duke* or any TV drama; no stills used as reference; use paintings (Grimshaw), period photos and anime backgrounds for mood only.
- Distinctiveness checks: Clara's teal coat + Soho print-shop identity, the "Cole's Wharf" riverfront, motif set above.
- Critique pass must answer: "Could a viewer name a TV show from this frame alone?" If yes, redesign (change palette emphasis, silhouette, signage language and landmark).
- No shared character names, no lookalike silhouettes (hat shape, coat cut, hair arrangement) to known TV leads.
