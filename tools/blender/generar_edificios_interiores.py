"""Las puertas miran hacia +Z de Godot. Los ejes de paso quedan libres."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).parent))
from escala_jugador import *
from fachadas import frente
from modulos import box,export,cyl
from math import atan,hypot

def muro(x,z,y,w,d,h,m=4):
    box(x,z,y,w,d,h,m,True)

def mesa(x,z,w,metal):
    for dx in [-w/2+.2,w/2-.2]:
        for dz in [-.78,.78]:
            muro(x+dx,z+dz,.1,.29,.28,MESA-.28,metal)
    muro(x,z,MESA-.16,w,2,.28,5)
    for j in range(4):
        box(x-w*.34+j*.64,z,MESA+.12,.31,.83,.16,0,False,(0,0,j*.62))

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

def fachada(z,piso,w,h,acceso,pared,tapiar=False):
    sentido=1 if z>0 else -1
    def panel(x,d,y,a,t,l,m,col):
        box(x,z+sentido*d,piso+y,a,t,l,m,col)
    frente(panel,w,h,acceso,True,pared,tapiar)

for i,name in enumerate(['casa_prologo_interior','casa_suburbana_interior_a','casa_suburbana_interior_b']):
    suelo=.12
    y=CASA+suelo
    muro(0,0,-CIMIENTO,20,19,CIMIENTO+suelo,3)
    muro(0,11.4,-CIMIENTO,15,3.8,CIMIENTO+suelo,5)
    fachada(9.5,suelo,20,CASA,PUERTA,'Ladrillo' if i==2 else 'Pared',i==1)
    fachada(-9.5,suelo,20,CASA,(0,PUERTA[1]),'Pared')
    for s in [-1,1]:
        muro(s*(10-MURO/2),0,suelo,MURO,19-2*MURO,CASA)
        muro(s*7,12.7,suelo,.38,.38,8.52,5)
        muro(s*5.1,12.7,suelo,4,.25,BARANDA,5)
        ancho=10-MURO-PUERTA[0]/2
        muro(s*(PUERTA[0]+ancho)/2,0,suelo,ancho,.43,CASA,4 if i==0 else 6)
    muro(0,0,suelo+PUERTA[1],PUERTA[0],.43,CASA-PUERTA[1])
    box(0,11.5,8.75,15.5,5.9,.25,'Chapa',True,(.11,0,0))
    # Hoja abatida a 90 grados por fuera de la luz útil.
    box(-PUERTA[0]/2-.18,7,suelo,.18,PUERTA[0],PUERTA[1],'Hoja',True)
    box(-PUERTA[0]/2-.35,5.7,suelo+MANILLA,.47,.4,.13,'Marco')
    signo=-1 if i==1 else 1
    if i:
        mesa(6*signo,3.5,4.6,5)
        estante(-5*signo,-7.8,6)
        muro(6*signo,-5,suelo,4,6,.92,9)
        box(6*signo,-7.2,1.04,3.22,.98,.42,4)
    techo(10,9.5,y,'Pizarra' if i!=2 else 'Chapa')
    muro(7,-5,y-1,1.5,1.5,5,'Ladrillo')
    export('interiores',name)

piso=.6
muro(0,0,-CIMIENTO,40,25,CIMIENTO+piso)
fachada(12.5,piso,40,NAVE,PORTON,'Chapa')
for s in [-1,1]:
    muro(s*(20-MURO/2),0,piso,MURO,25-2*MURO,NAVE,'Ladrillo')
    muro(s*11,14,0,8.7,1.52,2.7,3)
    for j in range(4):
        cyl(s*(8+j*2),7,1.65,.82,2.1,0,solid=True)
muro(0,-12.5+MURO/2,piso,40,MURO,NAVE,'Chapa')
box(0,12.76,piso+PORTON[1]+MARCO,PORTON[0]+.5,.38,3,'Chapa')
for j in range(6):
    box(0,12.99,piso+PORTON[1]+MARCO+.48*j,PORTON[0],.12,.12,0)
box(0,15.7,.09,PORTON[0]+1,6.4,.21,3,True,(.095,0,0))
techo(20,12.5,piso+NAVE,'Chapa')
export('interiores','taller_elena_interior')
