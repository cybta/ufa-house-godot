"""Run in Blender 4.4 from the project root. Plan coordinates in mm, measured from window/high wall."""
import bpy, bmesh, numpy as np, random
from math import *
from mathutils import Vector
from pathlib import Path
root = Path(__file__).resolve().parents[1]
src = root / 'ref/Bedrooms/Bedroom-C'
bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(17)
rng = np.random.default_rng(12)
oak = bpy.data.images.load(str(src.parent / 'Bedroom-A/oak.png'))
oak.pack()
# Interlaced threads with variation along both yarn directions
y,x = np.indices((512,512))
weave = bpy.data.images.new('Basketweave',512,512)
v = .79 + .065*np.cos(x*pi/2)*np.cos(y*pi/4)+.065*np.cos(y*pi/2)*np.sin(x*pi/4)
v += rng.normal(0,.068,v.shape)+rng.normal(0,.035,(512,1))+rng.normal(0,.035,(1,512))
weave.pixels.foreach_set(np.stack([v,v,v,np.ones_like(v)],2).astype('f').ravel())
weave.pack()
def mat(name,color,tex=None,rough=.7,metal=0,emit=0):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    tree=m.node_tree
    bs=tree.nodes.get('Principled BSDF')
    rgba=[(i/255)**2.2 for i in bytes.fromhex(color)]+[1]
    m.diffuse_color=rgba
    bs.inputs['Base Color'].default_value=rgba
    bs.inputs['Roughness'].default_value=rough
    bs.inputs['Metallic'].default_value=metal
    if tex:
        im=tree.nodes.new('ShaderNodeTexImage')
        im.image=tex
        im.location=(-680,240)
        mix=tree.nodes.new('ShaderNodeMixRGB')
        mix.blend_type='MULTIPLY'
        mix.inputs[0].default_value=1
        mix.inputs[2].default_value=rgba
        mix.location=(-360,240)
        tree.links.new(im.outputs[0],mix.inputs[1])
        tree.links.new(mix.outputs[0],bs.inputs[0])
    if emit:
        bs.inputs['Emission Color'].default_value=rgba
        bs.inputs['Emission Strength'].default_value=emit
    return m
wood=mat('Pale oak','fff4ea',oak,.45)
rib=mat('Honey oak','d3ae90',oak)
cream=mat('Warm porcelain','f6e8d8')
pink=mat('Dusty rose','ca9391')
paint=mat('Powder pink wall','e3c9b9')
motif=mat('Moonlight','ffedcf',emit=.24)
plush=mat('Velvet blush','e4a6a0',weave,.84)
rug=mat('Vanilla boucle','ffebd4',weave,.89)
wool=mat('Rose muslin','ffc2bf',weave,.86)
white=mat('Cream percale','fffaec',weave)
tan=mat('Caramel','c48e65',weave)
dark=mat('Cocoa','624136')
leaf=mat('Sage','66815a')
lit=mat('Warm diffuser','ffdbab',emit=1.65)
halo=mat('Ribbon','ffca83',emit=2.3)
groups={}
group='Joinery'
def pos(p):
    x,y,z=p
    return Vector((x,-y,z))*.001
def mesh(name,verts,faces,m,bevel=0,smooth=False,horiz=False):
    me=bpy.data.meshes.new(name)
    me.from_pydata([pos(p) for p in verts],[],faces)
    me.materials.append(m)
    bm=bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.normal_update()
    if bevel:
        bmesh.ops.bevel(bm,geom=list(bm.edges),offset=bevel*.001,segments=7 if bevel>9 else 2,profile=.5,affect='EDGES')
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(me)
    bm.free()
    me.update()
    uv=me.uv_layers.new()
    offset=random.random()
    for f in me.polygons:
        f.use_smooth=smooth
        n=abs(f.normal.x),abs(f.normal.y),abs(f.normal.z)
        for i in f.loop_indices:
            x,y,z=me.vertices[me.loops[i].vertex_index].co
            u,w=(x,y) if n[2]==max(n) else (y if n[0]>n[1] else x,z)
            if horiz:u,w=w,u
            if m in (wood,rib):u,w=u/1.34,w/2.01
            else:
                scale=.44 if m in (wool,rug) else .23
                u,w=u/scale,w/scale
            uv.data[i].uv=(offset+u,w)
    if smooth and bevel:
        # Keep broad upholstery surfaces flat with softly rounded borders.
        normals=[]
        for f in me.polygons:
            for i in f.loop_indices:
                n=me.vertices[me.loops[i].vertex_index].normal.copy()
                for axis in range(3):
                    if abs(n[axis])>.94:
                        n=Vector(tuple(copysign(1,n[axis]) if j==axis else 0 for j in range(3)))
                        break
                normals.append(n)
        me.normals_split_custom_set(normals)
    ob=bpy.data.objects.new(name,me)
    bpy.context.collection.objects.link(ob)
    groups.setdefault(group,[]).append(ob)
    return ob
