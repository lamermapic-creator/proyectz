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
    ('Corteza','453931',.69),('Liquen','63644b',.62),('Agujas','243a32',.53),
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

def card(base, direction, side, mat=2):
    k=len(verts)
    verts.extend([base-side,base+side,base+direction+side,base+direction-side])
    faces.append((k,k+1,k+2,k+3))
    ids.append(mat)

def tree(index):
    h=[18,14,12,11,8][index]
    lean=[.32,.68,2.1,.95,1.5][index]
    trunk=[]
    for i in range(13):
        t=i/12
        trunk.append(V((lean*t*sin(t*4.8),lean*t*t,h*t)))
    tube(trunk,[.04+.31*(1-i/13)**1.4 for i in range(13)],8,0)
    for j in range(6):
        d=radial(j*1.047)
        tube([up*.68,d*.57+up*.16,d*1.32-up*.2],[.18,.14,.028],4,0)
    if index>2:
        for j in range(14):
            d=radial(j*2.4)
            a=trunk[3+j//2]
            b=a+d*rand(.4,1.6)+up*rand(.4,1.2)
            c=b+d*.73+up*rand(.1,1.8)
            tube([a,b,c,c+up*.74+d*.22],[.13,.092,.052,.02],4,4)
            tube([b,b+d*.65+up*.17,b+d*1.3+up*rand(-.63,1.1)],[.08,.046,.008],3,4)
        return
    for j in range(32):
        t=j/32
        d=radial(j*2.399+rand(-.34,.34))
        across=up.cross(d)
        k=(.18 if index!=1 else .34)+(.77 if index!=1 else .61)*t
        i=int(k*12)
        a=trunk[i].lerp(trunk[i+1],k*12-i)
        length=(1-t*.79)*rand(2.1,3.65)
        b=a+d*length*.56-up*length*rand(.07,.32)
        c=b+d*length*.44+up*rand(-.15,.44)
        tube([a,b,c],[.085,.053,.013],3,0)
        end=b+across*length*.24+up*.28
        tube([b,end],[.043,.012],3,0)
        for f in [-1,1]:
            card(a.lerp(b,.35),c-a+across*f*.31, (across+up*f*.79)*(.38*length))
            card(b,(end-b)*f+up*rand(.47,1.08)+d*.54,d*.58)
    for j in range(4):
        card(trunk[10],trunk[12]-trunk[10]+up*.4,radial(.8*j)*.72)

def cluster(grass):
    for i in range(5 if grass else 9):
        d=radial(i*2.4)
        card(d*rand(.0,.54)-up*.08,up*rand(.84,1.78)+d*.33,up.cross(d)*rand(.65,1.13),3)

for i,name in enumerate(['pino_alto_a','pino_alto_b','pino_torcido','arbol_muerto_a','arbol_muerto_b','maleza_densa','mata_pasto','roca_costa','roca_montana']):
    seed(110+i)
    if i<5:
        tree(i)
    elif i<7:
        cluster(i==6)
    else:
        seed(837+i)
        s=1.2 if i==7 else 2.5
        tube([up*s*t+radial(j)*.12 for j,t in enumerate([-.19,.13,.42,.64])],
             [s*.74,s,s*.82,s*.49],9,lambda j,k:7 if j==3 and k%3 else 5+k%2,.27)
    geo=bpy.data.meshes.new(name)
    geo.from_pydata(verts,[],faces)
    for mat in materials:
        geo.materials.append(mat)
    geo.polygons.foreach_set('material_index',ids)
    uv=geo.uv_layers.new() if i<7 else None
    for poly in geo.polygons if uv else []:
        for k,idx in enumerate(poly.loop_indices):
            v=verts[geo.loops[idx].vertex_index]
            uv.data[idx].uv=([(0,0),(1,0),(1,1),(0,1)][k] if poly.material_index in [2,3]
                             else ((k in (1,2))*.34,v.z*.36))
    obj=bpy.data.objects.new(name,geo)
    bpy.context.collection.objects.link(obj)
    geo.calc_loop_triangles()
    print(name,len(geo.loop_triangles),'triángulos')
    bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',export_yup=True)
    bpy.data.objects.remove(obj,do_unlink=True)
    verts.clear()
    faces.clear()
    ids.clear()
