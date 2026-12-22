"""Build the office TV in Blender 4.4. Origin on the wall, 1220 mm above the floor."""
import bpy
from pathlib import Path
from math import pi, hypot
root = Path(__file__).resolve().parents[1]
src = root / 'ref/Models/Office'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0

def finish(name, rgb, roughness=.45, metal=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.diffuse_color = (*rgb,1)
    bs = m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value = m.diffuse_color
    bs.inputs['Roughness'].default_value = roughness
    bs.inputs['Metallic'].default_value = metal
    return m

oak = finish('Office natural oak',(1,1,1),.43)
im = oak.node_tree.nodes.new('ShaderNodeTexImage')
im.image = bpy.data.images.load(str(src/'oak.jpg'))
im.image.pack()
im.location=(-550,270)
oak.node_tree.links.new(im.outputs[0],oak.node_tree.nodes.get('Principled BSDF').inputs[0])
body = finish('Graphite polymer',(.019,.019,.021),.55)
metal = finish('Anodised aluminium',(.041,.042,.044),.28,.72)
black = finish('Black rubber',(.006,.006,.007))
glass = finish('Standby glass',(.011,.013,.017),.13,.42)
copper = finish('Brush copper',(.45,.19,.09),.35,.72)
signal = finish('Standby',(.36,.038,.007))
bs = signal.node_tree.nodes.get('Principled BSDF')
bs.inputs['Emission Color'].default_value=(.85,.055,.008,1)
bs.inputs['Emission Strength'].default_value=1.2

# Horizontal, projection from wall, height relative to sightline, in mm.
def part(name,m,x,p,z,w,d,h,edge=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x/1000,-p/1000,z/1000))
    ob=bpy.context.object
    ob.name=name
    ob.dimensions=(w/1000,d/1000,h/1000)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.data.materials.append(m)
    if edge:
        mod=ob.modifiers.new('Eased edges','BEVEL')
        mod.width=edge/1000
        mod.segments=4
        mod.harden_normals=True
        ob.modifiers.new('Flat faces','WEIGHTED_NORMAL')
    return ob

# Left edge covers the existing double socket. The TV axis stays on the desk.
lift=320
panel=part('Oak backing 1850 x 1880 x 20',oak,-345,75,-230,1850,20,1880,1.8)
# Through-hole behind the lower left of the set. Keep a clear drop below it.
bpy.ops.mesh.primitive_cylinder_add(vertices=64,radius=.032,depth=.06,rotation=(pi/2,0,0),location=(-.29,-.075,(lift-150)/1000))
cut=bpy.context.object
bpy.context.view_layer.objects.active=panel
mod=panel.modifiers.new('Cable port 64 mm','BOOLEAN')
mod.operation='DIFFERENCE'
mod.object=cut
bpy.ops.object.modifier_move_to_index(modifier=mod.name,index=0)
bpy.ops.object.modifier_apply(modifier=mod.name)
bpy.data.objects.remove(cut,do_unlink=True)
uv=panel.data.uv_layers.active
for f in panel.data.polygons:
    for i in f.loop_indices:
        x,y,z=panel.data.vertices[panel.data.loops[i].vertex_index].co
        uv.data[i].uv=(.51+z/2.5+y,.5+x/1.93+y)
# 65 mm behind the face leaves room for the plug and the concealed lead.
for x in (-1235,545,-145,145):
    part('Recessed batten',body,x,32.5,-230,36,65,1856,1)
part('Lower return',body,-345,32.5,-1153,1740,65,16,1)
part('Upper return',body,-345,32.5,694,1740,65,16,1)
part('Bracket plate',metal,0,88,lift,382,6,171,2)
for x in (-100,100):
    part('Mount rail',metal,x,102,lift,31,22,280,2)
part('Concealed plug',black,-1075,26,-1020,38,36,44,6)
lead=bpy.data.curves.new('Power lead','CURVE')
lead.dimensions='3D'
lead.bevel_depth=.0035
lead.bevel_resolution=3
path=lead.splines.new('BEZIER')
points=[(-1075,31,-1034),(-1040,32,-1083),(-948,33,-1085),(-360,33,-1085),
        (-290,33,-1010),(-290,33,lift-218),(-290,42,lift-167),(-290,72,lift-150),(-290,115,lift-150)]
path.bezier_points.add(len(points)-1)
for point,(x,y,z) in zip(path.bezier_points,points):
    point.co=(x*.001,-y*.001,z*.001)
    point.handle_left_type=point.handle_right_type='AUTO'
