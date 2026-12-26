"""Blender 4.4 --background --python tools/garden.py. Plan coordinates (east, south, height), metres."""
import bpy, random, json, os, sys
from types import SimpleNamespace
sys.dont_write_bytecode = True
sys.path.insert(0, os.environ.get('CS_ENV_ROOT', 'C:/cybta/blender-plugins/cs-environment-elements'))
from cs_environment_elements.props import firepit_build
from pathlib import Path
from math import sin, cos, atan2, hypot, tau, ceil, pi
from mathutils import Vector as V

root = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools'))
import garden_trees

bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(331)
u, pick = random.uniform, random.choice
palette = dict(containerSteel='535e65', playMat='827568', matEdge='c5b49e',
               lawn='ffffff', meadow='dbcb85', gravel='ded4c5', sand='ffdfaa', chips='b97a4e',
               timber='efdbc5', cedar='bb967d', oak='d6bdad', soil='39281f',
               steel='313438', zinc='878986', frame='e4e6dc', glass='aad6db', stone='c6bdb0',
               tile='aaa69f', paving='938f8a', slate='787774', joint='534d46', rust='81462d',
               plum='88539e', lilac='b7a0eb', blush='ffa9bd', cream='fff3d4', gold='efb83c',
               leaf='ffffff', sage='acd4d3', lime='ffe59e', dark='9fb59b', stem='697532',
               grass='96a550', straw='c1b967', brick='ac5b40', graphite='41484f', rubber='1d2022',
               polymer='354041', recycle='397767', amber='de9d38',
               larch='f5e1c8', teak='debaa0', chestnut='c69f89',
               ledgestone='d0cfc9', coping='f5f4ed', linen='9b9e97', louvers='e8d1b6',
               hearthTile='d0ccc7', lava='282626', stepLamp='ffe7ac', flame='fa8428', core='ffda65')
lounge_maps = {'ledgestone':(0,.5), 'coping':(.5,.5), 'linen':(.5,0),
               'louvers':(0,0), 'hearthTile':(.5,.5)}
mats = {}
for k, rgb in palette.items():
    m = bpy.data.materials.new(k)
    m.diffuse_color = [pow(int(rgb[i:i+2],16)/255,2.2) for i in (0,2,4)] + [0.23 if k=='glass' else 1]
    m.roughness = .16 if k=='glass' else .79
    if k in ['containerSteel','graphite','polymer','amber','recycle']:
        m.roughness = .38
        m.metallic = .57 if k in ('graphite','containerSteel') else 0
    m.use_backface_culling = False
    mats[k] = m

verts, faces, colors, uv = [], [], [], []
def poly(points, mat, tex=None):
    start = len(verts)
    verts.extend((x,-z,y) for x,z,y in points)
    faces.append(tuple(reversed(range(start,len(verts)))))
    colors.append(mat)
    uv.extend(reversed(tex or [(0,0)]*len(points)))

