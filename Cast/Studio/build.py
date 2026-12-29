import bpy as B, os, sys, struct, math, random
from math import *
from mathutils import Vector as V, Euler,Quaternion,noise
from pathlib import Path
base=Path(__file__).resolve().parents[2]
B.ops.wm.read_factory_settings(use_empty=True)
sc=B.context.scene
sc.render.engine='CYCLES'
sc.cycles.samples=5
sc.cycles.use_denoising=True
sc.cycles.max_bounces=2
sc.render.resolution_percentage=100
sc.view_settings.view_transform='Standard'
sc.world=B.data.worlds.new('Daylight')
sc.world.use_nodes=True
bg=sc.world.node_tree.nodes['Background']
bg.inputs[0].default_value=(.74,.81,1,1)
bg.inputs[1].default_value=.68
def xyz(p):return (p[0],-p[2],p[1])
def rgb(h):return V([((h>>i&255)/255)**2.2 for i in (16,8,0)])
def clamp(t):return min(1,max(0,t))
def smooth(t):t=clamp(t);return t*t*(3-2*t)
def ga(t):return exp(-t*t)
def mix(a,b,t):return a+(b-a)*t
def interp(pts,t):
 f=clamp(t)*(len(pts)-1); i=min(int(f),len(pts)-2); u=f-i
 a,b,c,d=[pts[min(len(pts)-1,max(0,j))] for j in range(i-1,i+3)]
 return b+.5*u*((c-a)+u*((2*a-5*b+4*c-d)+u*(3*(b-c)+d-a)))
atlas=B.data.images.load(str(base/'Tide/LanAtlas.png'));atlas.pack()
mats={}
def material(kind):
 if kind in mats:return mats[kind]
 m=B.data.materials.new(kind);m.use_nodes=True;mats[kind]=m
 n=m.node_tree.nodes;l=m.node_tree.links.new
 bs=n.get('Principled BSDF')
 col=n.new('ShaderNodeVertexColor');col.layer_name='Tint';out=col.outputs[0]
 if kind=='Portrait':
  em=n.new('ShaderNodeEmission');l(out,em.inputs[0])
  l(em.outputs[0],n.get('Material Output').inputs[0])
  return m
 if kind=='Silk print':
  im=n.new('ShaderNodeTexImage');im.image=atlas;out=im.outputs[0]
 bs.inputs['Roughness'].default_value=.58
 bs.inputs['Specular IOR Level'].default_value=.12
 if kind=='Cetacean':
  tex=n.new('ShaderNodeTexCoord')
  tex1=n.new('ShaderNodeTexNoise');tex1.inputs['Scale'].default_value=29;tex1.inputs['Detail'].default_value=7;tex1.inputs['Roughness'].default_value=.72
  l(tex.outputs['Object'],tex1.inputs[0])
  ramp=n.new('ShaderNodeValToRGB');l(tex1.outputs[0],ramp.inputs[0])
  for el,pos,c in zip(ramp.color_ramp.elements,[.33,.68],[.5,1.55]):el.position=pos;el.color=(c,c,c,1)
  mul=n.new('ShaderNodeMixRGB');mul.blend_type='MULTIPLY';mul.inputs[0].default_value=1
  l(out,mul.inputs[1]);l(ramp.outputs[0],mul.inputs[2]);out=mul.outputs[0]
  bump=n.new('ShaderNodeBump');bump.inputs['Strength'].default_value=.32;bump.inputs['Distance'].default_value=.0011
  l(tex1.outputs[0],bump.inputs['Height']);l(bump.outputs[0],bs.inputs['Normal'])
  bs.inputs['Roughness'].default_value=.38;bs.inputs['Specular IOR Level'].default_value=.46
 else:
  l(out,bs.inputs['Emission Color']);bs.inputs['Emission Strength'].default_value=.27
  if kind=='Satin':bs.inputs['Roughness'].default_value=.32
 l(out,bs.inputs[0]);return m
nodes={}
def joint(name,par=None,pos=(0,0,0),angles=(0,0,0)):
 o=B.data.objects.new(name,None);sc.collection.objects.link(o);nodes[name]=o
 if par:o.parent=nodes[par]
 o.empty_display_size=.035;o.location=xyz(pos);o.rotation_euler=Euler(xyz(angles),'ZXY')
 return o
