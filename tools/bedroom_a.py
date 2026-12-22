"""Run in Blender 4.4 from the project root. Plan coordinates in mm, measured from window/low wall."""
import bpy, bmesh, numpy as np, random
from math import *
from mathutils import Vector
from pathlib import Path
root = Path(__file__).resolve().parents[1]
src = root / 'ref/Bedrooms/Bedroom-A'
bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(17)
rng = np.random.default_rng(12)
oak = bpy.data.images.load(str(src / 'oak.png'))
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
wood=mat('Natural oak','d6ecff',oak,.48)
rib=mat('Oak recess','8d8a85',oak)
bronze=mat('Patinated bronze','583d26',None,.32,.72)
trim=mat('Black bronze','34281e',None,.33,.62)
# Fine cotton for the sheets, softer slubs for the upholstered bed.
def textile(name,base,noise,yarn):
    tex=bpy.data.images.new(name,512,512)
    lum=base+rng.normal(0,noise,x.shape)+yarn*(np.cos(x*pi/2)*np.cos(y*pi/3)+.35*np.sin(y*pi/2))
    lum=np.clip(lum,0,1)
    tex.pixels.foreach_set(np.stack([lum,lum,lum,np.ones_like(lum)],2).astype('f').ravel())
    tex.pack()
    return tex
percale=textile('Percale',.955,.023,.022)
tweed=textile('Stone tweed',.85,.085,.064)
grey=mat('Warm grey chenille','a7a4a0',tweed,.87)
accent=mat('Smoke grey linen','878580',tweed,.82)
ivory=mat('Milky white cotton','fffaf1',percale,.83)
sand=mat('Oat linen','e1d5c6',percale,.82)
wool=mat('Cashmere beige','cfbdab',weave)
rug=mat('Loop pile','d2cec6',weave)
dark=mat('Graphite','191819',None,.38,.35)
tv=mat('OLED','24242a',None,.13,.6)
led=mat('Light strip','ffbf79',emit=3)
closet_led=mat('Cabinet light','ffb967',emit=4)
pot=mat('Stoneware','e9e1d6',None,.38)
leaf=mat('Olive leaf','545932')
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
# Low wall. The two bedside panels stop at the cabinet and keep the radiator free.
group='Oak feature wall'
box(rib,8,1505,998,14,3010,1994)
for a,b in [(0,130),(610,1070),(1070,1450),(1450,1830),(1830,2290),(2770,3010)]:
    box(wood,21,(a+b)/2,998,12,b-a-2,1994,1)
for y in (370,2530):
    for i in range(24):box(wood,23,y-230+i*20,998,16,14,1993,2)
    # Floating oak cabinets, 400 wide x 420 deep, two recessed fronts.
    box(wood,231,y,442,400,400,280,4,True)
    box(rib,433,y,442,5,392,262)
    for z in (377,507):
        box(wood,443,y,z,16,390,122,3,True)
    tube(bronze,(31,y,1380),(57,y,1380),46,32)
    tube(bronze,(57,y,1380),(135,y,1380),9)
    tube(bronze,(115,y,1430),(177,y,1270),32,32,39)
    tube(led,(177,y,1270),(178,y,1268),32,24)
    box(sand,222,y,596,192,218,27,3)
    box(wool,216,y+7,620,180,210,21,2)
group='Upholstery'
box(rug,1550,1550,8,2200,2140,16,6)
box(trim,1100,1450,73,1860,1530,135,12)
box(grey,1095,1450,202,2100,1700,250,42)
box(ivory,1130,1450,411,2000,1600,220,72)
box(led,59,1450,1165,12,1640,11)
for i in range(6):box(grey,105,1450+(i-2.5)*286,753,116,285,864,44)
# Linen panels retain their own grain across curved surfaces. Close the perimeter
# with a narrow sewn return so the fabric never has a paper-thin silhouette.
def sewn(name,m,faces_xyz,uv,rows,cols):
    stride=cols+1
    count=(rows+1)*stride
    faces=[]
    for i in range(rows):
        for j in range(cols):
            k=i*stride+j
            faces.append((k,k+stride,k+stride+1,k+1))
    faces+= [tuple(count+v for v in reversed(face)) for face in faces]
    edge=list(range(cols))+[i*stride+cols for i in range(rows)]
    edge+=[count-1-j for j in range(cols)]+[i*stride for i in range(rows,0,-1)]
    for i,j in zip(edge,edge[1:]+edge[:1]):
        faces.append((i,j,count+j,count+i))
    obj=mesh(name,faces_xyz,faces,m,0,True)
    me=obj.data
    layer=me.uv_layers.active
    for i,loop in enumerate(me.loops):
        layer.data[i].uv=uv[loop.vertex_index%count]
    return edge

