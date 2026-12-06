# 02 — Overview

## Pitch
London, late summer 1854. Cholera is spreading through Soho, the fog off the Thames never lifts, and a string of deaths that look like the outbreak are not what they seem. **Clara Vane** works by day as a compositor at a Golden Square print shop. By night she sells crime columns to a penny weekly under a man's name, and to write them she has to solve the cases first. You play Clara on foot and in full view: you question witnesses, read scenes, piece clues into deductions, and fight or run when a suspect won't come quietly.

The tone matches Victorian lady-detective dramas: witty, stubborn, period-aware, a little romantic, never grim for its own sake. **Every character, name, plot and visual design here is original. We do not reuse characters, story or look from *Miss Scarlet and the Duke* or any other show.**

## Pillars
1. **London is a character.** The fog, the hiss of gas lamps, wet cobbles, the river smell you can almost see. Every scene sells place before plot.
2. **Think, then act.** Investigation and deduction drive progress. Action (brawls, chases, stealth) is how a deduction gets tested, not padding.
3. **A heroine you watch.** The camera frames Clara fully: costume, posture, expressions. Animation and silhouette work matter as much as the environment.
4. **Grounded history, light touch.** 1854 is real (the Broad Street pump, Dr John Snow's mapping, the Crimean War in the papers, the Great Stink still four years off). History is texture, not a lecture.

## Camera: "second person" → third person
The brief says "3D second-person game where we control the character and see it fully". In game terms that is a **third-person** camera: the player controls Clara and sees her whole body. We are building:
- an **over-the-shoulder exploration camera** (default ~3.2 m boom, shoulder offset 0.45 m, slight low angle so building heights loom),
- a **wide combat camera** (boom ~4.5 m, both fighters framed),
- **authored cinematic angles** for dialog (two-shot, over-the-shoulder reverse, and a slow push-in for reveals),
- a **chase camera** (lower, more lag, FOV kick on sprint).

If "second person" was meant literally (seeing Clara through another character's eyes, e.g. the camera *is* a watcher stalking her), see the open question in `14`. That would be a deliberate stylistic device for a few scenes, not the main camera.

## Engine
**Godot 4.7 (GDScript)** using the factory's `templates/godot-action3d/` skeleton. Reasons:
- Volumetric fog with per-light volumetric contribution, plus fog volumes: the core of the look.
- Clustered forward renderer: hundreds of small omni lights (gas lamps) are cheap.
- SDFGI or VoxelGI for bounce light in alleys, and screen-space reflections on wet cobbles.
- The factory already has `godot.test|shot|export`, the `camera3d`/`combat3d`/`locomotion3d`/`anim-graph` JSON libs with Godot mirrors, and the Meshy intake pipeline.
- Headless GPU screenshots already work through `tools/shot.sh`.

three.js stays available as a prototyping path. Unreal is out of scope.

## Target platforms
Linux and Windows desktop first, macOS after the slice. Controller and keyboard/mouse. Rendering targets are in `13`.

## Scope of the slice
| In | Out (later) |
|---|---|
| Soho (Broad St, Golden Sq, Poland St alleys, a pub interior, the print shop) | Whitechapel, the docks east of the Tower, Westminster |
| Thames riverfront at night (a wharf, river stairs, warehouses, lighters, foreshore at low tide) | Boats you can drive, the full river |
| Case 1, "The Water Is Clean", ~60–90 min | Further cases and the season arc |
| Brawl, chase, light stealth | Firearms, a horse and carriage |