cable=bpy.data.objects.new('Power lead',lead)
bpy.context.collection.objects.link(cable)
lead.materials.append(black)
# A narrow reveal separates the window-side cable chase from the screen bay.
part('Shadow line',body,-580,85.15,-230,3,.5,1875,.2)
# 40 inches measures the active display, excluding its frame.
width=1016*16/hypot(16,9)
height=width*9/16
def tv_part(name,m,x,p,z,*dims):
    return part(name,m,x,p,z+lift,*dims)
tv_part('Rear electronics',body,0,128,-48,701,30,347,9)
tv_part('Display shell',metal,0,149,-2,901,14,518,4)
tv_part('Thin bezel',black,0,156,-2,898,2,514,0.8)
tv_part('Display glass',glass,0,157.4,0,width,.8,height,.32)
tv_part('Receiver',body,0,152,-262,52,7,5,1.3)
tv_part('Pilot light',signal,14,155.65,-262,2.4,.4,1.2,.15)
tv_part('Lower trim',copper,0,157.2,-256,29,.6,1.4,.2)
# A bevelled vent strip along the rear housing.
for i in range(32):
    tv_part('Vent',black,(i-15.5)*16,128,125.6,10,9,.5,.18)
# The office desk surface is at p=905..1655 and z=-550 in the wall coordinates.
from math import sin, cos, radians, tau, sqrt
from mathutils import Vector, Matrix
import random
random.seed(26)
stone=finish('Matte porcelain',(.75,.68,.55),.8)
aluminium=finish('Space grey',(.26,.265,.28),.3,.68)
ink=finish('Graphite keycaps',(.033,.035,.04),.64)
linen=finish('Book cloth',(.36,.26,.18),.84)
sage=finish('Eucalyptus',(.092,.155,.066),.68)
fern=finish('New leaves',(.19,.29,.097),.7)
paper=finish('Paper',(.8,.765,.69),.76)
blue=finish('Cool indicator',(.04,.31,.72))
def xyz(x,p,z):
    return Vector((x,-p,z))*.001

def rod(name,m,a,b,r,r2=None,n=24):
    a,b=xyz(*a),xyz(*b)
    bpy.ops.mesh.primitive_cone_add(vertices=n,radius1=r/1000,radius2=(r if r2 is None else r2)/1000,
        depth=(b-a).length,location=(a+b)/2)
    o=bpy.context.object
    o.name=name
    o.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler()
    o.data.materials.append(m)
    for f in o.data.polygons:f.use_smooth=len(f.vertices)==4
    return o

def wire(name,pts,r=2):
    curve=bpy.data.curves.new(name,'CURVE')
    curve.dimensions='3D'
    curve.bevel_depth=r*.001
    curve.bevel_resolution=2
    spline=curve.splines.new('BEZIER')
    spline.bezier_points.add(len(pts)-1)
    for pt,co in zip(spline.bezier_points,pts):
        pt.co=xyz(*co)
        pt.handle_left_type=pt.handle_right_type='AUTO'
    ob=bpy.data.objects.new(name,curve)
    bpy.context.collection.objects.link(ob)
    curve.materials.append(black)

def pivot(ob,origin,rot):
    bpy.context.view_layer.update()
    offset=Matrix.Translation(xyz(*origin))
    ob.matrix_world=offset@rot@offset.inverted()@ob.matrix_world
    return ob

# Map just the LCD regions of the supplied manufacturer front views onto the glass.
def display(name,folder,file,region,span,height,center,yaw=0,radius=0):
    m=finish(name,(1,1,1),.29)
    nodes=m.node_tree.nodes
    tex=nodes.new('ShaderNodeTexImage')
    tex.image=bpy.data.images.load(str(src/'desk-tech'/folder/file))
    tex.image.pack()
    tex.location=(-530,80)
    shader=nodes.get('Principled BSDF')
    for key in ['Base Color','Emission Color']:
        m.node_tree.links.new(tex.outputs[0],shader.inputs[key])
    shader.inputs['Emission Strength'].default_value=.38
    w,h=tex.image.size
    x0,y0,x1,y1=region
    points,faces,coords=[],[],[]
    steps=56 if radius else 1
    for i in range(steps+1):
        u=i/steps
        x=(u-.5)*span
        p=radius-sqrt(radius**2-x*x) if radius else 0
        for j in (0,1):
            points.append(xyz(x,p,height*(j-.5)))
            coords.append(((x0+(x1-x0)*u)/w,1-(y1+(y0-y1)*j)/h))
        k=2*i
        if i: faces.append((k-2,k,k+1,k-1))
    me=bpy.data.meshes.new(name)
    me.from_pydata(points,[],faces)
    uv=me.uv_layers.new()
    for i,l in enumerate(me.loops):uv.data[i].uv=coords[l.vertex_index]
    me.materials.append(m)
    ob=bpy.data.objects.new(name,me)
    bpy.context.collection.objects.link(ob)
    ob.location=xyz(*center)
    ob.rotation_euler.z=yaw