def piping(points,m,radius):
    # Closed, continuous cord following the actual sewn outline.
    verts=[]
    faces=[]
    n=len(points)
    for i,p in enumerate(points):
        tangent=(points[(i+1)%n]-points[i-1]).normalized()
        a=tangent.cross(Vector((1,0,0))).normalized()
        b=tangent.cross(a)
        for j in range(6):
            verts.append(p+radius*(a*cos(tau*j/6)+b*sin(tau*j/6)))
            u=6*i+j
            v=6*i+(j+1)%6
            faces.append((u,v,(v+6)%(6*n),(u+6)%(6*n)))
    mesh('Bound edge',verts,faces,m,0,True)

def ridge(t):
    return (1-2*t*t)*exp(-t*t)

# Each cover is cut as two faces. Gather the cloth in short tapered pleats
# where the fill meets the seam, particularly where the weight sits.
def pillow(x,y,z,w,h,d,m,tilt,roll,turn,seed):
    rnd=random.Random(seed)
    rows,cols=68,46
    front,back,uv=[],[],[]
    pleats=[]
    for side in (-1,1):
        for axis in (0,1):
            for j in range(7 if axis==0 else 5):
                pleats.append((axis,side,rnd.uniform(-.94,.94),rnd.uniform(-.55,.55),
                    rnd.uniform(12,26),rnd.uniform(55,155),rnd.uniform(8,18)))
    for i in range(rows+1):
        q=-cos(pi*i/rows)
        for j in range(cols+1):
            t=-cos(pi*j/cols)
            uv.append((q*w/215,t*h/215))
            py=w*q*(1-.034*t**8)+6*sin(6*t+seed)*q**6+turn*t
            pz=h*t*(1-.07*q*q+.091*q**8)+roll*q+6*sin(5*q+seed)*t**4
            px=tilt*t+q*turn+7*sin(6*q+seed+2*t)+4*sin(t*9+seed)*q**4
            puff=((1-q**4)*(1-t**4))**.45
            folds=0
            for axis,side,at,slope,width,length,amplitude in pleats:
                depth,across=((1-t*side)*h,(q-at)*w) if axis==0 else ((1-q*side)*w,(t-at)*h)
                if depth>length*2:continue
                dist=(across+slope*depth+.0007*depth**2)/(width+depth*.074)
                if abs(dist)<3:
                    folds-=amplitude*ridge(dist)*exp(-(depth/length)**2)
            volume=d*puff*(1-.12*t+.035*sin(q*5+seed))
            volume+=folds*min(1,puff*2.7)
            volume+=puff*(4*sin(9*q+2*t+seed)+3*sin(7*t+q*3))
            front.append(Vector((x+px+volume+1.6,y+py,z+pz)))
            back.append(Vector((x+px-volume*.88-1.6,y+py,z+pz)))
    edge=sewn('Tailored cushion',m,front+back,uv,rows,cols)
    piping([(front[i]+back[i])*.5 for i in edge],m,2.2)

group='Pillows'
pillow(327,1049,761,391,249,121,ivory,-101,-14,9,10)
pillow(340,1840,751,398,251,119,ivory,-111,17,-12,32)
pillow(536,1062,716,342,216,111,sand,-89,20,19,12)
pillow(547,1829,716,345,218,108,sand,-77,-19,-16,52)
pillow(727,1443,697,277,136,88,accent,-53,8,7,26)

