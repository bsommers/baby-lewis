# P1a log: character pipeline spike (2026-12-06)

Goal: prove a deterministic, procedural, rigged, animated humanoid goes from a JSON recipe to a Godot scene. Zero Meshy credits, no paid services.

## Pass criteria

| Criterion | Result | Evidence |
|---|---|---|
| Recipe validates | PASS | `character/v1` schema; `tools/chars/validate_recipe.sh`; build script validates before doing anything and exits 2 on bad recipes (tested with a deliberately broken one) |
| Build is deterministic | PASS | 3 builds, identical sha256 `6c7d988a3f51d5016694d7f8990f3243a90129dfa8f3d1b6edb86ff45af78717` (`tools/chars/check_determinism.sh`). The exporter writes no timestamps, so no normalisation was needed. A different seed (1855) gives a different GLB (`33dd6237...`), so the seed is live (it drives face jitter). |
| Godot import has no errors | PASS | cold `.godot/` import on the Linux build machine and locally: no ERROR lines; full `tools/run_tests.sh` on the build machine: all suites green incl. characters 6/6, exit 0 |
| Both clips retarget and play | PASS | Idle and Walk (and Walk_Formal) from Quaternius UAL are retargeted by Godot's importer through BoneMaps (both rigs to SkeletonProfileHumanoid); they play on the MPFB character. Screenshot `tools/chars/preview/walk.png` (RX 7900 XTX via `tools/shot.sh`). |
| Spring bones move | PASS | With `SpringBoneSimulator3D` the hem bone swings 1.03 rad when the character is moved 1.8 m in 0.5 s; without springs 0.027 rad (animation only). Same numbers on the build machine and locally. |
| Headless test green | PASS | `game/tests/characters/run_characters.gd`, 6 tests, wired into `tools/run_tests.sh` (runner line only). Ran on the build machine and locally. |
| Licences recorded | PASS | see Licences below |

Measured (crowd_man_01, seed 1854): 11,885 tris (budget 12,000: Body 7,538, Coat 3,455, Hair 412, Hat 480), 31 bones (budget 55; 23 humanoid + 8 spring), height 1.75 m (Y-up, feet at 0), GLB 906 KB, build time about 7 s. Walk clip: lowest toe per frame stays in [-0.004, 0.031] m (rest toe 0.009) over 48 samples; loop seam at hips under 3 cm / 0.1 rad.

## Decisions and findings

**Environment (rung 2, MPFB2 worked, no fallback needed).**
- Blender 5.3.0 (snap) works. MPFB 2.0.18 is on extensions.blender.org (`blender_version_min` 4.2.0, licence field `SPDX:GPL-3.0-or-later`). API: `https://extensions.blender.org/api/v1/extensions/` (id `mpfb`). Download: `https://extensions.blender.org/download/sha256:c075b3e9b94b8e5556a5f03f4653602d02ea306de08126e8f55ed6dee28a2dad/add-on-mpfb-v2.0.18.zip` (45,956,992 bytes; needs `curl -L`, the first hop redirects). Hash is pinned in `tools/chars/install_mpfb.sh`.
- Installed with `blender -b --command extension install-file -r user_default --enable` under `BLENDER_USER_CONFIG/SCRIPTS/EXTENSIONS=/datanapps/tools/blender-user/...` (project-local, not system-wide; `tools/chars/env.sh`). The module imports as `bl_ext.user_default.mpfb`.
- The extension bundles everything the spike needs: base mesh, macro and detail targets, the `game_engine` rig and its weights. The separate asset packs (clothes, hair, skins) are NOT installed and not used.
- Gotcha: `HumanService.create_human(detailed_helpers=False)` makes the rig fit wrong (bones end up about 0.84 m too low, no error) because the rig is fitted to the `joint-*` vertex groups. Keep it True and delete the helper geometry afterwards.

