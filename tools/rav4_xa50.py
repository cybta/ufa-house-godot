"""Run Blender on the source RAV4 with --python tools/rav4_xa50.py.

Build three batched meshes for a parked car and save a separate editable LOD file.
"""
from pathlib import Path

import bpy
from mathutils import Matrix

ROOT = Path(__file__).resolve().parents[1]
SOURCE = bpy.context.scene
BODY_PREFIX = "rav4xa50_"
CHASSIS = ("underbody", "underbody_cover", "tubs_F", "hub_F", "hub_R", "exhaust")
# Ratios apply to the exterior, cabin, and high-poly alloy wheels respectively.
LEVELS = (
    ("Near", 1.0, 0.14, 0.25),
    ("Middle", 0.68, 0.055, 0.085),
    ("Far", 0.24, 0.022, 0.023),
)


def source_parts():
    body = bpy.data.collections["RAV4 body and trim"].objects
    wheels = bpy.data.collections["Wheels"].objects
    parts = [obj for obj in body if obj.type == "MESH" and obj.name != BODY_PREFIX + "flogo2"]
    return parts + list(wheels) + [SOURCE.objects[BODY_PREFIX + name] for name in CHASSIS]


def material_settings(material):
    principled = next((node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED"), None) \
        if material.use_nodes and material.node_tree else None
    if principled:
        color = tuple(principled.inputs["Base Color"].default_value)
        return (color[:3] + (principled.inputs["Alpha"].default_value,),
                principled.inputs["Metallic"].default_value, principled.inputs["Roughness"].default_value)
    return tuple(material.diffuse_color), material.metallic, material.roughness


def game_material(material, finishes):
    color, metallic, roughness = material_settings(material)
    key = (tuple(round(channel, 5) for channel in color), round(metallic, 5), round(roughness, 5))
    if key not in finishes:
        finish = bpy.data.materials.new("RAV4 " + material.name.removeprefix(BODY_PREFIX))
        finish.use_nodes = True
        finish.diffuse_color = color
        finish.use_backface_culling = color[3] < 1
        shader = next(node for node in finish.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
        shader.inputs["Base Color"].default_value = (*color[:3], 1)
        shader.inputs["Metallic"].default_value = metallic
        shader.inputs["Roughness"].default_value = roughness
        shader.inputs["Alpha"].default_value = color[3]
        if color[3] < 1:
            finish.surface_render_method = "BLENDED"
        finishes[key] = finish
    return finishes[key]

def cabin_part(name):
    return name in ("interior", "steering_wheel") or name.startswith(("doorpanel", "door_rf."))


def make_level(collection, entries, finishes, ratios, ground):
    parts = []
    cabin_triangles = 0
    for original in entries:
        obj = bpy.data.objects.new(original.name + " export", original.data.copy())
        collection.objects.link(obj)
        obj.data.transform(Matrix.Translation((0, 0, -ground)) @ original.matrix_world, shape_keys=True)
        for slot in obj.material_slots:
            slot.material = game_material(slot.material, finishes)
        for uv in list(obj.data.uv_layers):
            obj.data.uv_layers.remove(uv)

        name = original.name.removeprefix(BODY_PREFIX)
        is_cabin = cabin_part(name)
        ratio = ratios[1] if is_cabin else ratios[2] if name.endswith(" rim") else ratios[0]
        if ratio < 1.0 and len(obj.data.polygons) > 24:
            bpy.context.view_layer.objects.active = obj
            modifier = obj.modifiers.new("LOD reduction", "DECIMATE")
            modifier.ratio = max(ratio, 20.0 / len(obj.data.polygons))
            bpy.ops.object.modifier_apply(modifier=modifier.name)
        if is_cabin:
            obj.data.calc_loop_triangles()
            cabin_triangles += len(obj.data.loop_triangles)
        parts.append(obj)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    batch = bpy.context.object
    batch.data.validate(clean_customdata=False)
    batch.data.update()
    batch.data.calc_loop_triangles()
    return batch, cabin_triangles


def build():
    entries = source_parts()
    ground = min((obj.matrix_world @ vertex.co).z
                 for obj in entries if obj.name.endswith(" tire") for vertex in obj.data.vertices)
    source_cabin_triangles = 0
    for obj in entries:
        name = obj.name.removeprefix(BODY_PREFIX)
        if cabin_part(name):
            obj.data.calc_loop_triangles()
            source_cabin_triangles += len(obj.data.loop_triangles)

    scene = bpy.data.scenes.new("Toyota RAV4 XA50 LODs")
    bpy.context.window.scene = scene
    finishes = {}
    batches = []
    for level, (label, *ratios) in enumerate(LEVELS):
        collection = bpy.data.collections.new(f"LOD{level}")
        scene.collection.children.link(collection)
        batch, cabin_triangles = make_level(collection, entries, finishes, ratios, ground)
        batch.name = "RAV4_" + label
        batch.data.name = batch.name
        batches.append(batch)
        print(f"{batch.name}: {len(batch.data.loop_triangles):,} triangles, "
              f"cabin {cabin_triangles:,}/{source_cabin_triangles:,}")

    bpy.ops.object.select_all(action="DESELECT")
    for batch in batches:
        batch.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(ROOT / "models/generated/rav4_xa50.glb"), export_format="GLB",
        use_selection=True, export_animations=False,
    )
    bpy.data.scenes.remove(SOURCE)
    bpy.data.orphans_purge(do_recursive=True)
    for batch in batches[1:]:
        batch.users_collection[0].hide_viewport = True
        batch.users_collection[0].hide_render = True
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "ref/cars/Toyota RAV4 XA50 LODs.blend"), compress=True)


if __name__ == "__main__":
    build()
