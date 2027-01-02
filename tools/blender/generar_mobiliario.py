"""blender -b --python-exit-code 1 -P tools/blender/generar_mobiliario.py"""
import sys, math
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from modulos import box as b,cyl,parts,mats,bpy,root,uv_metricas
from escala_jugador import *
from random import Random
azar=Random(72)

def pieza(nombre):
    vs,fs,ids=parts.pop(False)
    data=bpy.data.meshes.new(nombre)
    data.from_pydata(vs,[],fs)
    uv_metricas(data)
    for mat in mats:
        data.materials.append(mat)
    data.polygons.foreach_set('material_index',ids)
    obj=bpy.data.objects.new(nombre,data)
    bpy.context.collection.objects.link(obj)

def tabla(w,d,h,m=5):
    for s in (-1,1):
        for t in (-1,1):
            b(s*(w/2-.18),t*(d/2-.18),0,.21,.21,h-.17,m)
    b(0,0,h-.17,w,d,.17,m)

def radio(x,z,y):
    b(x,z,y,1.45,.66,.87,6)
    b(x-.24,z+.34,y+.42,.75,.045,.24,7)
    for i in range(5):
        b(x-.56+i*.15,z+.34,y+.08,.065,.05,.25,2)
    b(x+.46,z+.34,y+.18,.3,.12,.4,1)
    b(x+.53,z,y+.84,.04,.04,1.37,1,False,(0,.15,0))

for i,n in enumerate('mesa escritorio pupitre banco caja lavabo cocina radio mostrador'.split()):
    w,d,h=(.48*H,.31*H,MESA) if i==2 else (.72*H,.36*H,BANCO if i>=3 else MESA)
    tabla(w,d,h,5 if i<3 else 1)
    if i in [1,3,4,6,8]:
        b(-w*.25,-.1,.15,w*.48,d-.25,h-.32,6 if i<3 else 1)
        for k in range(3):
            b(-w*.25,d*.5,k*.72+.24,w*.45,.25,.62,5 if i<3 else 0)
            b(-w*.25,d*.5+.16,k*.72+.6,.63,.12,.06,1)
    if i in (0,1,2,8):
        for k in range(3):
            b(-.74+k*.47,.1,h+k*.025,.65,.93,.025,4,False,(0,0,.7*k))
    if i==3:
        for j in range(4):
            b(-1.4+j*.8,0,h,.28,1,.11,0,False,(0,0,.3*j))
        b(0,-d/2,h,w,.18,2.36,5)
        for k in range(7):
            b(-1.6+k*.54,-d/2+.14,h+.6,.11,.13,1.15,1)
            b(-1.6+k*.54,-d/2+.14,h+1.65,.34,.16,.18,1)
    if i==4:
        b(0,0,h,1.8,1.28,.42,2)
        b(0,-.32,h+.42,1.64,.61,.8,4)
        b(0,.2,h+.42,1.26,.37,.08,7)
    if i==5:
        cyl(0,0,h+.19,.88,.38,4)
        cyl(0,0,h+.39,.71,.04,1)
        b(0,-.8,h,.13,.13,1.14,1)
        b(0,-.54,h+1.03,.14,.62,.14,1)
    if i==6:
        for x in (-1,1):
            for z in (-.5,.5):
                cyl(x,z,h+.04,.42,.08,2)
        b(1,d/2,.42,1.72,.14,1.35,10)
    if i==7:
        radio(.25,.12,h)
    pieza(n)
tabla(ASIENTO,ASIENTO,ASIENTO)
b(0,-.68,ASIENTO,ASIENTO,.17,ASIENTO,5)
pieza('silla')
for n in ['sofa','cama','camilla','colchon','saco']:
    w=H*(.94 if n=='sofa' else 1.06)
    d=H*(.39 if n in ['sofa','saco'] else .51)
    y=0
    if n in ['cama','camilla','sofa']:
        y=BANCO-.57 if n=='camilla' else ASIENTO-.57
        tabla(w,d,y,1 if n=='camilla' else 5)
        b(0,-d*.5,0,w,.17,y+1.91 if n=='sofa' else y+.45,6 if n=='sofa' else 1)
    b(0,0,y,w,d,.57,6 if n in ['saco','sofa'] else 9)
    b(w*.35,0,y+.57,w*.22,d*.85,.32,4)
    b(-.14*w,0,y+.57,w*.52,d+.11,.09,6 if n!='camilla' else 4)
    pieza(n)