group='Bed linen'
# Creases radiate from pressure at the pillows and from the hanging corners.
# Parameters are centre, direction, length, width, and depth in millimetres.
creases=[
    (1050,-410,-.7,197,36,15),(950,-630,.35,165,24,-14),
    (1160,580,-.62,245,30,18),(1740,615,.41,270,50,23),
    (2190,425,.78,305,33,26),(2210,368,.79,288,23,-16),
    (2200,-410,-.57,275,37,22),(2230,-355,-.55,220,28,-15),
    (930,470,-.52,260,50,21),(1000,605,-.4,260,28,-13),
    (1230,-580,.64,330,56,25),(1290,-555,.62,280,32,-14),
    (1020,-80,.86,240,64,15),(1110,174,-.42,270,43,-12),
    (1500,300,.51,450,102,17),(1780,-326,-.51,330,84,20),
    (2030,610,.92,370,54,30),(2045,678,.94,355,32,-17),
    (2070,-630,-.66,320,51,24),(2070,-700,-.68,280,34,-14),
    (2190,-240,-.36,220,36,19),(2180,240,.3,230,43,20)]
def drape(l,a,layer):
    b=abs(a)
    sx=max(0,l-2050)
    sy=max(0,b-751)
    def drop(t):return t-148*(1-exp(-t/137))
    dx,dy=drop(sx),drop(sy)
    sag=hypot(dx,dy)-.27*min(dx,dy)
    z=6*cos(l*.009+a*.005)+5*sin(l*.013-a*.007)
    for cx,cy,angle,length,width,depth in creases:
        along=((l-cx)*cos(angle)+(a-cy)*sin(angle))/length
        if abs(along)>2:continue
        cross=(-(l-cx)*sin(angle)+(a-cy)*cos(angle))/width
        z+=depth*exp(-along**2)*ridge(cross+.33*along**2)
    wave=sin(l*.028+.7*sin(a*.015))+sin(l*.051+a*.005)+.45*sin(l*.083+a*.011)
    f=a+42*sin(.009*a+l*.003)+21*cos(.016*a-.004*l)
    fall=sin(f*.019+.5*sin(l*.012))+.58*sin(f*.04+l*.004)+.38*sin(f*.071+l*.008)
    z+=wave*(2+5*exp(-((b-784)/135)**2))+fall*5*exp(-((l-2100)/160)**2)
    z+=11*sin(a*.014+l*.009)*min(1,sag/180)
    # Round the corner in plan. A radial fold cannot double back through
    # the hanging side when the drop becomes longer than the edge radius.
    x=l-dx
    y=b-dy
    nx,ny=min(1,sx/135),min(1,sy/135)
    if sx and sy:
        radius=hypot(sx,sy)
        theta=atan2(sy,sx)
        bend=sin(2*theta)
        rim=148*(1-exp(-radius/137))*(1+.185*bend**2)
        rim+=min(1,radius/300)*bend*(10+12*cos(12*theta+.003*radius))
        x=2050+rim*cos(theta)
        y=751+rim*sin(theta)
        nx,ny=min(1,radius/135)*cos(theta),min(1,radius/135)*sin(theta)
    z_fade=max(0,1-sqrt(nx*nx+ny*ny))
    normal=Vector((nx,copysign(ny,a),z_fade)).normalized()
    # As the duvet falls, turn the creases around the edge with it.
    # Limit displacement in the bend so the surface keeps a positive radius.
    relief=z*(.34+.66*z_fade**2)
    z=585-sag*.91
    x+=fall*dx*.027*exp(-sy/75)
    y+=wave*dy*.035*exp(-sx/75)
    return Vector((x,1450+copysign(y,a),z))+normal*(layer+relief),normal

