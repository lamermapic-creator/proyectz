import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from escala_jugador import cotas_prop
from modulos import box,cyl,export,parts
from random import uniform as r,seed
from math import pi
seed(52)
for truck in [False,True]:
    rear=-.48 if truck else 1.84
    roof=3.76 if truck else 3.14
    color=6 if truck else 0
    box(0,0,.65,3.75,9.35,1.01,color,True)
    box(0,-3.26,1.62,3.68,2.5,.29,0,False,(-.09,0,0))
    box(0,(rear-2)/2,roof,3.5,rear+2.12,.16,1,True)
    for side in [-1,1]:
        for z in [-3.03,3.1]:
            cyl(side*1.89,z,.77,.79,.48,2,pi/2,n=16)
            cyl(side*2.14,z,.77,.47,.04,0,pi/2)
            cyl(side*2.17,z,.77,.21,.07,1,pi/2)
        for z,tilt in [(-2.24,-.46),(rear+.25,.32)]:
            box(side*1.62,z,1.58,.2,.22,roof-1.34,1,False,(tilt,0,0))
        box(side*1.72,-.98,1.53,.16,.15,roof-1.42,0)
        box(side*1.84,-.43,1.1,.15,3.9,.87,color)
        box(side*1.35,-4.71,1.1,.65,.08,.32,7)
        box(side*1.35,4.72,1.1,.48,.08,.24,8)
        box(side*.82,-1,1.61,.92,.4,1.13,2,False,(.15,0,0))
        if truck:
            box(side*1.78,2.13,1.63,.19,4.84,.84,0,True)
        for _ in range(15):
            box(side*1.926,r(-2,1.6),r(1.15,1.7),.02,r(.06,.55),.13,8)
    box(0,4.36,1.61,3.7,.52 if truck else 2.1,.84 if truck else .27,0)
    box(0,-4.74,.62,3.98,.38,.3,1,False,(0,.064,0))
    for j in range(4):
        box(0,-4.69,.97+j*.14,1.72,.14,.07,2)
    destino=cotas_prop('camioneta' if truck else 'sedan')
    puntos=[p for vertices,_,_ in parts.values() for p in vertices]
    for eje,medida in enumerate(destino):
        bajo=min(p[eje] for p in puntos)
        alto=max(p[eje] for p in puntos)
        centro=bajo if eje==2 else (alto+bajo)/2
        for p in puntos:
            p[eje]=(p[eje]-centro)*medida/(alto-bajo)
    export('props','camioneta_abandonada' if truck else 'auto_oxidado_sedan')
box(0,0,0,.38,.38,12,0,True,(0,.17,0))
box(2.33,0,11.69,3.13,.24,.2,1)
box(3.69,0,11.33,1.6,.72,.38,0)
box(3.69,0,11.26,1.36,.61,.09,4)
box(-.96,0,0,.88,.88,1.4,3,True)
export('props','poste_luz_inclinado')
box(0,0,0,6,1.57,.6,3,True)
box(0,0,.58,6,.74,1.48,3,True)
for i in range(-2,3):
    box(i,.38,.88,.54,.03,.94,7,False,(0,.5,0))
export('props','barrera_concreto')
for x in [-4,0,4]:
    box(x,0,0,.19,.24,4,0,True,(0,x*.05,0))
for y in [1,3]:
    box(-2,0,y,4,.13,.14,1,True)
    box(2,0,y-.55,4,.13,.14,0,True,(0,.29,0))
for i in range(22):
    box(-4+.36*i,0,.08,.072,.08,r(1,4),1,False,(0,r(-.16,.16),0))
export('props','valla_metalica_rota')
cyl(0,0,1,.71,2,0,solid=True)
for y in [.11,.65,1.42,1.96]:
    cyl(0,0,y,.744,.092,1)
export('props','barril_oxidado')
for i in range(48):
    box(r(-1.7,1.7),r(-1,1),r(-.14,.27),r(.15,1),r(.15,.59),r(.22,.49),i%6,False,(r(-.45,.45),r(-.3,.3),r(0,6)))
export('props','monticulo_escombros')
