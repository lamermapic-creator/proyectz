"""Blender 4.3 en segundo plano. Un objeto por especie, origen al pie."""
from pathlib import Path
from math import sin, cos, tau
from random import seed, uniform as rand
import bpy
from mathutils import Vector as V

out = Path(__file__).resolve().parents[2]/'modelos/mundo/vegetacion'
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
materials = []
for name, color, rough in [
    ('Corteza','453931',.69),('Liquen','63644b',.62),('Acículas','243a32',.53),
    ('Brotes','40543d',.55),('Ramas','605346',.72),('Esquisto','494f50',.37),
    ('Basalto','383e41',.43),('Musgo','505638',.69)]:
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = tuple((int(color[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
    mat.roughness = rough
    materials.append(mat)

verts, faces, ids = [], [], []
up = V((0,0,1))
origin = V((0,0,0))

def radial(t):
    return V((cos(t),sin(t),0))

def tube(points, radii, sides, material, jitter=.09):
    start = len(verts)
    for i,(pos,r) in enumerate(zip(points,radii)):
        axis = (points[min(i+1,len(points)-1)]-points[max(i-1,0)]).normalized()
        u = axis.orthogonal().normalized() if i==0 else (u-axis*u.dot(axis)).normalized()
        v = axis.cross(u)
        for k in range(sides):
            angle = tau*k/sides
            verts.append(pos+(cos(angle)*u+sin(angle)*v)*r*rand(1-jitter,1+jitter))
            if i:
                a = start+(i-1)*sides+k
                b = start+(i-1)*sides+(k+1)%sides
                faces.append((a,b,b+sides,a+sides))
                ids.append(material(i,k) if callable(material) else material)
    end = len(verts)-sides
    faces.extend([tuple(reversed(range(start,start+sides))),tuple(range(end,end+sides))])
    ids.extend([ids[-1]]*2)

def pine(h):
    trunk = [V((.14*sin(i),.11*sin(i*.6),h*i/12)) for i in range(13)]
    tube(trunk,[.018+h*.017*(1-i/12)**1.3 for i in range(13)],7,0)
    for i in range(3,13):
        for j in range(5):
            d = radial(i*2.4+j*tau/5+rand(-.23,.23))
            length = h*rand(.117,.19)*((13-i)/10)**.65
            base = trunk[i]-up*rand(0,.04*h)
            mid = base+d*length*.55-up*length*.17
            tip = base+d*length-up*length*rand(.12,.48)
            tube([base,mid,tip],[.11*length,.265*length,.018],4,
                 3 if rand(0,1)<.28 else 2,.38)

def snag():
    trunk = [V((.4*sin(i*.65),.23*cos(i),i*1.1)) for i in range(11)]
    tube(trunk,[.41,.32,.31,.26,.23,.19,.14,.13,.08,.06,.035],7,0)
    for i in range(14):
        d = radial(i*2.4)
        a = trunk[3+i//2]
        b = a+d*rand(.6,1.4)+up*rand(.1,.8)
        c = b+d*.7+up*rand(.2,1.6)
        tube([a,b,c,c+up*.65+d*.18],[.13,.097,.05,.014],4,4)
        tube([b,b+d*.55+up*.12,b+d*1.15-up*.22],[.07,.04,.009],3,0)

def fern():
    for i in range(22):
        d = radial(i*2.4)
        r = rand(.35,1.15)
        tube([origin,d*r*.4+up*.6,d*r+up*rand(.24,.81)],[.012,.12,.006],3,3 if i%2 else 7,.26)

def rock(s):
    tube([up*s*t+radial(i)*.12 for i,t in enumerate([-.19,.13,.42,.64])],
         [s*.74,s,s*.82,s*.49],9,lambda i,k:7 if i==3 and k%3 else 5+k%2,.27)

for i,name in enumerate(['pino_alto','pino_medio','arbol_muerto','arbusto_maleza','roca_costa','roca_montana']):
    seed(840+i)
    [lambda:pine(17),lambda:pine(11),snag,fern,lambda:rock(1.2),lambda:rock(2.5)][i]()
    geo = bpy.data.meshes.new(name)
    geo.from_pydata(verts,[],faces)
    for mat in materials:
        geo.materials.append(mat)
    geo.polygons.foreach_set('material_index',ids)
    obj = bpy.data.objects.new(name,geo)
    bpy.context.collection.objects.link(obj)
    geo.calc_loop_triangles()
    print(name,len(geo.loop_triangles),'triángulos')
    if i<3:
        assert 400<=len(geo.loop_triangles)<=1200
    bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',export_yup=True)
    bpy.data.objects.remove(obj,do_unlink=True)
    verts.clear()
    faces.clear()
    ids.clear()