def blanket(name,m,rows,cols,kind):
    top,under,uv=[],[],[]
    for i in range(rows+1):
        u=i/rows
        for j in range(cols+1):
            v=j/cols
            a=(2*v-1)*[1100,1084,1135][kind]
            l=[427+2040*u,640+222*u,1470+490*u][kind]
            l+=11*sin(a*.008+kind)+6*cos(a*.019+u*3)
            point,normal=drape(l,a,[0,14,24][kind])
            width=[2040,222,490][kind]
            dist=min(min(u,1-u)*width,min(v,1-v)*2200)
            loft=[23,19,10][kind]
            edge=loft*(1-sqrt(1-max(0,1-dist/(loft*1.35))**2))
            if kind==1:point+=normal*(10*sin(pi*u)+7*sin(v*13)*u)
            if kind==2:point+=normal*(2*cos(l*.31)+2*sin(a*.17))
            top.append(point-normal*(edge*.65))
            under.append(point-normal*(loft+3-edge*.35))
            repeat=430 if kind==2 else 240
            uv.append((u*width/repeat,a/repeat))
    sewn(name,m,top+under,uv,rows,cols)
    if kind==2:
        for j in (0,cols):
            for i in range(0,rows,2):
                start=top[i*(cols+1)+j]
                end=start+Vector((4*sin(i),3*cos(i),-51-7*cos(i*.72)))
                tube(m,start,end,3.8,7,2.4)
                tube(m,end,end+Vector((0,0,-8)),4,7,5)
blanket('Duvet',ivory,135,138,0)
blanket('Turned linen',sand,22,138,1)
blanket('Woven runner',wool,102,135,2)

group='Media and window'
plaster=mat('Warm limewash','f2e7d6')


box(pot,3864,1830,41,12,3659,82,2)
box(pot,2670,3643,41,639,13,82,2)

box(wood,3761,1450,450,236,2000,260,4,True)
for y in (700,1200,1700,2200):box(wood,3636,y,444,12,496,236,2,True)
box(dark,3845,1450,1250,54,1450,824,6)
box(tv,3816,1450,1250,5,1430,804,2)
box(sand,1850,15,1920,1280,48,154,6)
for i in range(4):
    box(sand,1850,42+i*12,1735+i*58,1280,41,95,17)
    tube(sand,(1210,46+i*12,1697+i*58),(2490,46+i*12,1697+i*58),13,18)
def vase(x,y,z):
    for i,(h,r,H,R) in enumerate([(0,46,16,63),(16,63,82,69),(82,69,117,34),(117,34,144,31)]):
        tube(pot,(x,y,z+h),(x,y,z+H),r,32,R)
    for i in range(6):
        a=i*2.4
        p=Vector((x,y,z+135))
        q=Vector((cos(a)*random.uniform(70,170),sin(a)*120,random.uniform(180,340)))
        tube(bronze,p,p+q,2,6,1)
        for j in range(10):
            b=a+j*2.4
            t=p+q*(.2+.08*j)
            e=Vector((cos(b)*46,sin(b)*46,41))
            s=Vector((-sin(b)*10,cos(b)*10,0))
            mesh('Leaves',[t,t+e*.54+s,t+e,t+e*.54-s,t+e*.55+Vector((0,0,6))],[(0,1,4),(1,2,4),(2,3,4),(3,0,4),(3,2,1,0)],leaf)
vase(195,2530,631)
vase(3760,674,580)
tube(pot,(213,370,631),(213,370,718),54,32,38)
for m,z in [(wool,598),(sand,633)]:box(m,3750,2240,z,185,246,34,3)
tube(bronze,(3750,2240,650),(3750,2240,719),55,32)
group='Sloping wardrobe'
def roof(x):return min(2795,1994+.5675*x)
# Make a single watertight extrusion with continuous returns around every
# opening. Only boundary edges get side faces, including the glazing rebates.
def surround(xs,front,depth,bottom,top,sill,head):
    vertices=[]
    for y in (front,front+depth):
        for x in xs:
            h=top(x)
            vertices.extend([(x,y,z) for z in (bottom,bottom+sill,h-head,h)])
    faces=[]
    edges=set()
    n=len(vertices)//2
    for i in range(len(xs)-1):
        for j in range(3):
            if i%2 and j==1:
                continue
            k=4*i+j
            quad=(k,k+4,k+5,k+1)
            faces.extend([quad,tuple(v+n for v in reversed(quad))])
            for u,v in zip(quad,quad[1:]+quad[:1]):
                if (v,u) in edges:
                    edges.remove((v,u))
                else:
                    edges.add((u,v))
    faces.extend((u,v,v+n,u+n) for u,v in sorted(edges))
    return mesh('Continuous bronze surround',vertices,faces,trim,.8)