# Xiaomi 34-inch curved shell, circular rear boss and original desktop foot.
def curved(name,m,width,h,p,d,z):
    ob=part(name,m,0,p,z,width,d,h,0)
    import bmesh
    bm=bmesh.new()
    bm.from_mesh(ob.data)
    edges=[e for e in bm.edges if e.calc_length()>.75]
    bmesh.ops.subdivide_edges(bm,edges=edges,cuts=55,use_grid_fill=True)
    for v in bm.verts:v.co.y-=1.5-sqrt(2.25-v.co.x**2)
    bm.to_mesh(ob.data)
    bm.free()
    bevel=ob.modifiers.new('Fine rim','BEVEL')
    bevel.width=.0007
    bevel.segments=2
    bevel.limit_method='ANGLE'
    return ob
part('Mi desk base',metal,0,1081,-545,315,210,10,4)
part('Mi foot pad',black,0,1081,-539,308,203,3,1)
part('Mi upright',metal,0,1028,-399,60,37,285,7)
part('Mi cable inset',black,0,1047,-470,23,2,43,.9)
rod('Mi rear ring',metal,(0,1040,-219),(0,1064,-219),91,100,64)
rod('Mi halo',blue,(0,1063,-219),(0,1066,-219),98,98,64)
curved('G34WQ rear shell',body,806,351,1081,36,-220)
curved('Mi continuous bezel',black,811,358,1101,10,-219)
curved('Lower chin',metal,810,13,1106,2,-391)
display('Mi ultrawide','mi monitor','front.webp',(59,192,741,465),797,336,(0,1108,-215),radius=1500)
wire('Mi signal',[(60,1059,-288),(36,1020,-359),(24,1004,-511),(36,950,-545),(38,899,-553),(41,886,-640)])

# Articulated arm at the rear edge. The two links fold back behind the portrait panel.
part('VESA top jaw',metal,-470,941,-544,87,72,12,4)
part('VESA C spine',metal,-470,898,-575,82,12,82,3)
part('VESA bottom jaw',metal,-470,929,-610,78,66,9,3)
rod('Clamp screw',metal,(-470,940,-633),(-470,940,-576),7)
rod('Clamp pad',black,(-470,940,-578),(-470,940,-571),21)
rod('Swivel foot',metal,(-470,942,-539),(-470,942,-462),35,29)
def link(name,m,a,b,width,depth):
    delta=xyz(*b)-xyz(*a)
    mid=(Vector(a)+Vector(b))*.5
    ob=part(name,m,*mid,width,depth,delta.length*1000,5)
    ob.rotation_euler=delta.to_track_quat('Z','Y').to_euler()
link('Lower link',body,(-470,942,-481),(-706,990,-363),39,50)
rod('VESA elbow',metal,(-706,990,-404),(-706,990,-309),32)
rod('Elbow collar',black,(-706,990,-367),(-706,990,-360),33)
rod('Tension cap',ink,(-706,990,-309),(-706,990,-305),24)
rod('Hex bolt',metal,(-706,990,-305),(-706,990,-302),9,9,6)
link('Gas spring',body,(-706,990,-323),(-565,1115,-168),47,49)
link('Parallelogram',metal,(-706,990,-366),(-565,1115,-211),31,24)
rod('Tilt joint',metal,(-565,1115,-228),(-565,1115,-138),27)
rod('Pivot bolt',ink,(-592,1139,-168),(-538,1091,-168),11)
rod('Pivot socket',black,(-595,1142,-168),(-592,1139,-168),7,7,6)
rod('VESA shaft',metal,(-565,1115,-180),(-590,1197,-180),18)
rod('Pivot flange',body,(-586,1172,-180),(-590,1194,-180),31)
yaw=radians(26)
origin=(-563,1246,-180)
def portrait(name,m,x,p,z,w,d,h,b):
    return pivot(part(name,m,x,p,z,w,d,h,b),origin,Matrix.Rotation(yaw,4,'Z'))
