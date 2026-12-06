# Clara Meshy image-to-3D, round 1 (2026-12-06, 45 credits)

Inputs: `art/concepts/clara/clara_sheet_{front,side_profile,back}.png` (side_profile is the right half of the side sheet).

| Option | Task id | Settings | Credits | Files |
|---|---|---|---|---|
| 1 rig-ready | `01a24cef-1084-756c-8d1a-84e7814fdb63` | image-to-3d, front view only, meshy-t2.5 smart topology 15k tris, texture meshy-n1, T-pose | 15 | `clara_opt1_t25_n1.glb`, `_base_color.png`, `clara_opt1_preview.png` |
| 2 detail | `01a24cef-221b-733c-b5b4-abfc313a39e3` | multi-image-to-3d, 3 views, meshy-7.1 + meshy-7 texture, PBR, 2K | 30 | `clara_opt2_71_multi.glb` (46 MB), `clara_opt2_71_multi_textures/`, `clara_opt2_preview.png` |

## Review (previews only, not yet viewed in Godot)

- Both read as Clara (teal redingote, scalloped pelerine, mustard lining, satchel, boots).
- Neither reaches the concept sheet's quality yet: textures are softer and painted-flat, face detail is lost, trim is less crisp.
- Option 1 is a clean T-pose with a single satchel: best rigging base. Option 2 has more detail but a duplicated satchel at the hip and an A-pose.
- Not yet used by the game; the procedural Clara (`game/`) is still the in-game character.

## To reach concept-art quality (needs credits, not yet spent)

1. Retexture option 1 with meshy-7 at 4K/8K PBR guided by the front concept image (10-15 credits).
2. Or re-run option 2 with `geometry_resolution` 2k (+5) and 4K textures, with the duplicated bag fixed by cropping the back view.
3. Then rig (5), review in the Godot reel, score with the concept rubric (`art/reviews/README.md`).