def slider_bounds(i):
    # 22 mm overlap at each meeting stile. Allow 2 mm at both oak jambs.
    return max(22,9+462*i),min(2328,493+462*i)

def track_depth(i):
    return 3035+29*(i%2)

seal=mat('Brush seals','231e19',None,.85)
box(trim,1175,3340,36,2310,594,72)
box(wood,1175,3370,79,2310,564,24)
for i in range(6):
    x=10+i*466
    if i in (0,5):
        # Full depth exposed oak gables, scribed to the roof.
        h=roof(x)
        box(wood,x,3331,h/2,20,642,h,1,False,roof(x+10)-roof(x-10))
        box(seal,21 if i==0 else 2329,3035,1006,2,23,1820,.3)
    else:
        h=roof(x)-18
        box(wood,x,3369,h/2+36,19,556,h-72,1)
# One fixed transom with shared mullions and an integral track fascia.
xs=[20,39]
for x in (482,944,1406,1868):
    xs.extend([x-11,x+11])
xs.extend([2311,2330])
surround(xs,3017,24,1916,lambda x:roof(x)-2,32,19)
for i in range(5):
    x=235+i*470
    l,r=roof(x-235),roof(x+235)
    # Back panel and angled cap
    box(wood,x,3646,(l+r)/4+36,470,18,(l+r)/2-72,1,False,(r-l)/2)
    box(wood,x,3345,(l+r)/2-12,470,607,21,1,False,r-l)
    shelf=1930
    box(wood,x,3359,shelf,451,550,26,1,True)
    box(closet_led,x,3100,shelf-21,431,12,13)
    if i>=3:
        box(wood,x,3359,2370,448,550,19,1,True)
        box(sand,x,3350,2510,372,440,257,13)
        box(wool,x,3350,2643,382,446,26,5)
    group=f'Slider{i}'
    left,right=slider_bounds(i)
    track=track_depth(i)
    surround([left,left+22,right-22,right],track-12,24,97,lambda x:1915,23,23)
    # Pile on the rear of the leading doors shuts the oblique sightline.
    if i%2==0:
        for edge in (left+11,right-11):
            box(seal,edge,track+13.75,1006,7,3.5,1814,.5)
    # Slim finger grips fit into the inter-track clearance.
    pull=right-11 if i<4 else left+11
    box(bronze,pull,track-12.4,1060,12,1,352,.4)
    box(seal,pull,track-13,1060,6,.4,337,.15)
    group='Sloping wardrobe'
    tube(bronze,(x-226,3345,shelf-78),(x+226,3345,shelf-78),13,16)
    if i>=2:
        box(sand,x,3350,shelf+155,375,430,284,14)
        box(wool,x,3350,shelf+293,380,438,27,6)
        box(bronze,x,1130+2000,shelf+167,83,10,19)
    if i in (0,1,4):
        for j in range(3):
            box(wood,x,3350,187+j*198,441,509,194,3,True)
    else:
        box(wood,x,3350,408,445,515,20)
        for j in range(3):box([ivory,sand,wool][j],x,3320,461+j*77,333,369,79,30)
    group='Hanging clothes'
    for j in range(5):
        cx=x-164+j*81
        top=shelf-190
        bottom=top-random.randint(720,970)
        if i==0:bottom=max(720,bottom)
        tone=random.choice([grey,sand,ivory,wool,dark])
        tube(bronze,(cx,3345,top),(cx,3345,shelf-72),4,7)
        tube(tone,(cx,3345,top-42),(cx,3345,top+16),52,16,38)
        tube(tone,(cx,3142,top-103),(cx,3142,bottom),13,10,16)
        for sign in (-1,1):
            tube(wood,(cx,3345,top),(cx,3345+sign*204,top-97),10,8)
            tube(tone,(cx,3345+sign*177,top-112),(cx+9,3345+sign*201,bottom+58),47,12,34)
        def coat(u,v):
            a=tau*v
            width=55+146*min(1,u*7)
            return (cx+cos(a)*(30+8*sin(a*12+u+j)+5*u),3345+sin(a)*width,top-u*(top-bottom)+u*10*sin(7*a+j))
        cloth(tone,coat,11,24,True)
    group='Sloping wardrobe'