def grid(par,label,rows,cols,fn,color,closed=True,uv=None,kind='Linen',rev=False,seat=None,release=None):
 ps=[];fs=[];cs=[];us=[];ss=[]
 w=cols if closed else cols+1
 for i in range(rows+1):
  for j in range(w):
   t=i/rows;a=j/cols*(tau if closed else 1)
   p=fn(t,a);ps.append(xyz(p))
   c=color(t,a) if callable(color) else color
   cs.append((*((rgb(c) if isinstance(c,int) else c)),1))
   if uv:
    x,y=uv(t,a);us.append((x/937,1-y/1678))
   if seat:ss.append(xyz(seat(t,a)))
   if i and j<cols:
    k=i*w+j;h=i*w+(j+1)%w
    f=(k-w,k,h,h-w);fs.append(f[::-1] if rev else f)
 me=B.data.meshes.new(label);me.from_pydata(ps,[],fs);me.update()
 ob=B.data.objects.new(label,me);sc.collection.objects.link(ob);ob.parent=nodes[par]
 me.materials.append(material('Silk print' if uv else kind))
 me.polygons.foreach_set('use_smooth',[True]*len(fs))
 tint=me.color_attributes.new(name='Tint',type='FLOAT_COLOR',domain='POINT')
 tint.data.foreach_set('color',[x for c in cs for x in c])
 if uv:
  layer=me.uv_layers.new();layer.data.foreach_set('uv',[x for f in fs for k in f for x in us[k]])
 if ss:
  ob.shape_key_add(name='Standing');ob.shape_key_add(name='Seated').data.foreach_set('co',[x for p in ss for x in p])
 if release:
  values=[xyz(release(i/rows,j/cols)) for i in range(rows+1) for j in range(w)]
  ob.shape_key_add(name='Released').data.foreach_set('co',[x for p in values for x in p])
 return ob
def oval(par,name,p,r,c):
 return grid(par,name,14,24,lambda t,a: V(p)+V((r[0]*sin(pi*t)*sin(a),r[1]*cos(pi*t),r[2]*sin(pi*t)*cos(a))),c)
def ribbon(par,label,points,width,c,depth=.55,steps=6,sides=12,axis=(1,0,0),kind='Satin'):
 pts=list(map(V,points));axis=V(axis);data={}
 N=(len(pts)-1)*steps
 for i in range(N+1):
  t=i/N;f=(interp(pts,t+.001)-interp(pts,t-.001)).normalized()
  if abs(axis.dot(f))>.999:axis=V((0,1,0))
  z=axis.cross(f).normalized();axis=f.cross(z)
  w=max(.00012,interp(width,t));data[t]=(interp(pts,t),axis*w,z*w*depth)
 def pos(t,a):
  p,x,z=data[t];return p+x*cos(a)+z*sin(a)
 grid(par,label,N,sides,pos,c,rev=True,kind=kind)
def setup(cam,target,lens,size,roll=0):
 sc.render.resolution_x,sc.render.resolution_y=size
 B.ops.object.camera_add(location=xyz(cam));o=B.context.object;sc.camera=o;o.data.lens=lens;o.data.clip_start=.01
 o.rotation_euler=((V(xyz(target))-o.location).to_track_quat('-Z','Y')@Quaternion((0,0,1),roll)).to_euler()
def light(p,col,w,size):
 B.ops.object.light_add(type='AREA',location=xyz(p));o=B.context.object;o.data.energy=w;o.data.color=col;o.data.shape='DISK';o.data.size=size
 o.rotation_euler=(-o.location).to_track_quat('-Z','Y').to_euler()
def save(name):
 path=base/'Cast'/name
 sc.render.filepath=str(path)+'.png';B.context.preferences.filepaths.save_version=0
 for area in B.context.screen.areas:
  if area.type=='VIEW_3D':
   area.spaces.active.region_3d.view_perspective='CAMERA';area.spaces.active.overlay.show_overlays=False;area.spaces.active.shading.color_type='VERTEX'
 B.ops.wm.save_as_mainfile(filepath=str(path)+'.blend',compress=True)
 if 'draft' in sys.argv:sc.render.resolution_percentage=55;sc.cycles.samples=2
 B.ops.render.render(write_still=True)
name=sys.argv[sys.argv.index('--')+1]
exec((base/'Cast/Studio'/(name+'.py')).read_text())
exec((base/'Cast/Studio/export.py').read_text())
if 'export' not in sys.argv:save(name+'Detail' if 'detail' in sys.argv else name)
