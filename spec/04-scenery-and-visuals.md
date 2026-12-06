# 04 — Scenery and visuals

## The look in one sentence
**Photoreal materials and lighting, lit like a painting. The highlights bloom soft, faces and edges carry a light anime clarity, and the fog does half the composition.**

Think of a photoreal base (PBR, physically sensible light levels, real textures) pushed toward the cinematic. Three anime-adjacent touches sit on top:
1. **Soft highlight bloom.** Low threshold, wide radius, slightly warm. Gas lamps and wet reflections glow.
2. **Character readability.** A thin, soft rim light and slightly flattened shading on faces (a ramp-softened diffuse term on skin only). Hair gets anisotropic highlights. Eyes are a little larger and brighter than strict realism, within the realistic model, not chibi.
3. **Painterly air.** A colour-graded atmosphere with distance haze tinted teal-to-amber, gentle chromatic softness at the edges, and no harsh black crush.

What we **don't** do: cel-shaded outlines, flat colour fills, or exaggerated proportions.

## Palette
| Role | Colour | Use |
|---|---|---|
| Gaslight | `#FFB45A` (≈2000 K) | lamps, windows, faces lit by lamps |
| Fog body | `#6E7F86` | volumetric fog albedo, distance haze |
| Night sky / shadow | `#1B2430` | ambient fill and the fog's shadowed side; never pure black |
| Brick | `#6B3B2E` → `#3A2620` (sooted) | London stock brick, mostly soot-darkened yellow-brown, some red |
| Thames | `#2E3A36` | water, foreshore mud with greenish sheen |
| Accent (Clara) | deep teal coat `#1F5C5A` | the heroine reads against warm lamps and grey fog |
| Danger | desaturated oxblood `#7A1E22` | used sparingly |

## Districts (slice)
### Soho: Broad Street and around
- Narrow three- and four-storey Georgian/early-Victorian terraces in soot-black brick with stucco ground floors, sash windows and shop fronts with painted signage. Iron railings and area steps go down to basements.
- **Broad Street pump** at the junction (the hero landmark). Golden Square has plane trees and iron railings. The Poland Street workhouse wall. Brewery (the Lion Brewery) gates. Courts and alleys barely wider than shoulders.
- Ground: granite setts, mud, straw and horse dung in the gutters, puddles, cellar flaps.
- Life: a few lit windows, laundry lines across courts, notices about the cholera pasted on walls, a closed shop with a lime-wash cross.

### Thames riverfront: a Bankside/Wapping hybrid wharf (fictional "Cole's Wharf")
- Tall warehouses with loading doors and jib cranes (wooden), timber wharf decking, river stairs going down to the foreshore. Moored lighters and Thames sailing barges, rope, crates, barrels and sacks.
- Low tide: mudflats, mudlarks' tracks, exposed chains and timber piles. The tide is a gameplay state, low or high.
- Distant silhouettes in fog: Southwark Bridge (iron), church spires and St Paul's dome as a matte backdrop.
- Light: few lamps, a ship's lantern, a brazier on the wharf, and the moon diffused through fog.

## Lighting and atmosphere (Godot 4.7)
| Feature | Setting (starting point; tune with look-dev) |
|---|---|
| Renderer | Forward+ |
| Volumetric fog | enabled; density 0.035 (Soho) / 0.05 (river); albedo fog body colour; anisotropy 0.6 (forward-scatter halos around lamps); length 64 m; detail spread 0.8; temporal reprojection on |
| Fog volumes | `FogVolume` boxes/ellipsoids with a 3D noise density texture: drifting banks along the river, pooling in courts, thinner on main streets |
| Gas lamps | `OmniLight3D`, 2000 K, energy ~1.2, range 7–9 m, `light_volumetric_fog_energy` 2.5, soft shadows only on the nearest ~12 lamps (shadow budget), slow flicker (noise, ±4%) |
| Moon/sky | `DirectionalLight3D`, very low energy, cool blue, shadows on (4 cascades, 60 m), mostly hidden by fog |
| GI | SDFGI (outdoor districts), VoxelGI baked for interiors; ambient never below the night floor |
| Reflections | SSR on (wet cobbles, puddles, river); ReflectionProbes for interiors |
| AO | SSAO, soft; SSIL on |
| Tonemap | AgX (or ACES if AgX reads too flat), exposure ~EV100 -1 to 0 for night, white 6 |
| Glow (bloom) | enabled; levels 2–5; intensity 0.9; strength 1.1; bloom 0.08; blend Softlight→Additive tune; HDR threshold 0.9; hdr_scale 2 |
| Colour grade | 3D LUT (`look/victorian-gaslight.cube`): lift shadows toward `#1B2430`, warm highlights, slight desaturation of mid-greens |
| Post (custom) | soft vignette, very light film grain, edge chromatic softness (≤0.6 px), optional subtle "light smear" streaks on lamps in cinematics |
| DOF | off in gameplay, on in dialog/cinematics (focus on speaker's eyes) |

### Character shading (the anime tint)
A `ShaderMaterial` built on the standard PBR shader, used only on characters:
- Skin diffuse goes through a soft 3-step ramp blended 30% over physical Lambert, so faces read clean in fog.
- Fresnel rim, 0.15 intensity, tinted by the nearest light colour, so silhouettes separate from fog.
- Hair gets a Kajiya-Kay anisotropic highlight band.
- Eyes get an emissive catchlight term (tiny) so eyes read at distance in dark scenes.
- No outlines.

## Wetness and grime system
- Global `wetness` uniform 0–1 drives the roughness drop and darkening on cobbles, brick base and roofs; a puddle mask (vertex colour or decal) does the rest.
- Decals for soot streaks under windows, posters, chalk marks, horse dung and blood (case-specific).
- Puddles reflect lamps (SSR plus a planar fallback for hero shots).

## Water
The Thames uses a custom water shader: dark, murky, low-amplitude Gerstner waves, foam at piles and hulls, depth fog (very short visibility), lamp reflections via SSR, and mudflats with a wet sheen and footprint decals. Tide level is a single uniform plus a collision swap.

## Sky and distance
Fog hides most of the sky. A matte backdrop (a cylinder or card set) carries the skyline silhouettes: spires, the dome, chimney stacks with smoke. Generate it with `scenery.backdrop-gen`, or paint it once and keep it in the asset library.

## Look-dev reference board
`spec/ref/` (to be gathered by the owner): reference images for period fog, Atkinson Grimshaw paintings (public domain; moonlit wet streets and docks are the closest single reference for the look), 1850s photos of Soho and the riverside, and anime film backgrounds with soft lamplight. **Use these only for mood and colour.** Don't reproduce any single image, and use no stills from TV dramas.

## Look-dev checklist (screenshots, gated in `13`)
- [ ] Fog reads as volume (halos around every lamp; depth layering visible 3–4 planes deep).
- [ ] No pure-black regions; shadows are blue-grey.
- [ ] Wet cobbles show lamp reflections without mirror-like artefacts.
- [ ] Clara reads against the background at 20 m in fog (rim plus teal coat).
- [ ] Brick shows soot, mortar recess and variation; no obvious tiling at 5 m or at 40 m.
- [ ] Bloom is soft, not blown out; lamps don't clip to white blobs larger than ~2× the lamp head.
- [ ] Faces in dialog close-ups: soft, clean, expressive, no plastic sheen.
