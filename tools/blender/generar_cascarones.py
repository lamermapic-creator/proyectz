"""blender -b --python-exit-code 1 -P tools/blender/generar_cascarones.py"""
import sys,math
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from modulos import box,mesh,export,mats
from fachadas import frente
from catastro import *

def cubierta(w,d,y,material):
    # Un solo sólido triangular para cada hastial, sin la pila de listones a 90 grados.
    subida=H*.47
    pendiente=subida/(w/2)
    for s in [-1,1]:
        a=w/2+.68
        box(s*a/2,0,y+subida-a*pendiente/2-.05,a*math.hypot(1,pendiente),d+1.4,.25,
            material,True,(0,s*math.atan(pendiente),0))
    puntos=[(x,z,y+h) for z in [-d/2,d/2] for x,h in [(-w/2,0),(w/2,0),(0,subida)]]
    mesh(puntos,[(0,1,2),(5,4,3)],4,False)
    box(0,0,y+subida,.46,d+1.6,.17,'Marco')

def escalera(w,d,base):
    # Dos tramos y un descansillo. La cara superior de la rampa pasa bajo los peldaños.
    borde=-w/2+MURO
    fin=RECORRIDO/2
    alto=OFICINA/2
    ancho=TRAMO*2
    box(borde+TRAMO,-fin-TRAMO/2,base+alto-.28,ancho,TRAMO,.28,'Alfeizar',True)
    for i in [0,1]:
        signo=1-2*i
        x=borde+(i+.5)*TRAMO
        suelo=base+i*alto
        for k in range(PELDAÑOS):
            box(x,signo*(fin-(k+.5)*HUELLA),suelo+(k+.5)*alto/PELDAÑOS-.22,
                TRAMO,HUELLA,.22,'Alfeizar')
        v=[(x+dx,signo*(t*RECORRIDO-fin),suelo+t*alto+h)
           for h in [-.18,0] for t in [0,1] for dx in [-TRAMO/2,TRAMO/2]]
        fs=[(0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)]
        mesh(v,fs if signo>0 else [f[::-1] for f in fs],3,'rampa')
        for lado in ([1] if i==0 else [-1,1]):
            u=x+lado*(TRAMO/2-.09)
            for j in range(5):
                box(u,signo*(fin-j*RECORRIDO/4),suelo+j*alto/4,.13,.13,BARANDA,'Marco',True)
            box(u,0,suelo+alto/2+BARANDA-.08,.16,math.hypot(alto,RECORRIDO),.16,
                'Marco',True,(signo*math.atan(alto/RECORRIDO),0,0))
    box(borde+TRAMO,-fin-TRAMO,base+alto,ancho,.15,BARANDA,'Marco',True)

def forjado(w,d,y,ultimo=False):
    # Vacío de escalera y banda frontal continua de acceso.
    izq=-w/2+MURO
    limite=izq+2*TRAMO
    fin=RECORRIDO/2
    box((limite+w/2)/2,0,y-.32,w/2-limite,d,.32,3,True)
    box((limite-w/2)/2,(fin+d/2)/2,y-.32,limite+w/2,d/2-fin,.32,3,True)
    fondo=d/2-fin-TRAMO
    box((limite-w/2)/2,-d/2+fondo/2,y-.32,limite+w/2,fondo,.32,3,True)
    # Separar los huecos sin cerrar el primer peldaño de la siguiente planta.
    if ultimo:
        box(izq+TRAMO/2,fin+.07,y,TRAMO,.15,BARANDA,1,True)
    box(izq+TRAMO,-fin-TRAMO-.08,y,2*TRAMO,.15,BARANDA,1,True)
    box(limite+.05,-fin-TRAMO/2,y,.16,TRAMO,BARANDA,1,True)

def generar():
    for tipo,(w,d,n,libres,familia,pared) in TIPOS.items():
        h=ALTOS[familia]
        luz=acceso(tipo)
        azotea=tipo=='banco'
        box(0,0,-CIMIENTO,w,d,CIMIENTO,'Alfeizar',True)
        for k in range(n):
            if k and k<libres:
                forjado(w,d,h*k,k==libres-1 and not azotea)
            if k+1<libres or azotea:
                escalera(w,d,k*h)
            for lado in range(4):
                def panel(u,p,y,a,t,l,m,col):
                    s=1 if lado<2 else -1
                    solido=col and k<libres
                    if m=="VidrioOscuro" and k<libres and (lado+k+int(u))%3==0:
                        l*=.34
                    if lado%2:
                        box(s*(w/2+p),u,y+h*k,t,a,l,m,solido)
                    else:
                        box(u,s*(d/2+p),y+h*k,a,t,l,m,solido)
                acceso_real=k==0 and (lado==0 or (lado==2 and familia=='nave'))
                puerta=luz if acceso_real else (0,luz[1])
                frente(panel,d-2*MURO if lado%2 else w,h,puerta,True,pared,tipo=='pareada' and lado==0)
            if familia=='torre':
                for s in [-1,1]:
                    box(0,s*(d/2+.1),(k+1)*h-.55,w+.5,.24,.5,'Marco')
                    box(s*(w/2+.1),0,(k+1)*h-.55,.24,d,.5,'Marco')
        if familia=='casa' and tipo!='control':
            cubierta(w,d,h,'Pizarra' if tipo!='cabana' else 'Chapa')
            box(-w*.29,-3,h,1.15,1.15,H*.54,'Ladrillo')
            box(0,d/2+.94,-.35,PUERTA[0]+2,1.88,.35,'Alfeizar',True)
        elif azotea:
            forjado(w,d,h*n,True)
            for s in [-1,1]:
                box(0,s*(d/2-.15),h*n,w,.3,BARANDA,3,True)
                box(s*(w/2-.15),0,h*n,.3,d-.6,BARANDA,3,True)
        else:
            box(0,0,n*h,w+.65,d+.65,.36,'Chapa' if familia=='nave' else 'Alfeizar',True)
        if n>libres:
            box(0,0,h*libres,w,d,.33,3,True)
            # El tramo clausurado queda al fondo de la última planta.
            for i in range(5):
                box(-w/2+MURO+TRAMO/2,RECORRIDO/2+.09,(libres-1)*h+1+i*1.12,TRAMO*.96,.23,.71,'Hoja',True,(0,i*.08-.15,0))
        if familia=='nave':
            # Nervios, canalón, guías de persiana y faldón sobre el vano.
            for s in [-1,1]:
                box(s*(w/2-.21),d/2+.13,0,.48,.37,h+.23,'Marco')
                box(s*(luz[0]/2+.37),d/2+.19,0,.32,.38,luz[1]+.43,'Oxido')
                for i in range(6):
                    box(s*(w/2+.16),(i-2.5)*d/6,0,.33,.52,h,'Acero')
            box(0,d/2+.31,h-.44,w+.4,.6,.46,'Acero')
            for i in range(9):
                box(0,d/2+.31,luz[1]+.4+i*.34,luz[0]+.54,.21,.29,'Marco')
            box(0,d/2+.7,luz[1]+3.61,luz[0]+1.7,2,.2,'Chapa')
        if familia=='local':
            box(0,d/2+.98,luz[1]+.85,w*.93,2.3,.29,'Marco')
            box(0,d/2+.22,luz[1]+1.3,w*.62,.37,1.35,2)
            if tipo=='clinica':
                box(0,d/2+.48,luz[1]+1.4,.4,.14,1.15,7)
                box(0,d/2+.48,luz[1]+1.77,1.15,.14,.4,7)
        export('arquitectura/cascarones',tipo)
if __name__=='__main__':
    generar()