portrait('Philips portrait chassis',body,-563,1232,-180,325,27,540,5)
portrait('Philips rear cover',metal,-563,1207,-180,242,26,391,10)
portrait('VESA plate',black,-563,1187,-180,122,10,122,4)
for dx in (-50,50):
    for dz in (-50,50):
        portrait('Mount bolt',metal,-563+dx,1180,-180+dz,9,5,9,2)
portrait('Portrait bezel',black,-563,1246,-180,324,3,539,1)
portrait('Philips chin',metal,-717,1248,-180,15,2,536,.8)
display('Philips portrait','philips mionitor','front.jpg',(191,65,353,363),297,527,(-556,1245,-180),yaw)
wire('VESA loom',[(-592,1172,-245),(-588,1103,-226),(-698,967,-367),(-472,920,-506),(-471,888,-600)],3)

# 13.6-inch laptop. The tray and key deck share the same hinge axis.
angle=radians(-26)
hinge=(559,1226,-339)
def laptop(name,m,x,p,z,w,d,h,b=0,tilt=0):
    ob=part(name,m,hinge[0]+x,hinge[1]+p,hinge[2]+z,w,d,h,b)
    return pivot(ob,hinge,Matrix.Rotation(angle,4,'Z')@Matrix.Rotation(radians(tilt),4,'X'))
laptop('Stand base',aluminium,0,84,-205,198,181,11,5)
laptop('Riser',aluminium,0,48,-119,92,12,174,4,10)
laptop('Hinge',metal,0,31,-36,121,16,16,6)
laptop('Base hinge',metal,0,60,-198,121,15,12,5)
laptop('Tray',aluminium,0,103,-16,255,207,7,3,28)
for dx in (-108,108):
    laptop('Rubber stop',black,dx,216,-7,26,8,25,3,28)
laptop('MacBook aluminium',aluminium,0,107,-5,304,215,11,5,28)
laptop('Keyboard recess',black,0,70,.8,267,108,1,.4,28)
laptop('Trackpad',metal,0,167,.7,127,80,1,.4,28)
laptop('Trackpad surface',aluminium,0,167,1.1,125,78,.6,.2,28)
for j in range(6):
    for i in range(14):
        if j==5 and i in (5,6,7,8):continue
        space=j==5 and i==4
        laptop('Scissor key',ink,(i-6.5)*18.5+(37 if space else 0),26+j*17,2,90 if space else 16.8,15.3,1.8,.65,28)
laptop('Retina lid',aluminium,0,0,100,304,6,201,2.7,-9)
laptop('Display surround',black,0,3.3,100,302,1.5,199,.65,-9)
laptop('Dark Retina glass',glass,0,4.2,104,295,.6,188,.25,-9)
laptop('Camera notch',black,0,4.7,194,30,1,8,.4,-9)

# Compact mechanical keyboard and mouse.
part('Keyboard chassis',body,6,1480,-538,344,122,24,5)
def legend(char,x,p):
    font=bpy.data.curves.new('Legend','FONT')
    font.body=char
    font.align_x='CENTER'
    font.align_y='CENTER'
    font.size=.005
    font.resolution_u=2
    font.materials.append(stone)
    obj=bpy.data.objects.new('Legend',font)
    bpy.context.collection.objects.link(obj)
    obj.location=xyz(x,p,-516.85)
legends=['  1 2 3 4 5 6 7 8 ',' 1234567890-=',' QWERTYUIOP[]',' ASDFGHJKL','  ZXCVBNM','']
for row in range(6):
    for col in range(18):
        if row==5 and 4<=col<=8:continue
        space=row==5 and col==3
        if col<len(legends[row]) and legends[row][col]!=' ':
            legend(legends[row][col],-155+col*19,1432+row*19)
        part('Keycap',ink,-155+col*19+(47.5 if space else 0),1432+row*19,-522,111 if space else 17,17,10,2)
