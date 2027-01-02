"""Parcelas, expresadas en studs en el marco local de la isla."""
from catastro import *
import math, json

def plan(root,mask,height,cube):
    edificios=[]
    def reserva(x,z,w,d):
        mask[1024+math.floor(z-d/2)-4:1029+math.ceil(z+d/2),
             1024+math.floor(x-w/2)-4:1029+math.ceil(x+w/2),1]=255
    def lote(tipo,x,z,distrito='centro',giro=0):
        w,d,n,p,f,m=TIPOS[tipo]
        y=height(x,z+d/2*math.cos(giro))
        techo=max(height(x+i*w/2,z+j*d/2) for i in (-1,0,1) for j in (-1,0,1))
        assert techo-y<.54,(tipo,x,z,y,techo)
        y=max(techo,y)
        edificios.append(dict(tipo=tipo,x=x,z=z,y=round(y+.09,3),barrio=distrito,giro=giro))
        reserva(x,z,w,d)
        reserva(x,z+(d/2+2)*math.cos(giro),acceso(tipo)[0]+1,4)
    def parada(x,z,y):
        for s in (-1,1):
            cube(x+s*5,z-1,y,.27,.35,1.45*H,2)
            cube(x+s*3,z,y,.4,1.1,ASIENTO-.23,2)
        cube(x,z,y+ASIENTO-.23,8,1.35,.23,'Hoja')
        cube(x,z-1,y+ASIENTO,8,.19,1.47,'Hoja')
        cube(x,z+.35,y+1.45*H,11,4,.23,'Marino')
    def bombas(x,z,y):
        for s in (-1,1):
            cube(x+s*7,z,y,.54,.54,H*1.96,2)
            cube(x+s*7,z+1,y,2,1.4,H*.86,'Oxidado')
            cube(x+s*7,z+1.73,y+H*.5,1.6,.1,1,'VidrioOscuro',False)
        cube(x,z,y+H*1.96,24,9,.65,'Chapa')
    for i,x in enumerate([-145,-75,435,505,575]):
        for j,z in enumerate([-9,81,171,261,351]):
            k=i*5+j
            lote(['central','apartamentos','oficinas','banco'][(k+i)%4],x+(j%3-1)*4 if k else -137,z-18 if k else -22)
            if k in (0,6):
                continue
            if k in (2,17):
                parada(x-13,z+25,6)
                lote('control',x+14,z+17)
                for a in range(5):
                    cube(x-23+6*a,z+10,6.06,.15,13,.03,7,False)
            elif k==9:
                lote('escuela',x,z+20)
            else:
                lote(['clinica','tienda','garaje','diner'][k%4],x-15,z+18)
                lote(['tienda','diner','control','garaje','diner'][k%5],x+15,z+21)
    for x in (656,706,739):
        for j,z in enumerate(range(-26,280,36)):
            if min(abs(z-v) for v in (36,126,216))<18:
                continue
            lote(['pareada','estuco','cabana','granja','garaje'][(x+j)%5],x,z,'este')
    for x in (490,579,618):
        lote('hangares',x,491,'puerto')
    for i,x in enumerate(range(-667,-277,60)):
        for j,z in enumerate(range(366,696,60)):
            if (x,z) in [(-667,546),(-547,546),(-607,486),(-607,606)]:
                reserva(x,z,48 if z!=606 else 20,27)
                continue
            k=i*6+j
            if k in (3,24):
                lote('gasolinera',x,z-7,'barrio')
                bombas(x,z+10,6)
            elif k in (16,33):
                lote('escuela',x,z,'barrio')
                parada(x-10,z+15,6)
            elif k%4==1:
                lote('granja' if k%3 else 'pareada',x,z-3,'barrio')
                for lado in [-1,1]:
                    for a in range(4):
                        cube(x+lado*16,z-15+a*9,6,.29,.29,BARANDA,2)
                    for h in [1,2.55]:
                        cube(x+lado*16,z-2,6+h,.18,27,.28,'Hoja')
            else:
                lote(['cabana','ladrillo','estuco'][k%3],x-12,z+(k%5-2)*2,'barrio')
                lote(['garaje','control','cabana','ladrillo'][j%4],x+13,z-(k%4)*2,'barrio')
    for x in (-149,-120,-91):
        lote('cabana' if x==-120 else 'estuco',x,554,'sur')
        lote('pareada' if x==-91 else 'ladrillo',x,613,'sur')
    for x in (-735,-680,-574,-520):
        for z in (-45,104):
            lote('nave' if x!=-520 else 'hangares',x,z,'fabrica')
            if z==104:
                lote('taller',x,154,'fabrica')
                for s in (-1,1):
                    cube(x+s*9,133,6,.4,.4,11,2)
                cube(x,133,17,24,13,.4,'Chapa')
        if x<-630:
            lote('control',x,7,'fabrica')
        lote("tienda" if x==-574 else 'garaje',x,59,'fabrica')
    for z in (-5,83):
        lote('taller',-792,z,'fabrica')
    for x in (515,609):
        lote('hangares',x,-445,'norte')
    lote('control',562,-449,'norte')
    lote('control',-153,-625,'cima')
    lote('bombeo',-402,-188,'cantera')
    lote('gasolinera',490,-134,'ruta')
    bombas(490,-116,6)
    parada(512,-64,6)
    lote('granja',586,-96,'ruta')
    lote("control",-648,164,'ruta')
    lote('cabana',-506,12,'ruta')
    especiales=[(-607,606,20,19),(-564,6,40,25)]
    especiales.extend((x+i,z,20,19) for x,z in [(-667,546),(-547,546),(-607,486)] for i in [-14,14])
    for p in edificios:
        x,z=p['x'],p['z']
        w,d=TIPOS[p['tipo']][:2]
        for a,b,c,e in especiales:
            assert math.hypot(max(0,abs(x-a)-(w+c)/2),max(0,abs(z-b)-(d+e)/2))>=2*M,(x,z,a,b)
        especiales.append((x,z,w,d))
    tipos={t:dict(w=w,d=d,plantas=p,alto=ALTOS[f],luz=acceso(t)[0],azotea=t=='banco')
           for t,(w,d,n,p,f,m) in TIPOS.items()}
    datos=dict(metro=M,paso=PASO,h=H,muro=MURO,tramo=TRAMO,recorrido=RECORRIDO,tipos=tipos,parcelas=edificios)
    (root/'recursos/parcelas.json').write_text(json.dumps(datos,indent=1)+'\n')
    return especiales
