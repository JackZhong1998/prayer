"""Tide studio plush. Rebuild from Model/Tide.blend in Blender 4.5 LTS."""
import math, sys, bpy
import numpy as np
from pathlib import Path
from mathutils import Vector
dest=Path(__file__).resolve().parent
scene=bpy.context.scene
preview='--proof' in sys.argv
rng=np.random.default_rng(727)
scene.render.engine='CYCLES'
scene.cycles.max_bounces=5
scene.cycles.diffuse_bounces=2
scene.cycles.use_denoising=True
scene.cycles.samples=5 if preview else 14
scene.cycles.use_adaptive_sampling=True
scene.render.resolution_x=720 if preview else 1280
scene.render.resolution_y=600 if preview else 1040
scene.render.resolution_percentage=100
scene.render.film_transparent=False
scene.render.image_settings.file_format='PNG'
scene.world.color=(0.50,0.53,0.59)
scene.view_settings.view_transform='AgX'
scene.view_settings.look='AgX - Medium High Contrast'
bpy.context.preferences.filepaths.save_version=0
def norm(v):
    return v/np.maximum(np.linalg.norm(v,axis=1,keepdims=True),1e-6)
def material(name,clr,rough=.65):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=(*clr,1)
    p.inputs['Roughness'].default_value=rough
    m.diffuse_color=(*clr,1)
    return m
def hair(name,clr):
    m=material(name,clr)
    nt=m.node_tree
    shader=nt.nodes.new('ShaderNodeBsdfHairPrincipled')
    shader.model='CHIANG'
    shader.parametrization='COLOR'
    shader.inputs['Color'].default_value=(*clr,1)
    shader.inputs['Roughness'].default_value=.57
    shader.inputs['IOR'].default_value=1.42
    shader.location=(-70,100)
    nt.nodes.remove(nt.nodes.get('Principled BSDF'))
    nt.links.new(shader.outputs[0],nt.nodes.get('Material Output').inputs['Surface'])
    return m
blue=hair('Powder blue brushed minky',(.068,.235,.56))
cream=hair('Vanilla short pile',(.97,.80,.58))
def groom(parent,points,radii,mat):
    n=len(points)
    h=bpy.data.hair_curves.new(mat.name)
    h.add_curves([4]*n)
    h.attributes['position'].data.foreach_set('vector',points.astype('f').ravel())
    radius=h.attributes.get('radius') or h.attributes.new('radius','FLOAT','POINT')
    radius.data.foreach_set('value',radii.astype('f').ravel())
    ob=bpy.data.objects.new(mat.name,h)
    scene.collection.objects.link(ob)
    ob.parent=parent
    h.materials.append(mat)
    h.update_tag()
for ob in list(scene.objects):
    if not ob.name.startswith('Pile'): continue
    base=ob.parent
    torso=len(ob.data.vertices)>100000
    pos=np.empty(len(ob.data.vertices)*3,'f')
    ob.data.vertices.foreach_get('co',pos)
    root=pos.reshape(-1,3,3)[:,:2,:].mean(axis=1)
    scale=np.array([1.10,1.06,1.25] if torso else np.amax(np.abs(root),axis=0))
    normal=norm(root/(scale**2))
    x,y,z=root.T
    mask=y/1.06 < -.20-.084*z/1.25+.018*(x/1.10)**2 if torso else np.zeros(len(x),bool)
    # Each guide spawns two fine hairs. Smooth vector field combs the brow
    # away from the eyes and trails back towards the flukes.
    flow=np.column_stack((.62*x+.23*np.sin(12*x+3*y+np.cos(z*9)),
                          -.70+.18*np.sin(8*z+np.cos(x*13)),.65+.27*np.sin(9*y+6*x)))
    flow-=normal*np.sum(flow*normal,axis=1,keepdims=True)
    flow+=.09*rng.standard_normal(flow.shape)
    lengths=np.full(len(root),.072 if torso else .061)
    if torso:
        d=np.hypot(np.abs(x)-.478,y-.065)
        mouth=np.hypot(np.maximum(np.abs(x)-.11,0),y+.026)
        blush=np.hypot(np.maximum(abs(x)-.639,0),y+.066)
        trim=np.minimum(np.minimum((d-.065)/.135,mouth/.11),blush/.115)
        lengths*=np.where(z<-.86,.32+.68*np.clip(trim,0,1),1)
        lengths*=1-.20*np.exp(-np.abs(y+.20+.067*z)*49)
    n=len(root)*2
    root=np.repeat(root,2,axis=0)
    normal=np.repeat(normal,2,axis=0)
    flow=np.repeat(flow,2,axis=0)
    lengths=np.repeat(lengths,2)[:,None]*rng.uniform(.7,1.22,(n,1))
    offset=rng.normal(0,.004,(n,3))
    root+=offset-normal*(np.sum(offset*normal,axis=1,keepdims=True)+.002)
    jitter=rng.normal(0,.145,(n,3))
    bend=rng.normal(0,.053,(n,3))
    path=[]
    for t in (0,.32,.68,1.):
        path.append(root+lengths*(normal*(t-.48*t*t)+(flow+jitter)*(.35*t+.55*t*t)+bend*np.sin(5*t)))
    coords=np.stack(path,axis=1)
    radii=rng.uniform(.75,1.25,(n,1))*np.array([.00176,.00156,.00111,.00024])
    white=np.repeat(mask,2)
    groom(base,coords[~white],radii[~white],blue)
    if white.any(): groom(base,coords[white],radii[white],cream)
    bpy.data.objects.remove(ob,do_unlink=True)