bpy.ops.mesh.primitive_uv_sphere_add(segments=28,ring_count=14,location=xyz(267,1495,-539))
mouse=bpy.context.object
mouse.name='Mouse'
mouse.scale=(.034,.058,.024)
mouse.data.materials.append(body)
for poly in mouse.data.polygons:poly.use_smooth=True
part('Mouse wheel',black,267,1475,-515,7,17,5,2)
part('Mouse indicator',blue,267,1512,-516,4,7,1,.4)
# The shelves stay entirely inside the 690 mm window-side panel.
walnut=finish('Shelf walnut',(.168,.077,.038),.4)
def book(x,z,width,cover):
    part('Pages',paper,x,175,z+14,width-4,145,22,1)
    for h in (1,27):
        part('Cover',cover,x,175,z+h,width,150,3,1)
    part('Book spine',cover,x,250,z+14,width,4,27,1)
    part('Foil',copper,x,252,z+14,width*.32,1,3)
for z in (-450,-105,230):
    part('Floating shelf',walnut,-925,173,z,542,176,26,3)
    part('Brushed inlay',copper,-925,261,z-7,536,1,2,.4)
book(-1004,-437,259,body)
book(-990,-408,249,linen)
book(-1006,-379,231,sage)
rod('Stone cup',stone,(-775,170,-437),(-775,170,-337),44,53,48)
rod('Cup recess',linen,(-775,170,-336),(-775,170,-335),46,46,48)
# Hand-thrown profile and an open brass ring sculpture.
def pottery(x,p,z,profile,m):
    points,faces=[],[]
    for i,(r,h) in enumerate(profile):
        for j in range(48):
            points.append(xyz(x+r*cos(tau*j/48),p+r*sin(tau*j/48),z+h))
            k=i*48+j
            l=i*48+(j+1)%48
            if i:faces.append((k-48,k,l,l-48))
    me=bpy.data.meshes.new('Wheel thrown')
    me.from_pydata(points,[],faces)
    me.materials.append(m)
    for f in me.polygons:f.use_smooth=True
    bpy.context.collection.objects.link(bpy.data.objects.new('Vessel',me))
pottery(-786,171,-92,[(41,0),(46,10),(58,40),(60,62),(55,85),(39,108),(24,123),(22,157),(17,157),(17,130),(0,115)],stone)
book(-1037,-92,212,linen)
book(-1031,-63,198,body)
pottery(-1031,170,-34,[(31,0),(43,12),(50,46),(48,65),(36,77),(18,87),(18,105),(12,105),(0,98)],sage)
part('Sculpture plinth',body,-823,168,254,188,93,22,2)
bpy.ops.mesh.primitive_torus_add(major_radius=.082,minor_radius=.014,major_segments=56,minor_segments=14,location=xyz(-823,168,354),rotation=(pi/2,0,.26))
ring=bpy.context.object
ring.name='Copper loop'
ring.data.materials.append(copper)
for f in ring.data.polygons:f.use_smooth=True
pottery(-1063,179,243,[(42,0),(51,12),(65,96),(61,105),(55,105),(49,89),(0,89)],stone)
rod('Soil',body,(-1063,179,332),(-1063,179,335),52)
for i in range(14):
    a=i*2.4
    length=random.uniform(65,147)
    end=(-1063+length*cos(a),179+length*.54*sin(a),random.uniform(403,556))
    rod('Stem',sage,(-1063,179,331),end,1.8,.7,7)
    for j in range(5):
        u=.32+j*.165
        b=a+j*2.42
        at=Vector((-1063,179,331)).lerp(Vector(end),u)
        direction=Vector((cos(b)*44,sin(b)*36,random.uniform(9,43)))
        side=Vector((-sin(b)*14,cos(b)*14,0))
        mid=at+direction*.52
        pts=[at,mid-side,at+direction,mid+side,mid+Vector((0,0,8))]
        leafmesh=bpy.data.meshes.new('Leaf')
        leafmesh.from_pydata([xyz(*v) for v in pts],[],[(0,1,4),(1,2,4),(2,3,4),(3,0,4)])
        leafmesh.materials.append(fern if i%3 else sage)
        bpy.context.collection.objects.link(bpy.data.objects.new('Leaf',leafmesh))

bpy.ops.object.select_all(action='DESELECT')
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.region_3d.view_distance=3.1
        area.spaces.active.shading.color_type='TEXTURE'
bpy.ops.wm.save_as_mainfile(filepath=str(src/'Office TV.blend'),compress=True)
# Combine fixed hardware for rendering. The editable source retains its parts.
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active=panel
bpy.ops.object.convert(target='MESH')
bpy.context.view_layer.objects.active=panel
bpy.ops.object.join()
panel.name='Office TV assembly'
bpy.ops.export_scene.gltf(filepath=str(root/'models/office/office-tv.glb'),export_format='GLB',export_image_format='AUTO')
