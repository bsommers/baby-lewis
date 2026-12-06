# 05 — Characters and animation

## Cast (slice)
All characters are original. Historical figures appear only as background references (newspaper names, a glimpse of Dr Snow's notice). None is playable and none is defamed.

| ID | Name | Role | Look notes |
|---|---|---|---|
| `clara` | Clara Vane, 26 | Heroine. Print-shop compositor and anonymous crime writer | Deep teal wool coat over a practical dark-grey day dress (shorter hem for movement, laced boots), ink-stained fingers, chestnut hair pinned up with loose strands, a small satchel (notebook, pencil, a hatpin she uses as a lockpick). Expressive brows. |
| `inspector_hale` | Inspector Tobias Hale, 38 | Met detective. Rival and reluctant ally | Bowler hat, greatcoat, thick sideburns, tired eyes |
| `mrs_okafor` | Mrs Adaeze Okafor, 50 | Landlady of the pub on Broad St. Witness | Shawl, apron, sharp gaze |
| `finn` | Finn, 12 | Mudlark. Informant on the river | Too-big jacket, bare feet, mud to the knees |
| `slade` | Josiah Slade, 45 | Water-company agent. Suspect | Top hat, good coat gone shabby at the cuffs |
| `thug_a/b` | Wharf heavies | Enemies | Flat caps, waistcoats, rolled sleeves |
| `crowd_*` | Pedestrians | Ambient | Modular: 3 bodies × 6 outfits × 4 hats |

## Proportions and style
Realistic proportions (7.5 heads). Faces are slightly idealised: larger eyes by ~8%, smoother skin micro-detail, and clean jawlines on the young cast, with character faces on the old ones. The character shader adds the anime softness (see `04`). Keep it consistent across Meshy outputs by **always generating from our own concept images**, not from text alone.

## Pipeline per character
1. **Concept sheet.** Front/side/back turnaround. Make it with `meshy_text_to_image` or `meshy_image_to_image`, or have it drawn, then approve it. Store it in `assets/concepts/<id>/` with prompt and seed.
2. **Mesh.** `meshy_multi_image_to_3d` (turnaround views) → check → `meshy_remesh` to target triangles (hero 40–60k, NPC 20–30k, crowd 8–12k) with quad topology.
3. **Texture.** Use the refine or `meshy_retexture` with a style prompt that ends in our look suffix (see `08`). Request PBR maps.
4. **Rig.** `meshy_rig` (humanoid), then `meshy.rig-map` in the factory to map to Godot `SkeletonProfileHumanoid`.
5. **Download** to `assets/_incoming/meshy/` (see `09`), then run `meshy.mcp-intake` → `meshy.import` (units, clip names, provenance), `meshy.verify`, and `glb-shrink-textures` to budget.
6. **Shader.** Assign the character `ShaderMaterial` (skin ramp, rim, hair aniso).
7. **QA shot.** Turntable plus 3 lighting setups (lamp, fog-silhouette, interior) via `tools/shot.sh`.

Skirts and coats are the hard part. Meshy rigs don't simulate cloth. Plan:
- Clara's coat tails and skirt are split into separate meshes (`meshy.split` or Blender), skinned to extra bones (2 chains front, 2 back), and driven by Godot `SpringBoneSimulator3D` (4.4+) or jiggle bones.
- Test the dodge, sprint and climb poses for skirt clipping; fix with corrective bone limits.

## Animation set
Meshy preset animations (`meshy_list_animations`, free) cover locomotion. `meshy_text_to_motion` fills gaps. Mocap or hand-keyed for hero moments.

| Group | Clips (Clara) | Source |
|---|---|---|
| Locomotion | idle (3 variants), walk, run, sprint, crouch-walk, start/stop, turn-in-place 90/180 | Meshy presets, then trim with `meshy.split` |
| Traversal | vault low, climb-up 1.5 m, drop-down, ladder up/down, ledge shimmy, balance plank | text-to-motion plus pose-lib fixes |
| Investigation | kneel-examine, look-around, write-in-notebook, pick up / pocket item, lockpick (hatpin), knock on door | text-to-motion |
| Combat | guard idle, jab, cross, shove, grab-and-throw, counter, dodge L/R/back, hit-react ×3, knockdown/getup, improvised-weapon swing | text-to-motion, tuned in `combat3d` |
| Dialog | talk-gesture set ×6, arms-crossed, sceptical lean, shocked, laugh, nod/shake (upper-body layer) | text-to-motion, additive layer |

NPC sets reuse the same skeleton via `meshy.rig-map` plus Godot retargeting.

## Facial animation
- Blend shapes: Meshy rigs don't ship ARKit-style face shapes *(verify)*. Plan: add 15 visemes plus 8 expression shapes in Blender (`tools/blender_ipc` or a script), driven by the dialog player using lip-sync from audio (Rhubarb Lip Sync) or text-timed visemes.
- Eyes: look-at IK toward the speaker or the camera, plus blinks.

## Budgets
| Asset | Tris | Bones | Textures |
|---|---|---|---|
| Clara | ≤ 60k | ≤ 80 (incl. cloth chains) | 2× 2048 (body, head) + hair 1024 |
| Named NPC | ≤ 30k | ≤ 65 | 2048 + 1024 |
| Crowd | ≤ 12k | ≤ 55 | 1024 atlas |

## Animation readiness (added 2026-12-06)
We need characters that animate, not statues. Requirements and gates:
- **Skeleton:** Meshy auto-rig is humanoid only (biped). Clara and all NPCs use it; the factory maps it to Godot `SkeletonProfileHumanoid` so one clip library retargets to everyone. NPCs buy only their unique clips.
- **Preset library covers most of the set.** `meshy_list_animations` (free) returned 63 matches for "idle" (15 biped idles, turns), 22 for "climb" (ladder, wall, ledge, stairs), 12 for "dodge" (stand and roll), 6 for "talk" (gesture set). Walk and run come with the rig. Gaps (examine a clue, write in notebook, lockpick, counter-hold, hatpin) go to `meshy_text_to_motion`.
- **Clip budget for Clara:** about 35 presets (3 credits each) plus about 10 generated. The earlier estimate of 8 clips per character undercounted her and is replaced above.
- **Pipeline spike first (W2-A0b):** run one cheap crowd character through rig, two preset clips, Godot import, retarget and spring bones before spending on Clara. Pass means: no bone-name mismatches, feet land on the floor, skirt chains move, clip loops are seamless.
- **Cloth:** coat tails and skirt are cut from the rig mesh after rigging (Blender or `meshy.split`) and driven by `SpringBoneSimulator3D`. Test sprint, dodge and climb for clipping. If Meshy's skin weights are too stiff, re-weight in Blender (no credits).
- **Face:** visemes and expression blend shapes are added in Blender (not from Meshy). Needed before any dialog close-up.
- **Attachment bones:** hand sockets for lamp, hatpin, notebook and weapon; head socket for hat; back socket for satchel.
- **Foot IK and root motion:** presets move the root; in Godot use in-place variants where present and root-motion extraction for the rest.
- **Verification:** `meshy.verify` per GLB, a turntable, and an animation reel (idle, walk, run, dodge, climb, talk) rendered under the lamp setup, judged against the bible before the next character starts.
