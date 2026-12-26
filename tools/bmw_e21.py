"""Run Blender 4.4 in background on ref/cars/E21_LODs.blend with -P tools/bmw_e21.py.
The source is read-only. Export one batched mesh per authored level of detail.
"""
import bpy
from pathlib import Path
from mathutils import Matrix

root = Path(__file__).resolve().parents[1]
# Restore physically distinct finishes without loading the broken image links.
finishes = {}
def finish(key, rgb, metallic=0, rough=.5, alpha=1):
    m = bpy.data.materials.new('E21_'+key)
    m.diffuse_color = [pow(int(rgb[i:i+2],16)/255,2.2) for i in (0,2,4)] + [alpha]
    m.metallic = metallic
    m.roughness = rough
    m.use_backface_culling = False
    finishes[key] = m

finish('paint','999999',.06,.76)
finish('chrome','d9dee4',.86,.19)
finish('alloy','b5b4ac',.72,.29)
finish('rubber','232426',0,.82)
finish('trim','1e2023',.08,.44)
finish('steel','55575b',.65,.41)
finish('leather','975431',0,.64)
finish('glass','667886',.08,.095,.24)
finish('headlamp','c4d2d7',.36,.21)
finish('red','b50f12',.22,.19)
finish('amber','fa750b',.16,.22)
finish('ivory','e5e2d7',.08,.41)
finish('roundel','15171a',.25,.25)
mapping = {'BODY':'paint','chrome':'chrome','mirrors':'chrome','Glass':'glass',
           'EXT_tyre':'rubber','Material #1953':'alloy','Material #10831':'steel',
           'BIG_CALIPER':'red','caliper':'red','exhaust':'steel','suspension':'steel',
           'rear red glass':'red','R Lights':'red','blinkers':'amber',
           'Licence plate':'ivory','F Lights':'chrome','carpet':'rubber',
           'interior leather':'leather','interior carpets':'rubber'}

def material_for(name, source):
    if name in ('hood bmw logo','trunk bmw logo'): return 'roundel'
    if 'reverse' in name: return 'ivory'
    if 'headlight glass' in name: return 'headlamp'
    if 'seat ' in name and 'belt' not in name and 'rail' not in name: return 'leather'
    if 'wiper' in name: return 'trim'
    return mapping.get(source,'trim')

# Strip unused authoring data before joining; preserve the model's split normals.
scene = bpy.context.scene
exports = []
for level in range(3):
    collection = bpy.data.collections['LOD%d'%level]
    collection.hide_viewport = False
    bpy.context.view_layer.layer_collection.children[collection.name].exclude = False
    bpy.context.view_layer.layer_collection.children[collection.name].hide_viewport = False
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action='DESELECT')
    parts = []
    for obj in list(collection.objects):
        name = obj.name.split('_LOD')[0]
        if obj.type != 'MESH' or name == 'rear glass cheat': continue
        obj.hide_set(False)
        obj.hide_viewport = False
        obj.hide_select = False
        if obj.data.users > 1: obj.data = obj.data.copy()
        for slot in obj.material_slots:
            slot.material = finishes[material_for(name,slot.name)]
        for uv in list(obj.data.uv_layers): obj.data.uv_layers.remove(uv)
        parts.append(obj)
    bpy.context.view_layer.update()
    for obj in parts: obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    assert bpy.ops.object.join() == {'FINISHED'}
    car = bpy.context.object
    car.name = 'E21_' + ['Near','Middle','Far'][level]
    car.data.transform(car.matrix_world)
    car.matrix_world = Matrix.Identity(4)
    exports.append(car)
    print(car.name,len(car.data.loop_triangles),len(car.material_slots))
bpy.ops.object.select_all(action='DESELECT')
for car in exports: car.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(root/'models/generated/bmw_e21.glb'),export_format='GLB',
                          use_selection=True,export_yup=True,export_animations=False)
