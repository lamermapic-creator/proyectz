"""Construcción modular en coordenadas X, Z de plano e Y de altura."""
from pathlib import Path
from math import sin,cos,tau
import bpy
from mathutils import Euler, Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
root=Path(__file__).resolve().parents[2]
mats=[]
for name,h in zip(['Oxido','Acero','Goma','Cemento','Cal','Madera','Moho','Senal','Teja','Tela','Vidrio'],
                  '713e29 444948 191a19 747368 978f78 654932 41483c 9e854a 59352c 81775b 273435'.split()):
    m=bpy.data.materials.new(name)
    m.diffuse_color=tuple((int(h[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
    m.metallic=.53 if name in ['Oxido','Acero'] else .0
    m.roughness=.46 if m.metallic else .8
    mats.append(m)
from fachadas import materiales, uv_metricas
materiales(bpy,mats)
parts={}
def mesh(points,polys,mat,solid):
    vs,fs,ids=parts.setdefault(solid,([],[],[]))
    n=len(vs)
    vs.extend(points)
    fs.extend(tuple(i+n for i in face) for face in polys)
    ids.extend([mat]*len(polys))

def box(x,z,y,w,d,h,m=3,solid=False,rot=(0,0,0)):
    if isinstance(m,str):
        m=next(i for i,mat in enumerate(mats) if mat.name==m)
    r=Euler(rot).to_matrix()
    vs=[Vector((x,-z,y+h*.5))+r@Vector((a*w,b*d,c*h)) for c in (-.5,.5)
        for a,b in [(-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5)]]
    mesh(vs,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],m,solid)

def cyl(x,z,y,r,h,m,axis=0,solid=False,n=12):
    rot=Euler((0,axis,0)).to_matrix()
    pts=[Vector((x,-z,y))+rot@Vector((r*cos(tau*i/n),r*sin(tau*i/n),k*h)) for k in [-.5,.5] for i in range(n)]
    fs=[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
    mesh(pts,fs+[tuple(reversed(range(n))),tuple(range(n,n*2))],m,solid)

def export(folder,name):
    path=root/'modelos/mundo'/folder
    path.mkdir(exist_ok=True,parents=True)
    for solid,(verts,faces,ids) in parts.items():
        key=name+('-colonly' if solid=='rampa' else ('-col' if solid else '_detalle'))
        data=bpy.data.meshes.new(key)
        data.from_pydata(verts,[],faces)
        uv_metricas(data)
        for m in mats:
            data.materials.append(m)
        data.polygons.foreach_set('material_index',ids)
        obj=bpy.data.objects.new(key,data)
        bpy.context.collection.objects.link(obj)
    bpy.ops.export_scene.gltf(filepath=str(path/(name+'.glb')),export_format='GLB',export_yup=True)
    for obj in list(bpy.context.scene.objects):
        bpy.data.objects.remove(obj,do_unlink=True)
    parts.clear()
