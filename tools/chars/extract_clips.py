"""Cut a few clips out of the Quaternius Universal Animation Library GLB (CC0) into a small animation-only GLB.
  blender -b -P tools/chars/extract_clips.py -- <UAL1_Standard.glb> <out.glb> Idle_Loop Walk_Loop ...
"""
import bpy, sys
argv = sys.argv[sys.argv.index("--") + 1:]
src, out, keep = argv[0], argv[1], set(argv[2:])
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
for a in list(bpy.data.actions):
    bpy.data.actions.remove(a)
bpy.ops.import_scene.gltf(filepath=src)
for o in list(bpy.data.objects):
    if o.type == "MESH":
        bpy.data.objects.remove(o)
for a in list(bpy.data.actions):
    if a.name not in keep and not any(a.name.startswith(k + "_") or a.name.split("|")[-1] == k for k in keep):
        bpy.data.actions.remove(a)
print("KEPT", [a.name for a in bpy.data.actions])
for o in bpy.data.objects:
    if o.animation_data:
        o.animation_data.action = None
        for t in list(o.animation_data.nla_tracks):
            o.animation_data.nla_tracks.remove(t)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_animations=True,
                          export_animation_mode="ACTIONS", export_skins=True, export_def_bones=False,
                          export_force_sampling=True, export_image_format="NONE", will_save_settings=False)