# Real area lights are reflected by the glass. Remove the phone fallback.
for ob in list(scene.objects):
    if ob.type=='LIGHT' or ob.name.startswith('softbox'):
        bpy.data.objects.remove(ob,do_unlink=True)
    elif ob.name.startswith('glass'):
        ob.data.materials[0]=material('Smoked resin',(.005,.003,.002),.085)
        ob.scale*=1.025
        ob.data.materials[0].node_tree.nodes.get('Principled BSDF').inputs['IOR'].default_value=1.34
        sub=ob.modifiers.new('Polished bead','SUBSURF')
        sub.render_levels=2
    elif ob.parent and ob.parent.name.startswith('blush'):
        ob.data.materials[0].node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value=.41
def aim(o,target=(0,.008,.006)):
    o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
def light(name,pos,w,size,tint):
    bpy.ops.object.light_add(type='AREA',location=pos)
    ob=bpy.context.object
    ob.name=name
    ob.data.energy=w
    ob.data.color=tint
    ob.data.size=size
    aim(ob)
for x in (-.117,.117):
    for z in (-.134,.134):
        light('Window',(.39+x,.45,.47+z),3.6,.196,(1,.955,.90))
light('Bounce',(-.58,.35,.38),3,.68,(.86,.91,1))
light('Rim',(.04,-.62,.64),5,.5,(1,.97,.91))
# Continuous floor/background, with reduced light on the lower eye reflection.
bpy.ops.mesh.primitive_plane_add(size=30,location=(0,0,-.085))
sweep=bpy.context.object
sweep.name='Warm paper sweep'
sweep.visible_glossy=False
profile=[(.50,-.085)]
for i in range(33):
    u=math.pi*.5*i/32
    profile.append((.50+.42*math.sin(u),-.085+.42*(1-math.cos(u))))
profile.append((.92,3.0))
verts=[(.47*d+.883*w,-.883*d+.47*w,z) for d,z in profile for w in [-4,4]]
mesh=bpy.data.meshes.new('Sweep arc')
mesh.from_pydata(verts,[],[(2*i,2*i+2,2*i+3,2*i+1) for i in range(len(profile)-1)])
for poly in mesh.polygons: poly.use_smooth=True
bg=bpy.data.objects.new('Seamless backdrop',mesh)
scene.collection.objects.link(bg)
mesh.materials.append(material('Warm muslin',(.91,.76,.64)))
# Tiny diagonal wraps over the stitched smile.
thread=material('Cocoa silk',(.089,.034,.015),.49)
for ob in list(scene.objects):
    if ob.parent and ob.parent.name=='body' and ob.name.startswith('Detail'):
        ob.data.materials[0]=thread
        ob.scale.z*=1.18
        ob.scale.x*=.84
        ob.rotation_euler.y=.26
        ob.location.z+=.014
        ob.location.y-=.002*math.cos(ob.location.x*310)
    if ob.parent and ob.parent.name.startswith('blush'):
        ob.location.z+=.005
        ob.scale.y*=1.02
sweep.data.materials.append(material('Almond paper',(.82,.675,.557),.88))
cam=scene.camera
cam.location=(-.34,.645,.105)
cam.data.lens=66
aim(cam,(0,.0,.021))
scene.render.filepath='//Tide-Studio.png'
bpy.ops.object.select_all(action='DESELECT')
bpy.context.view_layer.update()
if not preview:
    bpy.ops.wm.save_as_mainfile(filepath=str(dest/'Tide-Studio.blend'),compress=True)
else:
    scene.render.filepath='/private/tmp/tide-proof.png'
    bpy.ops.render.render(write_still=True)
