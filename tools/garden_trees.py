"""Broadleaf garden trees for garden.py. Local coordinates are Blender Z-up."""
from math import cos, sin, tau
import random

import bpy
from mathutils import Vector as V
from cs_environment_elements.nature import assets, species

UP = V((0, 0, 1))


def bark_material():
    # The same scanned set the plugin uses for its oak and maple.
    diffuse, rough, normal, _ = assets.bark_images('OAK')
    mat = bpy.data.materials.new('OrchardBark')
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    link = mat.node_tree.links.new
    shader = nodes.get('Principled BSDF')
    for image, socket, y in [(diffuse, 'Base Color', 420), (rough, 'Roughness', 90),
                             (normal, 'Normal', -250)]:
        tex = nodes.new('ShaderNodeTexImage')
        tex.image = image
        tex.location = (-690, y)
        output = tex.outputs['Color']
        if socket == 'Normal':
            bump = nodes.new('ShaderNodeNormalMap')
            bump.location = (-310, y)
            link(output, bump.inputs['Color'])
            output = bump.outputs['Normal']
        link(output, shader.inputs[socket])
    return mat


class Surface:
    def __init__(self):
        self.vertices, self.faces, self.uv, self.slots = [], [], [], []

    def face(self, indices, coords, slot=0):
        self.faces.append(indices)
        self.uv.extend(coords)
        self.slots.append(slot)

    def build(self, name, origin, materials):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        mesh.polygons.foreach_set('use_smooth', [True]*len(self.faces))
        for mat in materials:
            mesh.materials.append(mat)
        mesh.polygons.foreach_set('material_index', self.slots)
        mesh.uv_layers.new().data.foreach_set('uv', [v for pair in self.uv for v in pair])
        obj = bpy.data.objects.new(name, mesh)
        obj.location = origin
        bpy.context.collection.objects.link(obj)
        return obj


def branch(mesh, pts, radii, level, rng):
    # Transport the cross-section down the curved limb, keeping the grain
    # parallel to its axis. Split only loop UVs at the seam, not the normals.
    sides = (18, 9, 5, 3)[level]
    start = len(mesh.vertices)
    phase = rng.uniform(0, tau)
    offset = rng.random()
    v = rng.random()
    tile_height = max(.31, min(.94, tau*max(radii)))
    for i, (p, r) in enumerate(zip(pts, radii)):
        tangent = (pts[min(i+1, len(pts)-1)] - pts[max(0, i-1)]).normalized()
        if i == 0:
            right = tangent.orthogonal().normalized()
        else:
            right = (right - tangent*right.dot(tangent)).normalized()
        up = tangent.cross(right)
        for k in range(sides):
            a = tau*k/sides
            scale = 1 + .055*sin(3*a+phase+i*.16) + .032*cos(5*a-phase)
            if level == 0:
                scale += .22*max(0, 1-p.z/.35)**2 * cos(5*a+phase)
            mesh.vertices.append(p + (right*cos(a)+up*sin(a))*r*scale)
        if i:
            next_v = v + (p-pts[i-1]).length/tile_height
            base = start + sides*(i-1)
            for k in range(sides):
                a, b = base+k, base+(k+1)%sides
                u = offset+k/sides
                mesh.face((a,b,b+sides,a+sides), ((u,v),(u+1/sides,v),
                          (u+1/sides,next_v),(u,next_v)))
            v = next_v
    # Close exposed cut ends.
    cap = len(mesh.vertices)-sides
    mesh.face(tuple(range(cap,cap+sides)),
              [(.5+.1*cos(tau*j/sides),.5+.1*sin(tau*j/sides)) for j in range(sides)])