def box(m,x,y,z,a,b,c,r=1,h=False,rise=0):
    verts=[(x+i*a/2,y+j*b/2,z+k*c/2+i*rise/2) for k in (-1,1) for j in (-1,1) for i in (-1,1)]
    return mesh(m.name,verts,[(0,1,3,2),(4,6,7,5),(0,1,5,4),(2,3,7,6),(0,2,6,4),(1,3,7,5)],m,min(r,a*.42,b*.42,c*.42),r>9,h)
def tube(m,a,b,r,n=12,r2=None):
    a,b=Vector(a),Vector(b)
    axis=(b-a).normalized()
    u=axis.orthogonal().normalized()
    v=axis.cross(u)
    pts=[p+rad*(u*cos(i*tau/n)+v*sin(i*tau/n)) for p,rad in [(a,r),(b,r if r2 is None else r2)] for i in range(n)]
    faces=[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    mesh('Turned',pts,faces+[tuple(range(n)),tuple(range(n,2*n))],m,0,True)
def cloth(m,fn,N,M,closed=False):
    pts=[fn(i/N,j/M) for i in range(N+1) for j in range(M+1)]
    k=M+1
    faces=[(p,p+k,p+k+1,p+1) for p in range(N*k) if p%k<M]
    if closed:faces.extend([(i*k+M,(i+1)*k+M,(i+1)*k,i*k) for i in range(N)])
    return mesh(m.name,pts,faces,m,0,True)

def ball(m,x,y,z,w,d,h,n=20):
    def profile(u,v):
        lat=(u-.5)*pi*.999
        return (x+w*cos(lat)*cos(tau*v),y+d*cos(lat)*sin(tau*v),z+h*sin(lat))
    cloth(m,profile,n//2,n,True)

def extrude(m,outline,start,end,axis='x',edge=0):
    def coord(a,b,c):
        if axis=='x':return c,a,b
        if axis=='y':return a,c,b
        return a,b,c
    n=len(outline)
    vs=[coord(a,b,c) for c in (start,end) for a,b in outline]
    fs=[tuple(range(n)),tuple(reversed(range(n,2*n)))]
    fs.extend((i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n))
    return mesh(m.name,vs,fs,m,edge)

def arch(center,r,bottom,spring,rise):
    return [(center-r,bottom),(center+r,bottom)]+[(center+r*cos(i*pi/40),spring+rise*sin(i*pi/40)) for i in range(41)]

def ribbon(m,curve,a,b,axis='x'):
    n=len(curve)
    q=[(x,u,v) if axis=='x' else (u,x,v) for x in (a,b) for u,v in curve]
    mesh('Edging',q,[(i,i+1,i+1+n,i+n) for i in range(n-1)],m,0,True)

def star(y,z,r,x):
    outline=[(y+sin(i*pi/5)*r*(.43 if i%2 else 1),z+cos(i*pi/5)*r*(.43 if i%2 else 1)) for i in range(10)]
    extrude(motif,outline,x-2,x)

group='Fitted wardrobe'
# 950 mm to radiator edge + 32.5 mm fitting + 200 mm free space.
start=982.5+200
length=3000-start
mid=(start+3000)/2
box(rib,250,mid,41,489,length-34,82,2)
box(wood,266,mid,1434,528,length,2710,2)
box(wood,274,mid,2740,546,length,110,2)
box(rib,531,mid,1380,2,length-9,2612)
def wardrobe_door(y,half):
    # Project the half-circle onto the rectangular perimeter, including both corners.
    radius=180
    spring=2409-radius
    corner=atan2(2681-spring,half)
    angles=sorted([pi*j/80 for j in range(81)]+[corner,pi-corner])
    outer=[(y-half,79),(y+half,79)]
    for a in angles:
        d=min(half/max(abs(cos(a)),1e-9),(2681-spring)/max(sin(a),1e-9))
        outer.append((y+d*cos(a),spring+d*sin(a)))
    def opening(r):
        return [(y-r,91+radius-r),(y+r,91+radius-r)]+[
            (y+r*cos(a),spring+r*sin(a)) for a in angles]
    # One continuous 18 mm door with a 1 mm chamfer and 6 mm recessed panel.
    front=550
    inner=opening(radius)
    rings=[(532,outer),(front,outer),(front,opening(radius+1)),(front-1,inner),(front-6,inner)]
    verts=[(x,u,v) for x,loop in rings for u,v in loop]
    n=len(outer)
    faces=[]
    for k in range(len(rings)-1):
        for i in range(n):
            a=k*n+i
            b=k*n+(i+1)%n
            faces.append((a,b,b+n,a+n))
    faces.extend([tuple(range(n)),tuple(range(len(verts)-n,len(verts)))])
    door=mesh('Recessed arch',verts,faces,cream).data
    door.materials.append(pink)
    panel=door.polygons[-1]
    assert all(abs(door.vertices[i].co.x-.544)<1e-6 for i in panel.vertices)
    assert panel.normal.x>.999
    panel.material_index=1

pitch=(length-10)/4
for i in range(4):
    y=start+5+pitch*(i+.5)
    wardrobe_door(y,pitch/2-2)
    handle=y+(pitch*.5-32)*(1 if i%2==0 else -1)
    tube(rib,(550,handle,1000),(576,handle,1000),12,20)
    ball(wood,579,handle,1000,18,26,26)
# Keep the existing outlet behind the cabinet.
group='Scalloped wall'
box(paint,2694,1915,999,9,3828,1998)
arches=[(0,670,738,272),(670,1510,738,407),(1510,2630,738,560),(2630,3827,738,618)]
for lo,hi,bottom,rise in arches:
    curve=arch((lo+hi)/2,(hi-lo)/2,3,bottom,rise)
    extrude(pink,curve,2654,2684)
    ribbon(halo,[(u,v+2) for u,v in curve[2:]],2657,2685)
    rim=[(u,v+8) for u,v in curve[2:]]
    mesh('Glow line',[(2656,u,v) for u,v in curve[2:]+rim],[(j,j+1,j+42,j+41) for j in range(40)],lit)
for y,z,r in [(243,1380,147),(2067,1650,186),(3430,1565,120)]:
    for q,h,s in [(-.55,0,.49),(0,.2,.66),(.59,.03,.43)]:
        ball(motif,2686,y+r*q,z+r*h,4,r*s,r*s*.8)
for y,z in [(670,1280),(1270,1620),(1580,1410),(2420,1430),(2725,1730),(3020,1540),(3720,1460),(980,1380)]:
    star(y,z,random.randint(18,43),2688)
for y,z in [(1310,919),(1960,1100),(2300,1032),(3140,1117),(3540,1010)]:
    star(y,z,32,2653)
box(cream,2645,1914,32,15,3827,64,2)

group='Oak bed'
box(rib,2170,2000,44,851,1962,83,10)
box(wood,2180,2000,127,960,2100,208,26)
box(white,2166,1981,321,878,1940,252,85)
# A soft rolled pillow at the entry end.
def pillow(u,v):
    a=2*u-1
    t=v*tau
    loft=max(0,1-a**4)**.48
    return (2158+315*a,2784+133*cos(t)*(1-.05*a**2),485+loft*(63+5*cos(24*a+2*t))*sin(t)+5*sin(6*a))
cloth(white,pillow,60,32,True)
# Petal backrest, followed by a higher upholstered end at the entry.
for i in range(6):
    y=1160+i*311
    extrude(plush,arch(y,154,134,528,148),2576,2650,'x',9)
for i,(c,r,h) in enumerate([(1890,185,526),(2395,188,526),(2140,257,602)]):
    extrude(plush,arch(c,r,77,h,175),2956-8*i,3048-8*i,'y',10)
# Channel-quilted throw wrapping around the mattress.
def quilt(u,v):
    y=1305+v*1300
    # Bend the throw around the rounded mattress corner and then drop vertically.
    along=u*1042
    arc=94*pi/2
    theta=min(arc,max(0,along-104))/94
    folds=4*cos(19*pi*v+u*5)+3*cos(32*v+2*u)+1.4*sin(76*v+5*u)
    puff=6*(sin(18*pi*v)**2)+folds
    x=1812-(95+puff)*cos(theta)+max(0,along-104-arc)
    z=372+(95+puff)*sin(theta)-max(0,104-along)
    z+=sin(theta)*(5*sin(9*u+3*v)+4*cos(12*v+4*u))
    return (x,y+6*sin(12*u+4*v),z)
cloth(wool,quilt,76,144)
for v in [0,1]:
    def hem(u,t):
        x,y,z=quilt(u,v)
        return x+6*t,y+4*sin(t*pi)*(v*2-1),z-13*t
    cloth(plush,hem,76,6)
# Rounded oak rail with individually turned uprights.
for y in [1350,2220]:box(wood,1722,y,401,42,45,398,9)
for i in range(1,11):
    y=1350+870*i/11
    tube(wood,(1722,y,220),(1722,y,580),14,16)
box(wood,1722,1785,591,44,912,48,13)
box(wood,1722,1785,240,44,912,44,7)

group='Arched reading niche'
extrude(wood,arch(2215,425,0,1540,422),3811,3828,'y')
for x in [1802,2628]:box(wood,x,3708,790,24,202,1540,2)
outer=arch(2215,425,0,1540,422)[2:]
inner=arch(2215,401,0,1540,398)[2:]
for depth in (3605,3810):
    mesh('Oak arch',[(u,depth,v) for u,v in outer+inner],[(i,i+1,i+42,i+41) for i in range(40)],wood)
for curve in (outer,inner):ribbon(wood,curve,3605,3810,'y')
box(rib,2215,3717,333,817,195,657,2)
for i in [-1,1]:
    box(pink,2215+i*204,3614,357,404,17,605,3)
    tube(wood,(2215+i*26,3590,589),(2215+i*26,3608,589),24,32)
for z in [676,1015,1330]:
    box(wood,2215,3709,z,815,208,23,2,True)
    box(lit,2215,3645,z-13,789,7,5)
for x0,z,count in [(1836,687,6),(1838,1026,5)]:
    x=x0
    for i in range(count):
        h=random.randint(153,246)
        w=random.randint(21,36)
        box(random.choice([cream,pink,rib,white]),x+w/2,3720,z+h/2,w,143,h,3)
        box(cream,x+w/2,3648,z+35,w-4,2,4)
        x+=w+3
for i in range(3):box([cream,wool,wood][i],2187+i*2,3708,700+i*26,186,148,25,3)
tube(pink,(2446,3708,688),(2446,3708,802),79,42)
tube(plush,(2446,3708,802),(2446,3708,826),82,42)
tube(cream,(1948,3709,1342),(1948,3709,1422),52,32,31)
ball(lit,1948,3709,1437,90,82,45,28)
def cottage(x,y,z,w):
    extrude(wood,[(x-w,y0) for y0 in (z,z+1.4*w)]+[(x,z+2.4*w),(x+w,z+1.4*w),(x+w,z)],y-55,y+55,'y',3)
    for dx in [-.42,.42]:
        for h in [.48,1.14]:box(lit,x+w*dx,y-56,z+w*h,.34*w,3,.41*w)
cottage(2147,3706,1027,77)
tube(cream,(2440,3716,1027),(2440,3716,1126),47,24,65)
for i in range(18):
    a=i*2.4
    q=(2440+125*cos(a),3716+95*sin(a),1130+random.randint(0,126))
    tube(leaf,(2440,3716,1110),q,2,6)
    for j in range(3):
        ball(leaf,q[0]+j*10*sin(a),q[1]-j*10,q[2]-j*15,16,14,21,12)


group='Play area'
# The oval rug follows the open zone in the drawing.
def oval(m,x,y,z,w,d,h):
    outline=[(x+w*cos(tau*i/96),y+d*sin(tau*i/96)) for i in range(96)]
    extrude(m,outline,z,z+h,'z',2)
oval(rug,1130,1850,1,520,800,17)
oval(white,1130,1850,18,492,770,3)
oval(rug,1130,1850,21,485,762,5)
# Wooden blocks and dollhouse with recessed front.
extrude(wood,[(1050,26),(1050,203),(1160,306),(1270,203),(1270,26)],1680,1810,'y',4)
for x in [1107,1211]:
    box(rib,x,1811,163,38,5,50,2)
    box(cream,x,1814,163,4,3,50)
    box(cream,x,1814,163,38,3,4)
box(rib,1160,1811,74,45,5,95,2)
for i in [-1,1]:box(wood,1160+i*61,1745,249,125,155,15,2,False,-i*116)
for x,y,z,m in [(932,1690,54,wood),(926,1696,110,cream),(997,1708,54,plush),(896,1795,54,rib)]:
    box(m,x,y,z,56,56,56,4)

def bear(x,y,z,s,bunny=False):
    def piece(m,a,b,c,w,d,h):
        ball(m,x+a*s,y+b*s,z+c*s,w*s,d*s,h*s,16)
    fur=rug if bunny else tan
    front=-1 if bunny else 1
    piece(fur,0,0,86,59,46,74)
    piece(fur,0,0,174,70,53,64)
    piece(cream,0,front*45,157,31,15,22)
    piece(dark,0,front*60,164,9,5,6)
    for i in [-1,1]:
        piece(fur,i*42,front*29,28,30,38,28)
        piece(fur,i*54,0,96,23,26,43)
        piece(dark,i*24,front*51,180,5,5,6)
        if bunny:
            piece(fur,i*68,0,168,18,20,61)
        else:
            piece(fur,i*49,0,218,23,20,23)
            piece(plush,i*49,front*14,218,12,8,13)
bear(2364,3712,1342,1.22,True)
bear(1345,1937,26,.76)
# Braided basket with a bear near the window.
tube(rug,(625,553,5),(625,553,256),151,48,176)
for i in range(16):
    z=13+16*i
    r=151+1.6*i
    oval(rug,625,553,z,r+3,r+3,6)
oval(rib,625,553,255,162,162,3)
for i in range(9):
    a=pi*i/8
    ball(plush,625+170*cos(a),553+170*sin(a),225,20,20,21,12)
bear(625,553,194,1.04)
for side in [-1,1]:
    def loop(u,v):
        t=pi*u
        return (625+side*142+9*cos(tau*v),553+(72+9*sin(tau*v))*cos(t),242+(96+9*sin(tau*v))*sin(t))
    cloth(tan,loop,20,10,True)

group='Window and ceiling'
box(wood,850,33,1970,1290,65,58,4)
for i in range(7):
    box(white,850,53-i*4,1600+i*56,1285,30,67,10)
    tube(rug,(209,55-i*4,1573+i*56),(1491,55-i*4,1573+i*56),6,14)
# Four overlapping lobes form one cloud luminaire on the flat ceiling.
for i,(x,y,r) in enumerate([(684,1785,189),(879,1634,219),(1065,1801,178),(875,1930,166)]):
    tube(wood,(x,y,2729+i),(x,y,2799-i),r,56)
    tube(lit,(x,y,2717+i),(x,y,2732+i),r-6,56)

# Consolidate objects by assembly while keeping the Blender file editable.
for name,obs in groups.items():
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs:o.select_set(True)
    bpy.context.view_layer.objects.active=obs[0]
    bpy.ops.object.join()
    obs[0].name=name


bpy.ops.object.select_all(action='DESELECT')
bpy.context.preferences.filepaths.save_version=0
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        view=area.spaces.active
        view.region_3d.view_distance=6.1
        view.region_3d.view_location=(1.35,-1.9,1.1)
        view.region_3d.view_rotation=Vector((.32,.68,-.83)).to_track_quat('-Z','Y')
        view.shading.color_type='MATERIAL'
bpy.ops.wm.save_as_mainfile(filepath=str(src/'Bedroom-C.blend'),compress=True)
bpy.ops.export_scene.gltf(filepath=str(root/'models/bedroom-c/bedroom-c.glb'),export_format='GLB',export_image_format='AUTO')
# Blender 4.4 drops the multiplier of legacy MixRGB nodes during GLB export.
# Preserve the same linear colour factors as the Blender file.
import struct, json
asset=root/'models/bedroom-c/bedroom-c.glb'
data=asset.read_bytes()
length=struct.unpack_from('<I',data,12)[0]
doc=json.loads(data[20:20+length])
for material in doc['materials']:
    pbr=material['pbrMetallicRoughness']
    if 'baseColorTexture' in pbr:
        pbr['baseColorFactor']=list(bpy.data.materials[material['name']].diffuse_color)
chunk=json.dumps(doc,separators=(',',':')).encode()
chunk+=b' '*(-len(chunk)%4)
tail=data[20+length:]
asset.write_bytes(struct.pack('<4sIII4s',b'glTF',2,20+len(chunk)+len(tail),len(chunk),b'JSON')+chunk+tail)

