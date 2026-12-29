# Preserve local joint spaces and combine draw calls by material and parent.
import numpy as np
from collections import defaultdict
batches=defaultdict(list)
def vec(collection,field,n):
 a=np.empty(len(collection)*n,dtype='<f4');collection.foreach_get(field,a);return a.reshape(-1,n)
def yup(a):return a[:,[0,2,1]]*[1,1,-1]
for ob in sc.objects:
 if ob.type!='MESH' or ob.parent is None:continue
 me=ob.data;nv=len(me.vertices)
 p=yup(vec(me.vertices,'co',3));norm=yup(vec(me.vertices,'normal',3))
 tint=vec(me.color_attributes['Tint'].data,'color',4)
 uv=np.zeros((nv,2))
 if me.uv_layers:
  uv[[l.vertex_index for l in me.loops]]=vec(me.uv_layers[0].data,'uv',2);uv[:,1]=1-uv[:,1]
 attrs=[p,norm,tint,uv]
 if me.shape_keys:
  for key in list(me.shape_keys.key_blocks)[1:]:
   attrs.append(yup(vec(key.data,'co',3)))
 idx=np.empty(len(me.loop_triangles)*3,dtype='<i4');me.loop_triangles.foreach_get('vertices',idx)
 batches[ob.parent.name,me.materials[0].name,len(attrs)].append((np.hstack(attrs),idx))
with open(base/'Tide'/(name+'.meshbin'),'wb') as f:
 f.write(struct.pack('<4sI',b'TID2',len(batches)))
 for (par,mat,count),parts in batches.items():
  n=0;indices=[]
  for v,i in parts:indices.append(i+n);n+=len(v)
  a=np.vstack([v for v,i in parts]).astype('<f4');idx=np.concatenate(indices).astype('<i4')
  assert idx.size and np.isfinite(a).all() and idx.max()<n
  f.write(struct.pack('<16sIIII',par.encode(),{'Silk print':1,'Portrait':2}.get(mat,0),a.shape[1],n,len(idx)))
  f.write(a.tobytes());f.write(idx.tobytes())
