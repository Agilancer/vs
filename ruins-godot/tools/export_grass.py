# Background Blender: art/grass_src.blend (the clumps modelled in the live Blender) -> assets/grass/grass.glb.
#   blender -b --factory-startup art/grass_src.blend --python tools/export_grass.py
import bpy, os
here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
for o in bpy.data.objects:
    if o.name not in bpy.context.scene.objects:
        bpy.context.scene.collection.objects.link(o)
    o.location = (0, 0, 0)
    o.select_set(True)
out = os.path.join(here, "assets", "grass", "grass.glb")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_normals=True,
                          export_texcoords=True, export_materials="NONE", export_yup=True)
print("EXPORTED", out, os.path.getsize(out))
