"""Blender 4.4. Office task chair, millimetres. +Y faces the desk."""
from pathlib import Path
from math import *
import bpy, bmesh, numpy as np
from mathutils import Vector
root=Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
def material(name,color,rough=.44,metal=0):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    m.diffuse_color=(*(pow(c/255,2.2) for c in bytes.fromhex(color)),1)
    bs=m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=m.diffuse_color
    bs.inputs['Roughness'].default_value=rough
    bs.inputs['Metallic'].default_value=metal
    return m
hide=material('Cognac hide','bd7650',.52)
seam=material('Waxed cord','895334')
thread=material('Saddle stitch','e2af85',.75)
black=material('Satin graphite','303034',.35,.58)
rubber=material('Rubber','181819',.68)
steel=material('Piston','b4b1a9',.22,.92)
# Leather pores and fine grain. Pack the texture into the editable file.
rng=np.random.default_rng(42)
grain=rng.normal(.0,.042,(512,512))
for amp in (.065,.032,.02):
    grain+=amp*np.cos(2*pi*rng.random((512,512)))
    grain=(grain+np.roll(grain,1,0)+np.roll(grain,1,1))/2.7
lum=np.clip(.51+grain,0,1)
im=bpy.data.images.new('Hide grain',512,512)
im.pixels.foreach_set(np.stack([lum*1.52,lum*.91,lum*.57,np.ones_like(lum)],2).astype('f').ravel())
im.pack()
tree=hide.node_tree
tex=tree.nodes.new('ShaderNodeTexImage')
tex.image=im
tex.location=(-630,200)
tree.links.new(tex.outputs[0],tree.nodes.get('Principled BSDF').inputs[0])
def pt(a):return Vector(a)*.001
def finish(o,name,m,bevel=0):
    o.name=name
    o.data.materials.append(m)
    if bevel:
        b=o.modifiers.new('Soft edges','BEVEL')
        b.width=.001*bevel
        b.segments=5
        b.harden_normals=True
        o.modifiers.new('Normals','WEIGHTED_NORMAL')
    return o
def box(name,m,at,dims,r):
    bpy.ops.mesh.primitive_cube_add(size=1,location=pt(at))
    o=bpy.context.object
    o.dimensions=pt(dims)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return finish(o,name,m,r)
def spindle(name,m,a,b,r,end=None,edge=1):
    a,b=pt(a),pt(b)
    bpy.ops.mesh.primitive_cone_add(vertices=32,radius1=r*.001,radius2=(end or r)*.001,depth=(b-a).length,location=(a+b)/2)
    o=bpy.context.object
    o.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler()
    for f in o.data.polygons:f.use_smooth=len(f.vertices)==4
    return finish(o,name,m,edge)
def cord(name,m,points,r,loop=False):
    data=bpy.data.curves.new(name,'CURVE')
    data.dimensions='3D'
    data.bevel_depth=r*.001
    data.bevel_resolution=2 if r>3 else 1
    s=data.splines.new('POLY' if loop else 'BEZIER')
    if loop:
        s.points.add(len(points)-1)
        for v,p in zip(s.points,points):v.co=(*pt(p),1)
        s.use_cyclic_u=True
    else:
        s.bezier_points.add(len(points)-1)
        for v,p in zip(s.bezier_points,points):
            v.co=pt(p)
            v.handle_left_type=v.handle_right_type='AUTO'
    ob=bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(ob)
    finish(ob,name,m)
def smooth(t):
    t=min(1,max(0,t))
    return t*t*(3-2*t)
def gauss(t):return exp(-t*t)
def cushion(name,fn,n,k):
    verts,faces,uv,colors=[],[],[],[]
    for sign in [1,-1]:
        for i in range(n+1):
            u=-cos(pi*i/n)
            for j in range(k+1):
                v=-cos(pi*j/k)
                p,c=fn(u,v,sign)
                verts.append(pt(p))
                uv.append((u*1.65,v*2.15))
                colors.append((c,c,c,1))
    row=k+1
    count=(n+1)*row
    for i in range(n):
        for j in range(k):
            a=i*row+j
            face=(a,a+row,a+row+1,a+1)
            faces.extend([face,tuple(t+count for t in reversed(face))])
    rim=list(range(k))+[i*row+k for i in range(n)]
    rim+= [count-1-j for j in range(k)]+[i*row for i in range(n,0,-1)]
    for i,j in zip(rim,rim[1:]+rim[:1]):faces.append((i,j,j+count,i+count))
    me=bpy.data.meshes.new(name)
    me.from_pydata(verts,[],faces)
    bm=bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(me)
    bm.free()
    layer=me.uv_layers.new()
    for i,l in enumerate(me.loops):layer.data[i].uv=uv[l.vertex_index]
    color=me.color_attributes.new(name='Seam shading',type='FLOAT_COLOR',domain='POINT')
    me.color_attributes.active_color=color
    for i,v in enumerate(color.data):v.color=colors[i]
    for f in me.polygons:f.use_smooth=True
    ob=bpy.data.objects.new(name,me)
    bpy.context.collection.objects.link(ob)
    finish(ob,name,hide)
    cord('Leather piping',seam,[(verts[i]+verts[i+count])*500 for i in rim],1.6,True)
