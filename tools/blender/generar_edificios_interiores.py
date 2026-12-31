"""Las puertas miran hacia +Z de Godot. Los ejes de paso quedan libres."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).parent))
from modulos import box,export,cyl
from math import atan,hypot

def muro(x,z,y,w,d,h,m=4):
    box(x,z,y,w,d,h,m,True)

def mesa(x,z,w,metal):
    for dx in [-w/2+.2,w/2-.2]:
        for dz in [-.78,.78]:
            muro(x+dx,z+dz,.1,.29,.28,2.42,metal)
    muro(x,z,2.49,w,2,.28,5)
    for j in range(4):
        box(x-w*.34+j*.64,z,2.77,.31,.83,.16,0,False,(0,0,j*.62))

def estante(x,z,w):
    for dx in [-w/2,w/2]:
        muro(x+dx,z,.1,.16,1.46,5.8,0)
    for i in range(4):
        muro(x,z,.4+i*1.61,w,1.4,.16,1)
        for k in range(i%3+1):
            box(x-w*.39+k*.95,z,.56+i*1.61,.86,1,.48+k*.19,5+k%2)

def techo(w,d,h,m):
    for lado in [-1,1]:
        for i in range(9):
            if lado==1 and i==5:
                continue
            box(lado*(w+.93)/2,(i-4)*(2*d+2)/9,h+1.36,
                hypot(w+.93,3.4),(2*d+2)/9,.35,m,True,(0,lado*atan(3.4/(w+.93)),0))
        for j in range(10):
            box(0,lado*d,h+.326*j,2*w*(1-j*.095),.53,.34,m)
    for i in [-.81,-.44,0,.43,.81]:
        muro(0,i*d,h-.45,w*2,.34,.45,5)
    box(0,0,h+3.12,.67,2*d+2,.47,1)

def ventana(x,z):
    muro(x,z,0,4.4,.52,2.9)
    muro(x,z,6.3,4.4,.52,2.7)
    for dx in [-2.12,0,2.12]:
        box(x+dx,z,2.9,.16,.58,3.4,5)
    for y in [2.82,6.21]:
        box(x,z,y,4.62,.86,.19,5)
    for k in range(3):
        box(x+1.19,z+.32,3.55+k*.63,2.87,.16,.36,5,False,(0,-.16+k*.23,0))

for i,name in enumerate(['casa_prologo_interior','casa_suburbana_interior_a','casa_suburbana_interior_b']):
    y=9
    muro(0,0,-2,20,19,2.12,3)
    muro(0,11,-2,15,4.6,2.12,5)
    muro(0,9.25,7.55,5,.52,1.45)
    for s in [-1,1]:
        muro(s*3.35,9.25,0,1.7,.52,y)
        ventana(s*6.4,9.25)
        muro(s*9.3,9.25,0,1.4,.52,y)
        muro(s*9.75,0,0,.5,18.5,y)
        muro(s*7,12.7,.12,.38,.38,7.79,5)
        muro(s*5.1,12.7,.12,4,.25,1.53,5)
        ventana(s*5,-9.25)
        muro(s*8.6,-9.25,0,2.8,.52,9)
        muro(s*6,0,0,7.6,.43,y,4 if i==0 else 6)
        for j in range(8):
            box(s*9.47,0,.1+j*.22,.08,18,.18,5)
    muro(0,-9.25,0,5.6,.52,9)
    muro(0,0,7.65,4.4,.43,1.35)
    box(0,11.5,7.96,15.5,5.9,.25,8,True,(.11,0,0))
    for s in [-1,1]:
        box(s*2.5,9.46,.14,.22,.65,7.5,5)
    box(0,9.46,7.44,5.3,.65,.22,5)
    # Puerta rota abatida hacia dentro.
    box(-2.75,7,.2,.2,4.42,6.94,5,True,(0,0,.08))
    signo=-1 if i==1 else 1
    mesa(6*signo,3.5,4.6,5)
    estante(-5*signo,-7.8,6)
    muro(6*signo,-5,.14,4,6,.92,9)
    box(6*signo,-7.2,1.06,3.22,.98,.42,4)
    for j in range(4):
        box(-6*signo+j*.36,3.4,.12+.17*j,4,.56,.15,5,False,(0,0,j*.38))
    techo(10,9.5,y,8 if i!=2 else 1)
    muro(7,-5,8,1.5,1.5,5,8)
    export('interiores',name)

muro(0,0,-2,40,25,2.6)
for s in [-1,1]:
    muro(s*19.68,0,0,.64,25,12,1)
    muro(s*12.5,12.18,0,15,.64,12,0)
    for x in [6,12,18]:
        muro(x*s,12.59,.5,.34,.28,11.7,1)
    for j in range(12):
        box(s*12.5,12.53,.6+j*.87,14.8,.16,.11,1)
    estante(s*13,-10.9,10)
    mesa(s*13,-5,9,1)
    muro(s*11,14,0,8.7,1.52,2.7,3)
    for j in range(4):
        cyl(s*(8+j*2),7,1.65,.82,2.1,0,solid=True)
muro(0,-12.18,0,40,.64,12,1)
muro(0,12.18,8.8,10,.64,3.2,1)
for j in range(6):
    box(0,12.56,8.8+.48*j,10,.16,.15,0)
box(0,15.18,.11,10,6.4,.21,3,True,(.095,0,0))
techo(20,12.5,12,0)
export('interiores','taller_elena_interior')
