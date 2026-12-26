"""Export the six-sided CS Environment Elements pool with Blender in background mode.

Run with --background --factory-startup --python-exit-code 1 --python tools/intex_pool.py
and optionally pass the add-on repository path after --.
"""

import sys
from pathlib import Path
from types import SimpleNamespace

import bmesh
import bpy


args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
addon = Path(args[0]) if args else Path(r"C:\cybta\blender-plugins\cs-environment-elements")
sys.path.insert(0, str(addon))

from cs_environment_elements.props import pool, pool_build


bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
settings = SimpleNamespace(
    sides=6, diameter=4.88, wall_height=1.22, fabric_color=(0.09, 0.36, 0.72),
    bulge=0.03, water=True, fill=0.85, ladder=True, pump=True, ground_cloth=True,
)
root, summary = pool.build(bpy.context, settings, name=pool.PREFIX)
shell = next(child for child in root.children if child.name == f"{root.name}_Pool")
walls = bmesh.new()
walls.from_mesh(shell.data)
bmesh.ops.delete(walls, geom=[face for face in walls.faces if face.material_index != pool_build.FABRIC],
                 context="FACES")
mesh = bpy.data.meshes.new("PoolWallCollision")
walls.to_mesh(mesh)
walls.free()
collision = bpy.data.objects.new("PoolWall-colonly", mesh)
root.users_collection[0].objects.link(collision)
collision.parent = root

output = Path(__file__).resolve().parents[1] / "models/generated/intex_pool.glb"
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB")
print(summary)