# Two parallel channels entirely inside the original 650 mm footprint.
box(trim,1175,3059,1931,2310,36,30,1)
# Dark projecting pelmet masks the running clearance without touching the doors.
box(trim,1175,3019,1911,2309,4,12,.55)
box(trim,1175,3047,84,2310,60,24,1)
box(trim,1175,3019,101,2310,4,14,.7)
for track in (3035,3064):
    box(bronze,1175,track,96,2308,9,2,.5)
    box(seal,1175,track,1915.5,2308,24,1,.25)
# Glass is replaced by one dynamic planar mirror in the game.
group='Smoked glass preview'
glass=mat('Bronze tinted glass','624632',None,.12,.43)
glass.node_tree.nodes.get('Principled BSDF').inputs['Alpha'].default_value=.48
glass.diffuse_color=(.11,.07,.045,.48)
for i in range(5):
    l,r=slider_bounds(i)
    track=track_depth(i)
    mesh('Pane',[(l+18,track,116),(r-18,track,116),(r-18,track,1896),(l+18,track,1896)],[(0,1,2,3)],glass)
    l,r=xs[2*i+1]-4,xs[2*i+2]+4
    mesh('Pane',[(l,3029,1944),(r,3029,1944),(r,3029,roof(r)-16),(l,3029,roof(l)-16)],[(0,1,2,3)],glass)
# Blender-only measured enclosure. The game already owns these surfaces.
group='Room reference'
floor=mat('Floor reference','76523c')
paint=mat('Radiator enamel','ebe7dd',None,.32)
box(floor,1940,1830,-10,3880,3660,20)
box(plaster,3900,1830,1400,40,3660,2800)
box(plaster,-20,1830,999,40,3660,1998)
for y in [-20,3680]:
    a,b,h=(1200,2500,2000) if y<0 else (3000,3780,2100)
    box(plaster,a/2,y,999,a,40,1998)
    box(plaster,(b+3880)/2,y,999,3880-b,40,1998)
    if h>1998:
        box(plaster,a/2,y,2049,a,40,102)
        box(plaster,(b+3880)/2,y,2049,3880-b,40,102)
    mesh('Gable',[(0,y,1999),(1412,y,2800),(3880,y,2800),(3880,y,h),(1412,y,h)],[(0,1,4),(1,2,3,4)],plaster)
box(wood,3390,3680,1036,702,31,2047)
for x in [1225,1850,2475]:box(paint,x,-19,1000,48,38,2000)
for z in [24,1976]:box(paint,1850,-19,z,1300,38,48)
box(paint,600,62,350,800,64,550,5)
for i in range(32):box(paint,212+i*25,96,350,12,8,517,3)
for x in [181,1019]:tube(paint,(x,0,102),(x,92,102),12)
group='Ceiling reference'
box(plaster,706,1830,2410,1412,3660,20,0,False,801)
box(plaster,2646,1830,2810,2468,3660,20)
# Consolidate objects by assembly while keeping the Blender file editable.
for name,obs in groups.items():
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs:o.select_set(True)
    bpy.context.view_layer.objects.active=obs[0]
    bpy.ops.object.join()
    obs[0].name=name

