"""Build an editable scene from the iPhone model's local mesh buffers."""
import bpy, json, math, sys
import numpy as np
from mathutils import Matrix, Vector
from pathlib import Path
work=Path(sys.argv[-1])
dest=Path(__file__).parent
records=json.loads((work/'mesh.json').read_text())
data=(work/'mesh.bin').read_bytes()
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.world=bpy.data.worlds.new('Studio')
scene.world.color=(.35,.36,.4)
parts=[]
materials={}
def material(part,pile):
    key='Fleece' if pile else (part['name'],tuple(part.get('color',[])))
    if key in materials: return materials[key]
    name='Fleece' if pile else part['name']
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    shader=mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Roughness'].default_value=.12 if name=='glass' else .76
    if pile:
        attr=mat.node_tree.nodes.new('ShaderNodeVertexColor')
        attr.layer_name='Nap'
        attr.location=(-430,80)
        mat.node_tree.links.new(attr.outputs['Color'],shader.inputs['Base Color'])
        shader.inputs['Sheen Weight'].default_value=.24
        mat.diffuse_color=(.35,.54,.81,1)
    else:
        c=part.get('color',[.15,.12,.12,1])
        mat.diffuse_color=tuple(max(0,x)**2.2 for x in c[:3])+(1,)
        shader.inputs['Base Color'].default_value=mat.diffuse_color
    materials[key]=mat
    return mat
def get(part,tag,dtype='f4',cols=4):
    start,length=part[tag]
    return np.frombuffer(data,dtype=dtype,offset=start,count=length//4).reshape(-1,cols)
def link(name,mesh=None):
    obj=bpy.data.objects.new(name,mesh)
    scene.collection.objects.link(obj)
    return obj
def cloth(part, name, ids, start, end):
    pts=get(part,'pos')[start:end,:3]
    mesh=bpy.data.meshes.new(name)
    obj=link(name,mesh)
    mesh.from_pydata(pts.tolist(),[],(ids-start).tolist())
    mesh.update()
    mesh.polygons.foreach_set('use_smooth',np.ones(len(mesh.polygons),dtype=bool))
    mesh.normals_split_custom_set_from_vertices(get(part,'normals')[start:end,:3].tolist())
    attr=mesh.color_attributes.new('Nap','FLOAT_COLOR','POINT')
    attr.data.foreach_set('color',get(part,'colors')[start:end].ravel())
    mesh.materials.append(material(part,True))
    return obj
for part in records:
    name=part['name']
    if 'pos' in part:
        ids=get(part,'faces','i4',3)
        rings,slices=(80,112) if len(ids)>100000 else (26,44)
        split=(rings+1)*slices
        k=rings*slices*2
        assert ids[k:].min()==split
        obj=cloth(part,'Fabric',ids[:k],0,split)
        fur=cloth(part,'Pile',ids[k:],split,None)
        fur.parent=obj
    elif 'ball' in part or 'box' in part:
        if 'ball' in part:
            bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=16,radius=part['ball'])
        else: bpy.ops.mesh.primitive_cube_add(size=1)
        obj=bpy.context.object
        obj.name=name
        for face in obj.data.polygons: face.use_smooth='ball' in part
        obj.data.materials.append(material(part,False))
    else:
        obj=link(name)
        obj.empty_display_size=.07
    m=Matrix(np.array(part['matrix']).reshape(4,4).tolist())
    if 'box' in part: m=m@Matrix.Diagonal((*part['box'],1))
    if part['parent']>=0: obj.parent=parts[part['parent']]
    else: m=Matrix.Rotation(math.pi/2,4,'X')@m
    obj.matrix_basis=m
    parts.append(obj)
def aim(o): o.rotation_euler=(Vector((0,.01,0))-o.location).to_track_quat('-Z','Y').to_euler()
for pos,watts,size in [((.4,.6,.6),9,.6),((-.6,.1,.28),4,.5),((0,-.6,.6),12,.4)]:
    bpy.ops.object.light_add(type='AREA',location=pos)
    lamp=bpy.context.object
    lamp.data.energy=watts
    lamp.data.size=size
    aim(lamp)
bpy.ops.object.camera_add(location=(-.355,.61,.105))
cam=scene.camera=bpy.context.object
cam.data.lens=59
cam.data.clip_start=.005
aim(cam)
scene.render.engine='CYCLES'
scene.cycles.samples=8
scene.render.resolution_x=780
scene.render.resolution_y=600
scene.render.resolution_percentage=100
scene.render.film_transparent=True
scene.render.filepath=str(dest/'Blender.png')
bpy.ops.object.select_all(action='DESELECT')
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.overlay.show_overlays=False
            area.spaces.active.shading.color_type='VERTEX'
            area.spaces.active.region_3d.view_perspective='CAMERA'
bpy.ops.wm.save_as_mainfile(filepath=str(dest/'Tide.blend'),compress=True)
print('Saved',len(parts),'parts')