def channel(u):
    return sum(gauss((u-i*.237)/.021) for i in range(-3,4))
    if name=='Bolstered seat':
        # Continuous line of inset saddle stitches along the waterfall edge.
        verts,quads=[],[]
        for j in range(84):
            u=-.978+j*.0234
            a,b=[pt(fn(q,.995,1)[0]) for q in (u,u+.0145)]
            axis=(b-a).normalized()
            up=Vector((0,.7,.7))
            across=axis.cross(up).normalized()
            first=len(verts)
            for p in (a,b):
                for i in range(5):
                    verts.append(p+.0009*(cos(tau*i/5)*up+sin(tau*i/5)*across))
            for i in range(5):
                l=first+i
                r=first+(i+1)%5
                quads.append((l,r,r+5,l+5))
        stitches=bpy.data.meshes.new('Double return')
        stitches.from_pydata(verts,[],quads)
        stitches.materials.append(thread)
        bpy.context.collection.objects.link(bpy.data.objects.new('Front stitching',stitches))
def back(u,v,side):
    t=(v+1)*.5
    width=212+52*gauss((t-.24)/.208)-14*t
    x=u*width*(1-.088*v**16)
    z=803+362*v*(1-.049*u**16)
    y=-186-116*t+47*gauss((t-.26)/.17)+u*u*(38+42*gauss((t-.27)/.26))
    fill=sqrt(max(0,(1-u**12)*(1-v**14)))
    valley=t-.731-.038*u*u
    seam_line=gauss(valley/.008)
    stitched=channel(u)*smooth((.737+.038*u*u-t)/.03)
    tension=sin(93*u+4*v+sin(u*33))*gauss(valley/.046)*2.8
    if side==1:
        y+=2+fill*(52+15*gauss((t-.87)/.108)-14*seam_line-10*stitched+tension)
    else:y-=2+34*fill
    return (x,y,z),1-(.34*seam_line+.27*stitched if side==1 else 0)-.12*(1-fill)
def seat(u,v,side):
    x=263*u*(1-.12*v**12)
    y=12+244*v*(1-.074*u**12)
    z=430+78*u**4*(1-.64*v**4)+8*v
    fill=sqrt(max(0,(1-u**12)*(1-v**14)))
    stitch=channel(u)*smooth((.84-v)/.09)+gauss((v-.83)/.023)
    z+=side*(2+fill*(41-(stitch*7 if side==1 else 0)))
    return (x,y,z),1-.29*stitch*(side==1)-.13*(1-fill)
cushion('Channelled high back',back,140,110)
cushion('Bolstered seat',seat,140,70)
for side in [-1,1]:
    def arm(u,v,sign):
        return (side*303+u*44*(1-.16*v**8),24+v*130*(1-.075*u**8),672+sign*(2+16*sqrt((1-u**6)*(1-v**10)))),.94
    cushion('Padded arm',arm,22,32)
    for y in [-54,93]:
        cord('Bent steel arm',black,[(side*140,y-27,386),(side*246,y-35,386),(side*300,y-50,427),(side*304,y-45,523),(side*303,y,656)],10)
        spindle('Arm socket',black,(side*303,y,649),(side*303,y,660),19)
    box('Back support',black,(side*130,-177,403),(39,103,84),12)
box('Tilt mechanism',black,(0,0,365),(220,220,53),15)
cord('Adjuster',black,[(60,22,364),(139,22,361),(160,23,331),(212,23,331)],5)
box('Paddle',rubber,(218,23,331),(67,32,14),6)
spindle('Tilt tension',rubber,(0,71,350),(0,86,289),30,37,4)
for m,z,h,r in [(black,93,164,50),(black,160,262,35),(rubber,256,269,37),(steel,265,341,21)]:
    spindle('Gas lift',m,(0,0,z),(0,0,h),r,edge=2)
for i in range(5):
    a=tau*i/5+pi*.1
    def polar(rad,z,offset=0):
        return (rad*cos(a)-offset*sin(a),rad*sin(a)+offset*cos(a),z)
    spindle('Tapered spoke',black,polar(32,135),polar(317,85),28,13,2)
    spindle('Swivel',black,polar(315,41),polar(315,92),13,edge=2)
    spindle('Fork',black,polar(315,47),polar(336,28),12)
    for sign in [-1,1]:
        spindle('Caster wheel',rubber,polar(336,28,sign*5),polar(336,28,sign*23),28,edge=3)
        spindle('Hub',black,polar(336,28,sign*22),polar(336,28,sign*25),18,edge=1)
        spindle('Axle',steel,polar(336,28,sign*25),polar(336,28,sign*26),5,edge=.4)
bpy.ops.object.select_all(action='DESELECT')
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        view=area.spaces.active
        view.region_3d.view_distance=1.94
        view.region_3d.view_location=(0,0,.59)
        view.region_3d.view_rotation=Vector((.45,-1,-.28)).to_track_quat('-Z','Y')
        view.shading.color_type='MATERIAL'
bpy.ops.wm.save_as_mainfile(filepath=str(root/'ref/Models/Office/Cognac chair.blend'),compress=True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.convert(target='MESH')
bpy.ops.object.join()
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
bpy.context.object.name='Cognac chair'
bpy.ops.export_scene.gltf(filepath=str(root/'models/office/chair.glb'),export_vertex_color='ACTIVE')