def finish(name, solid=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    keys = list(dict.fromkeys(colors))
    for k in keys:
        mesh.materials.append(mats[k])
    mesh.polygons.foreach_set('material_index',[keys.index(k) for k in colors])
    if any(k in keys for k in leaves+woodwork+list(lounge_maps)+['flame']):
        mesh.uv_layers.new().data.foreach_set('uv',[x for p in uv for x in p])
    obj = bpy.data.objects.new(name+('-col' if solid else ''),mesh)
    bpy.context.collection.objects.link(obj)
    for arr in (verts,faces,colors,uv):
        arr.clear()

def box(x,z,h,w,d,t,m='timber',a=0):
    # Base height h, long axis at a radians in plan.
    c,s = cos(a),sin(a)
    p = [(x+i*c-j*s,z+i*s+j*c,h+k) for k in (0,t)
         for i,j in [(-w/2,-d/2),(w/2,-d/2),(w/2,d/2),(-w/2,d/2)]]
    for f in [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]:
        poly([p[i] for i in f],m)

def rod(p,q,r,m='cedar',end=None,n=7,caps=True):
    p,q = V(p),V(q)
    axis = (q-p).normalized()
    e = axis.orthogonal().normalized()
    f = axis.cross(e)
    directions = [cos(tau*i/n)*e+sin(tau*i/n)*f for i in range(n)]
    a = [p+r*v for v in directions]
    b = [q+(r if end is None else end)*v for v in directions]
    for i in range(n):
        poly([a[i-1],a[i],b[i],b[i-1]],m)
    if caps:
        poly(a[::-1],m)
        poly(b,m)

def drum(x,z,h,r,t,m,n=24):
    rod((x,z,h),(x,z,h+t),r,m,n=n)

# Dressed boards with eased edges. UVs follow the length even on inclined
# backrests and the angled boundary. Independent seed keeps the garden stable.
grain = random.Random(211)
def plank(center, along, across, length, width, thickness, material, bevel=.003):
    axis, side = V(along).normalized(), V(across).normalized()
    normal = axis.cross(side)
    assert abs(axis.dot(side)) < .0001
    w, t, b = width/2, thickness/2, bevel
    profile = [(-w+b,-t),(w-b,-t),(w,-t+b),(w,t-b),
               (w-b,t),(-w+b,t),(-w,t-b),(-w,-t+b)]
    rings = [[V(center)+axis*d+side*s+normal*h for s,h in profile]
             for d in (-length/2,length/2)]
    offset = grain.random()
    v = grain.random()
    for i,(s,h) in enumerate(profile):
        prev = profile[i-1]
        top = v+hypot(s-prev[0],h-prev[1])/.92
        end = offset+length/grain_scale
        poly([rings[0][i-1],rings[0][i],rings[1][i],rings[1][i-1]],material,
             [(offset,v),(offset,top),(end,top),(end,v)])
        v = top
    for ring in [rings[0][::-1], rings[1]]:
        poly(ring,material,[(p.dot(side)+offset,p.dot(normal)+v) for p in ring])

grain_scale = 2.45
woodwork = ['larch','teak','chestnut']

leaves = ['leaf','lime','dark','sage']
def spray(p,a,tilt,size,m):
    v = V((cos(a),sin(a),0))
    side = V((-sin(a),cos(a),u(-.35,.35)))*size*.54
    tip = V(p)+size*(cos(tilt)*v+V((0,0,sin(tilt))))
    mid = (V(p)+tip)*.5+V((0,0,size*.09))
    for l,r,b,t in [(V(p),mid,0,.5),(mid,tip,.5,1)]:
        poly([l-side,l+side,r+side,r-side],m,[(0,b),(1,b),(1,t),(0,t)])

def bush(x,z,h,size,m='leaf',flower=None):
    for i in range(19):
        a = i*2.4
        spray((x,z,h),a,u(.18,1.56),size*u(.65,1.12),m)
    if flower:
        for i in range(10):
            a = i*2.4
            p = (x+size*.46*cos(a),z+size*.46*sin(a),h+size*u(.55,1.04))
            rod((x,z,h),p,.006,'stem',n=3)
            for j in range(5):
                q = V(p)+V((.042*cos(j*2.4),.042*sin(j*2.4),j*.018))
                rod(q,q+V((0,0,.055)),.036,flower,.014,5)

# The imported land supplies the walkable plane and boundary collision.
box(-11,1,-.075,65,65,.092,'lawn')
for x in [-20.25,-17.05]:
    for z in [-.6,3.4,7.4]:
        box(x,z,.0175,2.91,3.55,.006,'meadow')
finish('Turf')
corners = [(-23.85,-13.85),(-2.21,-13.85),(1.85,-12.43),(1.85,7.25),
           (1.85,8.48),(1.85,9.3),(1.85,15.85),(-23.85,15.85),(-23.85,-13.85)]
for j,((x,z),(X,Z)) in enumerate(zip(corners,corners[1:])):
    length = hypot(X-x,Z-z)
    gate = j in (3,5)
    count = (2 if j==5 else 1) if gate else ceil(length/3.6)
    a = atan2(Z-z,X-x)
    axis = V((cos(a),sin(a),0))
    inward = V((-sin(a),cos(a),0))
    def boundary(d,h,depth=0):
        return V((x,z,h))+axis*d+inward*depth

    bay = length/count
    # Keep the existing paving and planting random sequence.
    for _ in range(13*count):
        pick(range(3))
    for i in range(count):
        px,pz,_ = boundary(i*bay,0)
        if i == 0:
            box(px,pz,0,.18,.18,2.42,'stone',a)
            box(px,pz,2.42,.21,.21,.035,'tile',a)
        elif not gate:
            # Rebated face. Horizontal boards pass uninterrupted across the post.
            box(px,pz,0,.125,.146,2.4,'stone',a)
            box(px,pz,2.4,.15,.166,.032,'tile',a)
            box(px,pz,0,.125,.205,.318,'stone',a)
            for k in range(21):
                p = boundary(i*bay,.379+k*.096,.099)
                rod(p,p+inward*.0025,.005,'zinc',n=8)
        if gate:
            start = i*bay+(.1 if i==0 else .009)
            end = (i+1)*bay-(.1 if i==count-1 else .009)
            cx,cz,_ = boundary((start+end)/2,0)
            box(cx,cz,.06,end-start,.07,2.30,'steel',a)
        else:
            cx,cz,_ = boundary((i+.5)*bay,0)
            box(cx,cz,0,bay,.105,.32,'tile',a)
    # A single board for each straight run. Gate boards stop at the steel edging.
    runs = count if gate else 1
    for i in range(runs):
        start = i*length/runs+(.12 if gate and i==0 else .029 if gate else .087)
        end = (i+1)*length/runs-(.12 if gate and i==runs-1 else .029 if gate else .087)
        for k in range(21):
            plank(boundary((start+end)/2,.379+k*.096,.048 if gate else .086),
                  axis,(0,0,1),end-start,.084,.026,grain.choice(['teak','teak','chestnut']))
    finish('Slatted fence')

# Hardscape
def pave(x,z,w,d,n,m,parking=False):
    box(x,z,.017,w,d,.019,'joint')
    for i in range(n):
        for j in range(m):
            box(x-w/2+w*(i+.5)/n,z-d/2+d*(j+.5)/m,.036,w/n-.006,d/m-.006,.012,
                pick(['slate','paving','paving'] if parking else ['stone','tile','stone']))
pave(-1.77,12.55,7.05,6.45,18,16,True)
pave(-1.02,7.64,5.55,1.45,10,3)
pave(-3.1,8.845,1.4,.96,3,2)
pave(-7.93,9.78,5.25,1.13,10,2)
pave(-11.67,4.87,.91,10.95,2,20)
pave(-13.54,4.5,2.82,4.1,5,8)
box(-11,13.12,.018,10.72,5.28,.018,'gravel')
box(-3.04,.98,.018,1.45,4.62,.019,'gravel')


for start,control,end,n in [((-10.62,-2.61),(-14.74,-4.42),(-17.10,-8.92),14),
                            ((-4.4,-2.65),(-2.34,-3.65),(-1.29,-6.2),7)]:
    A,B,C = map(V,(start,control,end))
    for i in range(n):
        t = (i+.5)/n
        p = A*(1-t)**2+B*2*t*(1-t)+C*t*t
        v = (B-A)*(1-t)+(C-B)*t
        box(*p,.017,.455,.78,.049,pick(['stone','stone','tile']),atan2(v.y,v.x))
finish('Rectangular stepping stones and paving',True)
# Deck and full-width steps
for j in range(4):
    depth = 1.81 if not j else .31
    z = -1.105 if not j else -2.01-(j-.5)*depth
    top = .59-.143*j
    box(-7.5,z,.02,6.12,depth-.016,top-.065,'cedar')
    n = 12 if not j else 2
    for i in range(n):
        box(-7.5,z-depth/2+(i+.5)*depth/n,top-.045,6.16,depth/n-.006,.045,pick(['timber','oak']))
finish('Terrace',True)
# CS Environment Elements modern lounge, open towards the path (east).
# Use the add-on's layout, armchairs, pit and lamps. Preserve metric UVs.
cx, cz = -19.35, -9.60
options = SimpleNamespace(width=4.5, depth=4.5, layout='L', side_len=3.45,
    patio=True, pit=True, pit_size=1.04, pit_height=.42, chairs=2,
    lights=True, flames=True, seed=18)
lounge = firepit_build.build(options)
slots = ['graphite','timber','linen','ledgestone','coping','joint','flame','lava',
         'stepLamp','core','louvers']
for name,part,_ in lounge.objects:
    for face,coords,slot in zip(part.faces,part.uvs,part.mats):
        pts = [(cx+v[0],cz-v[1],v[2]-.03) for v in (part.verts[k] for k in face)]
        if slot == firepit_build.SLAT_PANEL:
            coords = [(a,b*8/12) for a,b in coords]
        poly(pts[::-1],slots[slot],list(coords)[::-1])
    finish('Modern '+name,name in ('Lounge','Details'))
# Thin porcelain finish over the plugin slab. Leave a narrow open joint.
for i in range(6):
    for j in range(6):
        box(cx+(i-2.5)*.75,cz+(j-2.5)*.75,.089,.745,.745,.005,'hearthTile')
finish('Lounge paving')

def bed(x,z,w,d,crop=True):
    box(x,z,.035,w,d,.24,'soil' if crop else 'sand')
    for s in (-1,1):
        for h in (.035,.174):
            box(x,z+s*d/2,h,w+.095,.052,.134,'cedar')
            box(x+s*w/2,z,h,.052,d,.134,'oak')
        for t in (-1,1):
            box(x+t*(w/2-.06),z+s*(d/2-.06),.04,.074,.074,.31)
    finish('Raised bed',True)
    if crop:
        m = pick(leaves)
        vegetable = random.randrange(3)
        for i in range(round(w/.31)):
            for j in range(round(d/.33)):
                X,Z = x+(i+.5-round(w/.31)/2)*.31,z+(j+.5-round(d/.33)/2)*.33
                if vegetable == 0:
                    # Cupped lettuce rosettes.
                    for k in range(17):
                        a = k*2.4
                        p = V((X,Z,.278))
                        v = V((cos(a),sin(a),0))
                        side = V((-sin(a),cos(a),0))*.052
                        tip = p+v*(.16-.008*k)+V((0,0,.07+.004*k))
                        mid = p.lerp(tip,.57)
                        for s in (-1,1):
                            poly([p,mid+side*s,tip+side*s*.82,tip+V((0,0,.025)),mid+V((0,0,.018))],
                                 pick(['stem','grass','grass']))
                elif vegetable == 1:
                    bush(X,Z,.27,u(.15,.26),m)
                else:
                    for k in range(12):
                        a = k*2.4
                        poly([(X-.013,Z,.27),(X+.013,Z,.27),
                              (X+.13*cos(a),Z+.13*sin(a),u(.52,.81))],pick(['stem','grass']))
        finish('Greens')

for x in [-13,-11.2,-9.4]:
    for z in [11.77,13.95]:
        bed(x,z,1.18,1.57)
box(-.45,1.32,.018,3.98,3.66,.018,'chips')
for x in [-1.77,-.88,.01,.9]:
    bed(x,1.32,.49,2.52)


# Aluminium glasshouse. Open entrance faces north.
x = -7.11
for s in [-1,1]:
    X = x+s*1.1
    box(X,13.01,.04,.088,3.64,.15,'steel')
    box(X,13.01,1.8,.065,3.68,.084,'frame')
    box(X,13.01,.94,.045,3.6,.04,'frame')
    for j in range(7):
        z = 11.21+j*.6
        box(X,z,.17,.052,.041,1.68,'frame')
        rod((X,z,1.84),(x,z,2.52),.037,'frame',n=6)
    for z in [11.21,14.81]:
        box(x+s*.43,z,.04,.05,.06,2.21,'frame')
        box(x,z,1.82,2.2,.06,.055,'frame')
    finish('Greenhouse frame',True)
    bed(x+s*.76,13.02,.52,3.25)
box(x,13.01,2.49,.092,3.72,.071,'frame')
finish('Greenhouse ridge',True)
for s in [-1,1]:
    X = x+s*1.1
    box(X,13.01,.17,.009,3.6,1.67,'glass')
    poly([(X,11.21,1.84),(X,14.81,1.84),(x,14.81,2.52),(x,11.21,2.52)],'glass')
    for z in [11.21,14.81]:
        box(x+s*.76,z,.04,.66,.01,1.8,'glass')
        poly([(X,z,1.84),(x,z,2.52),(x,z,1.84)],'glass')
box(x,14.81,.04,.86,.01,1.8,'glass')
finish('Glazing',True)

# New playground and Kids House from CS Environment Elements. Bring across
# the detailed meshes and original UVs. Godot builds LODs from these meshes.
def play_prop(library, parts, x, z):
    path = Path(firepit_build.__file__).parent/'assets'/library
    with bpy.data.libraries.load(str(path)) as (src, dst):
        dst.objects = parts
    for obj in dst.objects:
        obj.parent = None
        obj.location += V((x,-z,.056))
        bpy.context.collection.objects.link(obj)
        if obj.name != 'Flowers':
            obj.name += '-col'
        for slot in obj.material_slots:
            for node in slot.material.node_tree.nodes:
                if node.type == 'TEX_IMAGE' and not node.image.packed_file:
                    node.image.pack()

play_prop('playground/playground_new.blend',
          ['SwingSetNew_Fixed','SwingSetNew_Swing_1','SwingSetNew_Swing_2'],-1.80,-10.78)
play_prop('playground/playground_new.blend',['SandboxNew_Fixed'],-3.04,-7.61)
play_prop('garden/kids_house.blend',['House','DoorTop','DoorBottom','Flowers'],-.18,-7.80)

# Rounded play mat, with a slim flush border around the perimeter.
def mat_ring(inset, h):
    ring = []
    for j,(sx,sz) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
        for k in range(9):
            a = (j+k/8)*pi/2
            ring.append((-1.76+sx*2.52+(.44-inset)*cos(a),
                         -8.91+sz*2.56+(.44-inset)*sin(a), h))
    return ring
base,edge,inside = mat_ring(0,.016),mat_ring(0,.056),mat_ring(.075,.056)
for i in range(len(base)):
    poly([base[i-1],base[i],edge[i],edge[i-1]],'graphite')
    poly([edge[i-1],edge[i],inside[i],inside[i-1]],'matEdge')
poly(inside,'playMat')
finish('Play surface',True)
# Patio and service areas
# Terrace furniture. Local coordinates are forward, along the seat, up.
def seat(x,z,angle,length,bench=False):
    forward = V((cos(angle),sin(angle),0))
    along = V((-sin(angle),cos(angle),0))
    up = V((0,0,1))
    def at(f,s,h):
        return V((x,z,h))+forward*f+along*s
    def rail(p,q,side,width=.036,depth=.035):
        plank((p+q)/2,q-p,side,(p-q).length,width,depth,'graphite',.002)
    supports = [-length/2+.065,length/2-.065]
    if bench:
        supports = [-length/2+.13,0,length/2-.13]
    lean = up*cos(.20)-forward*sin(.20)
    # Back posts rise behind the slats. Legs splay towards rubber feet.
    for s in supports:
        for sign in (-1,1):
            foot = at(.213*sign,s,.066)
            rail(foot,at(.183*sign,s,.444),along)
            drum(foot.x,foot.y,.048,.024,.021,'rubber',12)
        rail(at(-.227,s,.443),at(.23,s,.443),along)
        rail(at(-.22,s,.443),at(-.22,s,.443)+lean*.494,along)
        if bench:
            rail(at(-.22,s,.697),at(.186,s,.697),along,.032,.031)
            rail(at(.186,s,.444),at(.186,s,.696),along,.032,.031)
            plank(at(.011,s,.73),forward,along,.4,.069,.028,'larch',.005)
    for f in [-.166,.164]:
        rail(at(f,supports[0],.409),at(f,supports[-1],.409),forward,.033,.052)
    for i in range(6):
        f = -.172+i*.076
        plank(at(f,0,.479),along,forward,length,.068,.036,grain.choice(['larch','teak']),.005)
        for s in supports:
            drum(*at(f,s,.497),.0046,.0015,'zinc',8)
    for i in range(5):
        p = at(-.184,0,.443)+lean*(.119+i*.083)
        plank(p,along,lean,length,.074,.035,grain.choice(['larch','teak']),.005)
        normal = along.cross(lean)
        for s in supports:
            screw = p+s*along+.0175*normal
            rod(screw,screw+normal*.0015,.0048,'zinc',n=8)
    finish('Garden bench' if bench else 'Dining chair',True)

seat(-14.59,4.52,0,3.32,True)
seat(-13.28,3.57,pi/2,.51)
seat(-13.28,5.53,-pi/2,.51)
# Circular pedestal table with a rolled metal rim and inset wood strips.
tx,tz = -13.38,4.55
drum(tx,tz,.048,.31,.024,'graphite',48)
rod((tx,tz,.072),(tx,tz,.122),.21,'graphite',.058,32)
drum(tx,tz,.12,.052,.59,'graphite')
drum(tx,tz,.707,.258,.048,'graphite')
drum(tx,tz,.755,.57,.036,'graphite',72)
for i in range(-6,7):
    offset = i*.086
    # Cut the strip ends to the rim radius.
    for j in range(8):
        a,b = offset-.04+j*.01,offset-.03+j*.01
        za,zb = (.566**2-a*a)**.5,(.566**2-b*b)**.5
        outline = [(a,-za),(b,-zb),(b,zb),(a,za)]
        poly([(tx+x,tz+z,.813) for x,z in outline],'larch',
             [(z/grain_scale,x/.92) for x,z in outline])
        for k in [1,3]+([0] if j==0 else [])+([2] if j==7 else []):
            edge = [outline[k-1],outline[k]]
            poly([(tx+x,tz+z,h) for h,row in [(.79,edge),(.813,edge[::-1])] for x,z in row],'cedar')
finish('Patio table',True)

# Standing-seam carport. Drive in along -X through the existing east gate.
def roof_height(x):
    return 3.04 + .041*x

for x in [-4.94,1.39]:
    # Align the gate-side post with the pedestrian-gate pier to widen the drive-in opening.
    entrance_z = 9.55 if x == 1.39 else 10.58
    for z in [entrance_z,15.37]:
        box(x,z,.05,.224,.224,.12,'graphite')
        box(x,z,.16,.154,.154,roof_height(x)-.35,'graphite')
    box(x,12.55,roof_height(x)-.25,.18,6.17,.23,'graphite')
finish('Carport supports',True)

def roof_strip(z, width, offset, thickness, material):
    start = len(verts)
    box(-1.775,z,offset,6.96,width,thickness,material)
    for i in range(start,len(verts)):
        x,y,h = verts[i]
        verts[i] = (x,y,h+roof_height(x))

roof_strip(12.55,6.14,-.095,.095,'graphite')
for j in range(17):
    roof_strip(9.49+j*.3825,.026,0,.043,'graphite')
for j in range(44):
    roof_strip(9.554+j*.13935,.133,-.124,.029,'timber')
for z in [9.47,15.63]:
    roof_strip(z,.082,-.246,.298,'graphite')
    roof_strip(z,.104,.052,.022,'zinc')
for x in [-5.21,1.66]:
    box(x,12.55,roof_height(x)-.25,.094,6.2,.302,'graphite')
for z in [10.58,12.98,15.37]:
    roof_strip(z,.115,-.26,.136,'graphite')
drum(-5.09,15.37,.05,.05,2.61,'graphite')
finish('Carport roof')

# Rounded mouldings with tapered walls. The front faces the pedestrian gate path.
def moulding(x,z,levels,m):
    rings = []
    for h,w,d,r in levels:
        ring = []
        for j,(sx,sz) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
            for i in range(5):
                a = (j+i/4)*pi/2
                ring.append((x+sx*(w/2-r)+r*cos(a),z+sz*(d/2-r)+r*sin(a),h))
        if rings:
            prev = rings[-1]
            for i in range(len(ring)):
                poly([prev[i-1],prev[i],ring[i],ring[i-1]],m)
        rings.append(ring)
    poly(rings[0][::-1],m)
    poly(rings[-1],m)

box(.535,8.85,.017,1.57,.82,.03,'paving')
for X,lid in [(.16,'recycle'),(.91,'amber')]:
    z = 8.84
    moulding(X,z,[(.065,.422,.455,.054),(.1,.47,.49,.068),(.91,.574,.63,.055),
                  (.954,.595,.64,.06)],'polymer')
    moulding(X,z,[(.926,.61,.654,.044),(.97,.623,.67,.045)],'rubber')
    moulding(X,z,[(.968,.635,.688,.046),(1.001,.64,.69,.046),
                  (1.025,.61,.654,.057),(1.047,.50,.53,.084)],lid)
    for s in [-1,1]:
        # Recessed hubs and rubber tyres.
        for start,end,r,m in [(.19,.28,.112,'rubber'),(.279,.286,.07,'polymer'),(.286,.29,.026,'zinc')]:
            rod((X+s*start,z+.226,.16),(X+s*end,z+.226,.16),r,m,n=24)
        box(X+s*.212,z+.338,.91,.047,.124,.082,'polymer')
        box(X+s*.196,z-.319,.846,.032,.022,.087,'polymer')
        box(X+s*.139,z,1.047,.024,.448,.009,lid)
    rod((X-.259,z+.392,.972),(X+.259,z+.392,.972),.021,'polymer',n=16)
    box(X,z-.346,.976,.198,.053,.024,lid)
    box(X,z-.36,.964,.15,.018,.012,'rubber')
    box(X,z-.309,.783,.115,.008,.077,'frame')
    for j in range(8):
        box(X-.044+j*.012,z-.314,.795,.004 if j%3 else .009,.003,.039,'rubber')
finish('Wheelie bins',True)
for z in [12.42,13.34,14.26]:
    for i in range(7):
        for s in (-1,1):
            box(-23.19+s*.4,z,.03+i*.126,.04,.78,.109,'cedar')
            box(-23.19,z+s*.4,.03+i*.126,.86,.04,.109,'oak')
    box(-23.19,z,.04,.76,.76,.59,'soil')
finish('Compost bays',True)

# Closed steel workshop. End doors face east towards the gravel yard.
wx,wz = -19.28,13.15
box(wx,wz,.025,5.38,2.24,2.315,'containerSteel')
finish('Closed workshop',True)

# Full corrugations folded into the two long sides, plus corner castings.
for sign in (-1,1):
    for h in [.055,2.25]:
        box(wx,wz+sign*1.14,h,5.44,.095,.113,'graphite')
        box(wx+sign*2.70,wz,h,.09,2.29,.113,'graphite')
    for s in (-1,1):
        box(wx+s*2.666,wz+sign*1.119,.057,.118,.137,2.3,'graphite')
        for h in [.048,2.235]:
            box(wx+s*2.663,wz+sign*1.119,h,.147,.152,.135,'steel')
            box(wx+s*2.663,wz+sign*1.197,h+.048,.075,.005,.038,'rubber')
    for i in range(25):
        x0 = wx-2.60+i*.208
        fold = [(x0+d,wz+sign*(1.12+out)) for d,out in
                [(0,0),(.025,.046),(.124,.046),(.149,0)]]
        for (x1,z1),(x2,z2) in zip(fold,fold[1:]):
            poly([(x1,z1,.167),(x2,z2,.167),(x2,z2,2.251),(x1,z1,2.251)],'containerSteel')
    for x in [wx-2.21,wx+2.21]:
        box(x,wz+sign*1.17,1.93,.36,.038,.21,'steel')
        for i in range(5):
            box(x,wz+sign*1.198,1.95+i*.038,.313,.031,.013,'graphite')
for j in range(24):
    box(wx-2.53+j*.22,wz,2.34,.095,2.19,.027,'graphite')
for j in range(10):
    box(wx-2.704,wz-.954+j*.212,.164,.045,.112,2.087,'containerSteel')
finish('Workshop steelwork')

front = wx+2.70
for s in (-1,1):
    center = wz+s*.546
    box(front,center,.167,.044,1.089,2.083,'rubber')
    box(front+.026,center,.19,.04,1.046,2.038,'containerSteel')
    for j in range(5):
        h = .232+j*.4
        box(front+.049,center,h,.023,1.01,.31,'containerSteel')
        box(front+.052,center,h+.31,.028,1.01,.018,'graphite')
    for h in [.33,.89,1.48,2.037]:
        box(front+.078,wz+s*.992,h,.029,.212,.074,'zinc')
        drum(front+.096,wz+s*1.103,h-.027,.033,.128,'graphite',12)
        for t in [.915,.97]:
            rod((front+.093,wz+s*t,h+.037),(front+.105,wz+s*t,h+.037),.013,'steel',n=6)
    for t in [.192,.804]:
        z = wz+s*t
        drum(front+.106,z,.135,.021,2.147,'zinc',12)
        for h in [.146,.53,1.53,2.197]:
            box(front+.09,z,h-.046,.058,.081,.092,'graphite')
        a = s*(1 if t<.5 else -1)
        h = .944 if t<.5 else .85
        box(front+.134,z+a*.14,h,.043,.31,.043,'zinc')
        box(front+.137,z+a*.2,h-.036,.072,.062,.12,'steel')
finish('Workshop double doors',True)
# Deep borders with layered planting and scattered flower heads
for i in range(32):
    x,z = -22.85+i*.64,-12.97+u(-.16,.16)
    bush(x,z,.02,u(.82,1.72),pick(leaves))
    bush(x,z+.69,.02,u(.34,.7),pick(leaves),pick(['cream','blush','lilac',None]))
finish('North border')
for i in range(35):
    z = -12.02+i*.64
    bush(-22.94,z,.02,u(.76,1.69),pick(leaves))
    bush(-22.19,z,.02,u(.3,.72),pick(leaves),pick(['cream','plum',None]))
finish('Mixed border')
for j in range(19):
    x,z = (-21.78,u(-10.7,9.3)) if j < 10 else (u(-16.9,-4.4),-11.84)
    for k in range(44):
        X,Z = x+u(-.36,.36),z+u(-.32,.32)
        h = u(.24,.63)
        rod((X,Z,.02),(X+.05,Z,h),.006,'stem',n=3)
        rod((X+.05,Z,h),(X+.069,Z,h+.148),.024,pick(['plum','lilac']),.011,5)
finish('Salvia')
for j in range(2,13):
    bush(-5.55,9.76+j*.46,.02,.54,'dark')
finish('Parking hedge')
for i in range(8):
    bush(1.09,-5.58+i*.63,.02,u(.42,.88),'sage','lilac' if i%3==0 else None)
finish('East border')
for i in range(6):
    bush(-1.36+i*.51,6.18,.02,u(.51,.91),pick(leaves),'cream' if i%2 else 'plum')
for i in range(4):
    bush(-2.17+i*.48,8.87,.02,.46,'dark')
finish('Entry planting')
for X in [-11.42,-3.63]:
    for z in [-1.2,-2.14]:
        rod((X,z,.02),(X,z,.45),.21,'brick',.29,18)
        drum(X,z,.42,.31,.06,'brick')
        bush(X,z,.46,.64,'sage','blush')
finish('Hedges and terrace pots')

for x in [-20.25,-17.05]:
    for z in [-.6,3.4,7.4]:
        for i in range(760):
            X,Z = x+u(-1.42,1.42),z+u(-1.71,1.71)
            h = u(.09,.34)
            for k in range(4):
                a = u(0,tau)
                poly([(X-.014,Z,.02),(X+.014,Z+.014,.02),(X+.107*cos(a),Z+.107*sin(a),h)],pick(['stem','grass','grass','straw']))
            if i%8==0:
                rod((X,Z,.02),(X,Z,h+.11),.004,'stem',n=3)
                rod((X,Z,h+.105),(X,Z,h+.143),.01,pick(['cream','gold','lilac']),.038,5)
        finish('Orchard grasses')

# Existing six orchard positions plus the two taller trees on the north lawn.
# x, z, seed, crown form, height, spread, first fork, trunk radius, leaf tint, flowers
mats['OrchardBark'] = garden_trees.bark_material()
for settings in [
    (-20.25,-.6,173,'OAK',3.65,2.77,1.18,.165,'sage','cream'),
    (-20.25,3.4,348,'MAPLE',3.90,2.58,1.02,.148,'dark',None),
    (-20.25,7.4,582,'OAK',3.30,2.74,.94,.158,'lime','blush'),
    (-17.05,-.6,729,'MAPLE',3.43,2.42,1.14,.134,'sage','blush'),
    (-17.05,3.4,502,'OAK',3.70,2.68,1.23,.163,'lime','cream'),
    (-17.05,7.4,169,'MAPLE',3.61,2.57,1.12,.152,'dark',None),
    (-13.41,-11.32,45,'OAK',5.65,4.27,1.72,.268,'lime',None),
    (-6.98,-11.51,97,'MAPLE',4.90,3.53,1.51,.207,'sage',None),
]:
    garden_trees.grow(mats,*settings)

# Recess trims follow the actual window schedule.
for w in json.loads((root/'data/scene.json').read_text())['windows']:
    x,h,z = w['position']
    width, height = w['width'], w['height']
    side = x < -11
    def trim(offset,y,length,t):
        if side:
            box(-11.215,z+offset,y,.09,length,t,'steel')
        else:
            box(x+offset,-.215 if z<0 else 9.215,y,length,.09,t,'steel')
    for s in [-1,1]:
        trim(s*(width/2+.028),h,.07,height)
    trim(0,h+height,width+.126,.07)
    trim(0,h-.049,width+.126,.049)
# Plinth, entry canopy with slatted soffit, flashing and two wall sconces.
for x in [-11.2,-3.8]:
    box(x,4.5,.015,.048,9.43,.31,'slate')
for z in [-.2,9.2]:
    box(-7.5,z,.015,7.4,.048,.31,'slate')
box(-3.03,4.71,3.16,1.59,2.77,.105,'steel')
for i in range(17):
    box(-3.74+.087*i,4.71,3.124,.079,2.69,.041,'oak')
for z in [3.92,5.75]:
    box(-3.761,z,2.01,.094,.116,.32,'steel')
    box(-3.71,z,2.07,.053,.1,.2,'cream')
for z in [4.354,5.346]:
    box(-3.782,z,.604,.095,.084,2.066,'steel')
box(-3.782,4.85,2.67,.095,1.076,.084,'steel')
finish('Window surrounds and entrance')
bpy.ops.export_scene.gltf(filepath=str(root/'models/generated/garden.glb'),export_format='GLB',export_yup=True)

# Keep a self-contained editable preview. Godot uses the shared external maps
# instead, so these texture nodes are added after export.
leaf_image = bpy.data.images.load(str(root/'textures/ground/apple.png'))
leaf_image.pack()
atlas = bpy.data.images.load(str(root/'textures/ground/garden.png'))
atlas.pack()
lounge_image = bpy.data.images.load(str(root/'textures/ground/lounge.png'))
lounge_image.pack()
for key in leaves + woodwork + list(lounge_maps) + ['lawn','meadow','gravel','sand','chips','timber','cedar','oak','tile','paving','stone','slate']:
    mat = mats[key]
    mat.use_nodes = True
    nodes, link = mat.node_tree.nodes, mat.node_tree.links.new
    bsdf = nodes.get('Principled BSDF')
    tex = nodes.new('ShaderNodeTexImage')
    tex.location = (-620,120)
    tint = nodes.new('ShaderNodeMixRGB')
    tint.location = (-320,140)
    tint.blend_type = 'MULTIPLY'
    tint.inputs[0].default_value = 1
    tint.inputs[2].default_value = mat.diffuse_color
    link(tex.outputs[0],tint.inputs[1])
    link(tint.outputs[0],bsdf.inputs['Base Color'])
    if key in leaves:
        tex.image = leaf_image
        link(tex.outputs[1],bsdf.inputs['Alpha'])
        continue
    tex.image = atlas
    tex.projection = 'BOX'
    coords = nodes.new('ShaderNodeTexCoord')
    coords.location = (-2100,100)
    socket = coords.outputs['Object']
    grass = key in ['lawn','meadow']
    wood = key in ['timber','cedar','oak']
    gravel = key in ['gravel','sand','chips']
    if key in woodwork:
        tex.projection = 'FLAT'
        socket = coords.outputs['UV']
        wood = True
    if key in lounge_maps:
        tex.image = lounge_image
        if key == 'louvers':
            tex.projection = 'FLAT'
            socket = coords.outputs['UV']
    if grass:
        tint.inputs[2].default_value = (.54,.87,.61,1)
    for i,(op,val) in enumerate([('MULTIPLY',(.5 if key in woodwork else .33,)*3),('FRACTION',(0,)*3),('SUBTRACT',(.5,)*3),('ABSOLUTE',(0,)*3),('MULTIPLY',(.96,)*3),
                                ('ADD',(.01 if grass or wood else .51,.51 if grass or gravel else .01,.01))]):
        if key in lounge_maps and op == 'ADD':
            x,y = lounge_maps[key]
            val = (.01+x,.01+y,.01)
        node = nodes.new('ShaderNodeVectorMath')
        node.operation = op
        node.location = (-1880+i*201,120)
        link(socket,node.inputs[0])
        node.inputs[1].default_value = val
        socket = node.outputs[0]
    link(socket,tex.inputs[0])
bpy.ops.wm.save_as_mainfile(filepath=str(root/'captures/garden.blend'),compress=True)