for i,n in enumerate(['librero','estanteria','rack','locker','archivo','nevera']):
    w,d,h=[4.6,4.4,5.4,3,2.8,3.2][i],1.72,H*(1.27 if i==2 else .95)
    for s in [-1,1]:
        b(s*(w/2-.1),0,0,.2,d,h,5 if i==0 else 1)
    b(0,-d/2,0,w,.16,h,5 if i==0 else 6)
    if i<3:
        for j in range(5):
            a=(h-.16)*j/4
            b(0,0,a,w-.4,d,.16,5 if i==0 else 1)
            if j==4: break
            for k in range(8 if i==0 else 3):
                if azar.random()<.24: continue
                ancho=(w-.5)/(8 if i==0 else 3)
                b(-w/2+.25+(k+.5)*ancho,0,a+.16,ancho-.05,d*.72,azar.uniform(.46,1.14),azar.choice([0,4,5,6,9]))
    else:
        for j in range(4 if i==4 else 2):
            u=h/(4 if i==4 else 2)
            a=.52 if i==4 and j==2 else 0
            b(0,a/2,j*u,w-.4,d+a,u-.09,4 if i==5 else 6)
            b(w*.26,d/2+a+.06,j*u+u*.48,.14,.12,u*.47,1)
    pieza(n)
b(0,0,0,1.8,1.7,1.5,5)
for s in [-1,1]:
    b(s*.56,0,-.01,.14,1.74,1.54,1)
pieza('cajon')
for x in [-1.4,0,1.4]:
    b(x,0,0,.34,2.8,.24,5)
for k in range(6):
    b(0,-1.2+k*.48,.24,3.7,.36,.13,5)
pieza('pale')
for k in range(3):
    b(0,0,.36+k*.86,4.2,.21,.58,5,False,(0,.14*(-1)**k,0))
pieza('tablas')
for i,n in enumerate(['yeso','vidrios','hollin','humedad','raices','brasas','moho']):
    for j in range(18):
        a=azar.uniform(0,6.28)
        r=azar.uniform(.1,1.35)
        y=azar.uniform(.06,.45) if i in [0,5] else .012+j*.003
        b(math.sin(a)*r,math.cos(a)*r*.64,0,azar.uniform(.14,.85),.12 if i==4 else azar.uniform(.13,.58),
          y,[3 if j%2 else 0,'VidrioOscuro',2,'VidrioOscuro',5,2,6][i],False,(0,0,a))
    pieza(n)
b(0,0,0,1.2,.71,.37,1)
b(.22,.04,.37,.57,.5,.35,7)
pieza('lampara')
b(0,0,0,3.46,.92,.31,5)
for k in [-1,1]:
    b(k*1.49,0,.31,.22,.87,2.44,5)
pieza('volcada')
b(0,0,0,4,.74,.6,2,False,(0,0,.19))
pieza('viga')
b(0,0,0,3.4,.42,.18,5)
b(0,0,.18,3.25,.3,H*.81,9)
pieza('biombo')
b(0,0,0,1.9,1.8,ASIENTO,4)
b(0,-.61,ASIENTO,1.9,.51,1.29,4)
cyl(0,.21,ASIENTO+.01,.58,.02,2)
pieza('inodoro')
b(0,0,0,2.12,.65,.17,4)
b(0,0,.17,2.33,.76,.25,1)
for x in [-.83,.83]:
    b(x,0,.42,.048,.048,2.3,1)
pieza('plafon')
bpy.ops.export_scene.gltf(filepath=str(root/'modelos/mundo/interiores/kit.glb'),export_format='GLB')
