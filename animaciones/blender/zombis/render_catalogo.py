"""Catálogo escalonado de las doce fuentes, en su pose de reposo."""
import bpy, math, json
from pathlib import Path
from mathutils import Vector
source = Path(__file__).resolve().parent
catalogo = json.loads((source.parents[2]/'modelos/zombis/catalogo.json').read_text())
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
fondo = bpy.data.materials.new('Pizarra')
fondo.diffuse_color = (.063,.093,.127,1)
letras = bpy.data.materials.new('Marfil')
letras.diffuse_color = (.90,.79,.62,1)
for i, spec in enumerate(catalogo['modelos']):
    with bpy.data.libraries.load(str(source/(spec['id']+'.blend')),link=False) as (src,dst):
        dst.objects=src.objects
    for ob in dst.objects:
        if ob:
            scene.collection.objects.link(ob)
    root=next(ob for ob in dst.objects if ob and ob.name.startswith('Zombi_'))
    fila=2-i//4
    x,y,z=(1.5-i%4)*4.12,-fila*4.8,fila*6.45
    root.location=(x,y,z+3.1)
    root.rotation_euler.z=math.radians(15 if i%4<2 else -15)
    if i%4==0:
        bpy.ops.mesh.primitive_cube_add(size=1,location=(0,y-3,z-3.25))
        grada=bpy.context.object
        grada.dimensions=(24,10,6.5)
        grada.data.materials.append(fondo)
    bpy.ops.object.text_add(location=(x,y+2.02,z-.461),rotation=(math.pi/2,0,math.pi))
    txt=bpy.context.object
    txt.data.body=spec['id'].upper()
    txt.data.align_x='CENTER'
    txt.data.size=.309
    txt.data.space_character=1.13
    txt.data.materials.append(letras)
world=bpy.data.worlds.new('Estudio'); world.use_nodes=True
world.node_tree.nodes['Background'].inputs[0].default_value=(.23,.30,.39,1)
world.node_tree.nodes['Background'].inputs[1].default_value=.58; scene.world=world
target=Vector((0,-4.8,8.86))
for name,pos,power,size in [('Principal',(-9,9,19),4300,10),('Relleno',(12,7,13),2900,10),('Borde',(1,-11,23),3100,8)]:
    ob=bpy.data.objects.new(name,bpy.data.lights.new(name,'AREA')); scene.collection.objects.link(ob)
    ob.location=pos; ob.data.energy=power; ob.data.shape='DISK'; ob.data.size=size
    ob.rotation_euler=(target-ob.location).to_track_quat('-Z','Y').to_euler()
cam=bpy.data.objects.new('Camera',bpy.data.cameras.new('Camera')); scene.collection.objects.link(cam)
cam.location=(0,50,13.2); cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.type='ORTHO'; cam.data.ortho_scale=20.65; scene.camera=cam
scene.render.engine='CYCLES'; scene.cycles.samples=6; scene.cycles.use_denoising=False
scene.render.resolution_x=1200; scene.render.resolution_y=1440; scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'; scene.render.filepath=str(source/'catalogo.png')
scene.frame_set(1)
bpy.ops.render.render(write_still=True)