**Pipeline** (`tools/chars/build_character.py`): macro sliders (age mapped from years, gender, muscle, weight, proportions) -> face targets by name (`<name>-incr/-decr`, plus seeded jitter on a fixed target list) -> bake -> `game_engine` rig with weights -> drop helper verts -> optional finger-bone merge into the hands -> uniform scale to `height_m` -> garments -> triangle budget -> spring chains -> glTF export (skins on, no animation, no textures; flat material colours).
- Coat: faces whose dominant bone is torso/arm/thigh and above the hem line are duplicated and pushed 1.8 cm along the normals. Weights are inherited from the body by the duplication (identical to a nearest-vertex transfer for an offset shell). The same faces are then deleted from the body. Hem verts blend onto 4 two-bone chains by height (smoothstep) and azimuth.
- Hat: lathe of a profile in `garments/hat_bowler.json`, scaled to the head width, skinned 100 % to `head`. Hair: an offset cap of the upper head faces.
- Triangle budget: hat is fixed, coat gets `tri_share` (30 %) of the rest, hair 4 %, body the remainder, each via Decimate (collapse); the build fails (exit 3) if tris or bones exceed the recipe budgets.
- Fingers off (`rig.fingers=false`) saves 30 bones; needed to fit the crowd 55-bone budget with spring chains (53 + 8 = 61 otherwise).

**Godot** (`game/scripts/characters/`): `CharacterBoneMaps` (one table for the MPFB and the UAL rigs, both UE-style names; only `Root/root` and `head/Head` differ), `CharacterLoader.spawn()` (instances the GLB, builds an AnimationPlayer from the clip GLB, adds `SpringBoneSimulator3D` for `coat_hem_*` chains), `char_test.tscn` demo.
- Retargeting is done by the importer: the `.glb.import` files carry `"retarget/bone_map": Resource("res://data/characters/*.bonemap.tres")` under `PATH:Armature/Skeleton3D`. The skeleton is renamed `GeneralSkeleton`, and clip tracks become `%GeneralSkeleton:<ProfileBone>`, so they apply to any character with the same import. The `.import` files are hand-patched and must be committed. Godot auto-loops animations named `*_Loop` (it stripped the suffix: clips are `Idle`, `Walk`, `Walk_Formal`).
- Finger tracks of the clips that have no matching bone on a finger-less character are ignored by Godot (the check counts resolvable tracks).
- Spring simulation pitfalls found: (1) `Skeleton3D.advance()` only accumulates the delta, modifiers run at end of frame, so tests must await a frame per step; (2) spring output is not readable through `get_bone_pose_*`/`get_bone_global_pose` after the frame, only inside `SkeletonModifier3D.modification_processed`. A first test read the wrong place and looked like "springs do nothing". The test now captures in the signal.
- Spring tuning is crude (stiffness 0.35, drag 0.2, gravity 1, radius 0.04); the swing of 1 rad is large and should be tuned in P1b with real walk speeds.

**Animation clips.** Quaternius Universal Animation Library [Standard] (UAL1_Standard.glb, 43 clips, 65-bone UE-style rig, CC0). Obtained through the itch.io free download flow (name-your-own-price $0, scripted in `tools/chars/fetch_ual.sh`, zip sha256 `cc73fc4e495b82958207316596317a3f40b9fa38065bde1027937452da537724`). Stored only a 3-clip excerpt (196 KB) cut with `tools/chars/extract_clips.py`; the zip is not in git. The pack has Walk_Formal_Loop, a good fit for the Victorian cast, and sits/dances/punches/rolls for later phases.

## Licences