def sprig(mesh, stem, axes, size, slot, rng):
    # Match the apple image's central stem. Cup the two wings and arch
    # the spine so each spray catches light at several different angles.
    forward, normal = map(V, axes)
    across = forward.cross(normal)
    bend = rng.uniform(.035, .12)
    curl = rng.uniform(-.12, .09)
    base = len(mesh.vertices)
    for row, t in enumerate((0,.48,1)):
        center = stem + size*(forward*t + normal*bend*sin(t*3.14159) - UP*.10*t*t)
        for k in (-1,0,1):
            mesh.vertices.append(center + size*(across*k*.51 + normal*abs(k)*curl))
        if row:
            for j in range(2):
                a = base + (row-1)*3+j
                u,v = j*.5,(row-1)*.5
                mesh.face((a,a+1,a+4,a+3), ((u,v),(u+.5,v),(u+.5,v+.5),(u,v+.5)),slot)


def blossom(mesh, p, normal, rng):
    right = normal.orthogonal().normalized()
    up = normal.cross(right)
    size = rng.uniform(.017,.027)
    center = len(mesh.vertices)
    mesh.vertices.append(p)
    for j in range(5):
        angle = j*tau/5
        d = right*cos(angle)+up*sin(angle)
        side = normal.cross(d)
        i = len(mesh.vertices)
        for length,width,lift in [(.65,-.48,.21),(1,0,.4),(.65,.48,.21)]:
            mesh.vertices.append(p+size*(length*d+side*width+normal*lift))
        mesh.face((center,i,i+1,i+2),[(0,0)]*4)
    for j in range(5):
        a = tau*j/5
        mesh.vertices.append(p+size*(.24*(right*cos(a)+up*sin(a))+normal*.19))
    mesh.face(tuple(range(center+16,center+21)),[(0,0)]*5,1)


def grow(materials, x, z, seed, kind, height, spread, bole, radius, tint, bloom=None):
    rng = random.Random(seed)
    params = dict(height=height, canopy=spread, bole=bole, trunk_radius=radius,
                  density=.72, gnarl=rng.uniform(.39,.57), limb_droop=.61, flare=.52,
                  twist=rng.uniform(-.54,.54), lean=rng.uniform(.033,.115),
                  lean_dir=rng.uniform(0,tau))
    sk = species.GROWERS[kind](params,rng)
    origin = (x,-z,.018)
    wood, leaves, flowers = Surface(), Surface(), Surface()
    starts = [item[3] for item in sk.branches]+[len(sk.points)]
    for start, stop in zip(starts,starts[1:]):
        level = sk.level[start]
        pts = [V(v) for v in sk.points[start:stop]]
        radii = sk.radius[start:stop]
        if level >= 2:
            # Thin orchard twigs relative to the full-size forest defaults.
            radii = [r*(.52 if level==2 else .32) for r in radii]
        if level == 3:
            pts, radii = pts[::2], radii[::2]
        branch(wood,pts,radii,level,rng)
    wood.build('Bark',origin,[materials['OrchardBark']])
    # Simple physics only for the bole, independent of fine foliage geometry.
    collider = Surface()
    branch(collider,[V(p) for p in sk.points[1:10]],sk.radius[1:10],1,rng)
    collider.build('Bole%d-colonly'%seed,origin,[materials['OrchardBark']])
    for i, point in enumerate(sk.leaf_pos):
        if sk.leaf_rank[i] > .36:
            continue
        p = V(point)
        size = sk.leaf_scale[i][1]*1.60
        inner = p.z < height*.58 and p.xy.length < spread*.32
        slot = 2 if inner else rng.choice([0,0,1])
        sprig(leaves,p,sk.leaf_axes[i],size,slot,rng)
        if bloom and not inner and rng.random() < .095:
            axis,normal = map(V,sk.leaf_axes[i])
            for j in range(3):
                blossom(flowers,p+axis*(.06+j*.031)+normal*.018,normal,rng)
    leaves.build('Crown',origin,[materials[tint],materials['leaf'],materials['dark']])
    if flowers.faces:
        flowers.build('Orchard blossom',origin,[materials[bloom],materials['gold']])