# Sample short contact shadows directly against the assembled bed. Only static
# fabric is baked, so room lighting and the wardrobe can still change in game.
from mathutils.bvhtree import BVHTree
def shade_fabric():
    objects=[bpy.data.objects[key] for key in ('Upholstery','Pillows','Bed linen')]
    vertices,polygons=[],[]
    for ob in objects:
        me=ob.data
        start=len(vertices)
        vertices.extend(v.co.copy() for v in me.vertices)
        polygons.extend(tuple(start+i for i in poly.vertices) for poly in me.polygons)
    tree=BVHTree.FromPolygons(vertices,polygons)
    samples=24
    rays=[]
    for i in range(samples):
        r=sqrt((i+.5)/samples)
        phi=i*2.39996323
        rays.append(Vector((r*cos(phi),r*sin(phi),sqrt(1-r*r))))
    for ob in objects:
        me=ob.data
        me.update()
        attr=me.color_attributes.new(name='Contact',type='FLOAT_COLOR',domain='POINT')
        me.color_attributes.active_color=attr
        for v in me.vertices:
            normal=v.normal
            if normal.length_squared<.1:
                attr.data[v.index].color=(1,1,1,1)
                continue
            origin=v.co+normal*.0017
            rot=normal.to_track_quat('Z','Y')
            occluded=0
            for ray in rays:
                dist=tree.ray_cast(origin,rot@ray,.16)[3]
                if dist is not None:
                    occluded+=(1-dist/.16)**1.55
            light=max(.34,1-.94*occluded/samples)
            attr.data[v.index].color=(light,light,light,1)
        # Diffuse the sampled shading across neighbouring threads.
        values=np.array([v.color[0] for v in attr.data])
        pairs=np.array([e.vertices[:] for e in me.edges])
        i,j=pairs.T
        degree=np.bincount(pairs.ravel(),minlength=len(values))
        for _ in range(3):
            total=np.bincount(i,values[j],minlength=len(values))+np.bincount(j,values[i],minlength=len(values))
            values=(total+values*4)/(degree+4)
        for v,light in zip(attr.data,values):
            v.color=(light,light,light,1)
shade_fabric()
bpy.ops.object.select_all(action='DESELECT')
bpy.context.preferences.filepaths.save_version=0
# Preview camera and lights stay with the editable room.
def aim(ob,at):
    ob.rotation_euler=(pos(at)-ob.location).to_track_quat('-Z','Y').to_euler()
scene=bpy.context.scene
scene.world=bpy.data.worlds.new('Studio')
scene.world.color=(.28,.25,.21)
cam=bpy.data.cameras.new('Window view')
scene.camera=bpy.data.objects.new('Window view',cam)
bpy.context.collection.objects.link(scene.camera)
scene.camera.location=pos((3460,2850,1210))
aim(scene.camera,(1370,1140,1010))
cam.lens=17
cam.clip_start=.01
for i,(at,target,power,size,col) in enumerate([
    ((1850,-180,1150),(1550,2350,800),165,1.25,(1,.94,.87)),
    ((1950,1550,2650),(1950,1550,0),75,2,(1,.79,.59)),
    ((79,1450,1170),(38,1450,1260),5,1.6,(1,.54,.24)),
    ((1250,3110,1910),(1250,3390,1090),22,1.8,(1,.52,.21))]):
    lamp=bpy.data.lights.new('Softbox','AREA')
    lamp.energy=power
    lamp.color=col
    lamp.shape='RECTANGLE'
    lamp.size=size
    lamp.size_y=.03 if i>1 else size
    obj=bpy.data.objects.new('Softbox',lamp)
    bpy.context.collection.objects.link(obj)
    obj.location=pos(at)
    aim(obj,target)
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.region_3d.view_perspective='CAMERA'
        area.spaces.active.shading.color_type='MATERIAL'
        area.spaces.active.overlay.show_overlays=False
bpy.ops.wm.save_as_mainfile(filepath=str(src/'Bedroom-A.blend'),compress=True)
for name in ['Smoked glass preview','Room reference','Ceiling reference']:
    bpy.data.objects[name].hide_set(True)
bpy.ops.export_scene.gltf(use_visible=True,filepath=str(root/'models/big-room/bedroom-a.glb'),export_format='GLB',export_vertex_color='ACTIVE',export_image_format='AUTO',export_yup=True)


# Blender 4.4 drops the multiplier of legacy MixRGB nodes during GLB export.
# Preserve the same linear colour factors as the Blender file.
import struct, json
asset=root/'models/big-room/bedroom-a.glb'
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