- **MPFB code**: GPLv3 (extension manifest `SPDX:GPL-3.0-or-later`). From `LICENSE.md` of https://github.com/makehumancommunity/mpfb2 section B: "The MPFB source (as defined per the above) is released under GPLv3." We use it as a tool only; no MPFB code ships in the game or in the generated assets. Our scripts import it only inside Blender at build time.
- **MPFB assets**: section C of the same file: the base mesh and proxies, targets and modifiers, textures, clothes, "Rigs, poses and expressions" and JSON mesh data "have been released under CC0 1.0 Universal". The official licence page (https://static.makehumancommunity.org/about/license.html): "All core assets are shared under Creative Commons, CC0 ... You do not need to pay anything, include any copyright notices nor give attribution."
- **Exported meshes**: section D: "no output from MPFB contains any trace of program logic ... regardless of whether you use the UI as such or if you call functions of MPFB via a script ... As the assets have been released under CC0, there is no limitation on what you can do with this combined output. ... the MakeHuman team makes no claim whatsoever over output such as: Exports to files (FBX, OBJ, DAE, MHX2...) ... Saved model files." FAQ (https://static.makehumancommunity.org/mpfb/faq/use_in_closed_source.html): closed-source games and selling models are fine for core assets. So `crowd_man_01.glb` is CC0-derived and safe to ship.
- **Caveat for P1b**: the MPFB extension page says "asset packs are CC0 or CC-BY". Core/system assets are CC0, but any pack asset (clothes, hair, skins, hats) must be checked for CC-BY (attribution) before use; the spike uses none.
- **UAL clips**: the pack's own `License.txt` (2026-06-16) reads "CC0 1.0 Universal (CC0 1.0) Public Domain Dedication https://creativecommons.org/publicdomain/zero/1.0/"; the pack page (https://quaternius.com/packs/universalanimationlibrary.html) and itch page list CC0 too. **Conflict**: https://quaternius.com/license.html now carries a "Quaternius Asset License (QAL) v1.0, last updated 8/28/2026" that forbids redistributing the assets "as a standalone asset, asset pack ... or similar product" (allows use inside a Product with no credit). It says it applies to future releases and the version at time of download governs; this download carries CC0. We store only a 3-clip excerpt inside a game project, which is allowed under both; if redistribution risk matters, delete `clips/ual_locomotion.glb` from git and run `tools/chars/fetch_ual.sh`. Recorded in `game/assets/characters/LICENSES.md`.

## Time and problems

About 35 minutes wall clock including research (most of it licence reading and the Godot spring/advance debugging). Problems: (1) rig placed 0.84 m low (see gotcha); (2) springs seemingly inert (deferred advance and unreadable output); (3) the first `_subresources` guess for `.import` worked at once (`Resource("res://...tres")`); (4) running Godot imports locally created untracked `.uid` files for unrelated scripts, which I removed again.

## Known limits of the spike (not failures)

- The coat looks like a fitted wetsuit: an offset shell follows the thighs, so no skirt/tail volume; with the walk clip the thigh can poke through the coat front. P1b should cut a skirt cone/tails (lathe or sweep from the waist) instead of offsetting legs, and weight tails mostly to the chains.
- Materials are flat colours, no UVs/textures; face is MPFB default topology decimated (face detail reduced at 12k tris; the head eats about a third of the body budget). Eyes, teeth, eyebrows and visemes are not there (need MPFB asset pack items or generated ones).
- `rig.kind: fallback` is accepted by the schema but not implemented (MPFB worked).
- Only the A-pose to humanoid T-pose normalisation by Godot's rest fixer is relied on; arms look fine in Walk.

## Recommendations for P1b (Clara)

1. Keep MPFB2 + `game_engine` rig + UE-style bone names: both UAL and our rig share names, so BoneMap is a 5-line table and clips need no manual retargeting. Add `breast` rig variant only if Clara needs it (`game_engine_with_breast`).
2. Budget: Clara allows 60k tris and 80 bones, so skip the aggressive decimation; use fingers on (30 bones) and 3 to 4 chains of 3 bones for the redingote tails plus a skirt ring. Allow a per-part `tri_share` in the garment recipes (already supported for the coat).
3. Build the skirt/tails as a separate cone/sweep shell from the waist, not as an offset of the thighs; weight by chain, with a corrective limit so thighs do not pierce (tune `radius` and add `SpringBoneCollision3D` capsules on the thighs).
4. Tune spring settings per garment (store them in the garment recipe JSON), and measure swing in the test at walk and sprint speeds.
5. Decide the CC-BY policy for MPFB asset packs before using hats/hair/clothes from them; the procedural lathe/shell route avoids the question.
6. Faces and visemes: MPFB shape keys for expressions are available after `bake_targets` is skipped for the face; keep face targets as shape keys on a separate head mesh and export morph targets (`export_morph=True`).
7. Add a reel script (Idle/Walk/Walk_Formal, plus Sprint_Loop, Roll, Punch from UAL) rendered with `tools/shot.sh`; the screenshot path works headlessly through Xvfb.
8. Commit `.import` files and the generated `.bonemap.tres`; regenerate GLBs only through `build_character.py` (never hand-edit).
