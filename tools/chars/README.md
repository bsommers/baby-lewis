# tools/chars - procedural character pipeline (P1a)

recipe (`game/data/characters/<id>.json`, schema `character.schema.json`, `character/v1`)
-> Blender + MPFB2 headless (`build_character.py`) -> `game/assets/characters/<id>.glb`
-> Godot import (BoneMap to SkeletonProfileHumanoid) -> `CharacterLoader.spawn()`.

## Setup (once)
    tools/chars/install_mpfb.sh            # MPFB 2.0.18 into /datanapps/tools/blender-user (not system-wide)
    . tools/chars/env.sh                   # points Blender at that user dir
    tools/chars/fetch_ual.sh <workdir>     # optional: re-cut the CC0 locomotion clips

## Build and check
    tools/chars/validate_recipe.sh game/data/characters/crowd_man_01.json
    blender -b -P tools/chars/build_character.py -- --recipe game/data/characters/crowd_man_01.json \
        --out game/assets/characters/crowd_man_01.glb
    tools/chars/check_determinism.sh game/data/characters/crowd_man_01.json    # hashes of 3 builds
    tools/run_tests.sh                     # includes game/tests/characters (headless)
    tools/shot.sh res://scenes/characters/char_test.tscn out.png --size 800x800 --frames 100

## Notes
- Every MPFB character's `.glb.import` needs `"retarget/rest_fixer/fix_silhouette/enable": true` beside the BoneMap.
  MPFB rests in an A-pose and the clips expect a T-pose; without it, idle and walk come out wide-legged with arms forward.
- Lower-body garments are all cut before anything deletes body faces (coat, trousers, skirt share them).
- Bones added by the script: `coat_hem_<fl|fr|bl|br>_<01|02>` (spring chains, parent `pelvis`). `CharacterLoader.setup_springs()`
  turns them into `SpringBoneSimulator3D` settings.
- Godot side: `game/assets/characters/*.glb.import` carry the retarget BoneMap
  (`game/data/characters/*.bonemap.tres`, generated from `game/scripts/characters/bone_maps.gd`).
- Spring output is only visible inside `SkeletonModifier3D.modification_processed`, not via pose getters afterwards, and
  `Skeleton3D.advance()` is deferred to end of frame (see the tests).
- Licences and findings: `docs/p1a-log.md`, `game/assets/characters/LICENSES.md`.
