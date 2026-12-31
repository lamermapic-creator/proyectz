"""Ejecutar con Python, Pillow, NumPy y SciPy antes de generar_vegetacion.py."""
from pathlib import Path
from PIL import Image,ImageDraw
from scipy.ndimage import map_coordinates, distance_transform_edt
import numpy as np
from random import seed,uniform as r
from math import sin,cos
seed(724)
out=Path(__file__).resolve().parents[2]/'texturas/mundo/vegetacion'
out.mkdir(exist_ok=True,parents=True)
rng=np.random.default_rng(5)
y,x=np.mgrid[:1024,:1024]
def ruido(h,w,warp=0):
    return map_coordinates(rng.normal(size=(h,w)),(y*h/1024,(x+warp)*w/1024),mode='grid-wrap')
def guardar(a,k):
    Image.fromarray(np.uint8(np.clip(a,0,255))).save(out/(k+'.png'))
def normal(h,k):
    dy,dx=[np.roll(h,1,i)-np.roll(h,-1,i) for i in (0,1)]
    v=np.dstack([dx,-dy,np.ones_like(dx)])
    guardar(127.5+127.5*v/np.linalg.norm(v,axis=2,keepdims=True),k+'_normal')
f=ruido(390,555)
pliegue=ruido(9,65,ruido(5,5)*8+ruido(38,32)*1.5)
h=ruido(24,142)*.21+f*.085+np.tanh(pliegue)*.48
m=np.clip(ruido(10,8)+f*.24-.48,0,1)
guardar([70,52,40]+(22*h+f*7)[:,:,None]+m[:,:,None]*[8,31,1],'corteza_pino_albedo')
guardar(162+22*h-28*m,'corteza_pino_roughness')
normal(h,'corteza_pino')
for especie in ['ramas_pino','follaje_hoja_seca','pasto_muerto','silueta_pino']:
    im=Image.new('RGBA',(1024,1024))
    draw=ImageDraw.Draw(im)
    def color(k):
        return tuple(int(c*k) for c in ([112,103,62] if especie=='pasto_muerto' else [54,78,51]))
    def fronda(X,Y,ang,l,ancho,hoja):
        a,b=sin(ang),-cos(ang)
        draw.line((X,Y,X+a*l,Y+b*l),(84,67,41),max(2,int(ancho*.12)))
        for t in np.linspace(.04,1,40 if not hoja else 15):
            for s in (-1,1):
                u,v=X+t*l*a,Y+t*l*b
                w=ancho*r(.6,1.4)*(1.1-t**3)
                q=ang+s*r(.55,1.22)
                e,g=sin(q)*w,-cos(q)*w
                k=.19 if hoja else .056
                draw.polygon([(u,v),(u+.4*e-k*g,v+.4*g+k*e),(u+e,v+g),(u+.42*e+k*g,v+.42*g-k*e)],color(r(.58,1.55)))
    if especie=='pasto_muerto':
        for i in range(184):
            u=r(153,871)
            d=r(-190,190)+(u-512)*.38
            h=r(270,969)*(1-abs(u-512)/980)
            w=r(3,14)
            draw.polygon([(u-w,1024),(u+d*.27-w*.52,1024-h*.69),(u+d,1024-h),(u+d*.27+w*.52,1024-h*.69),(u+w,1024)],color(r(.5,1.6)))
    elif especie=='silueta_pino':
        draw.line((512,1024,512,15),(56,41,32),28)
        for i in range(135):
            v=r(56,848)
            fronda(512,v,(-1)**i*r(1.27,1.98),r(.21,.52)*v,47,False)
    elif especie=='ramas_pino':
        draw.line((512,1024,512,75),(72,52,35),17)
        for j in range(17):
            v=947-49*j
            for s in [-1,1]:
                fronda(512,v,s*r(.58,1.17),r(.71,1.06)*(v*.39+83),r(47,92),False)
        fronda(512,245,0,210,53,False)
    else:
        for j in range(10):
            ang=r(-.98,.98)
            fronda(512,1023,ang,r(510,920)-abs(ang)*270,104,True)
    px=np.array(im)
    idx=distance_transform_edt(px[:,:,3]==0,return_indices=True,return_distances=False)
    px[:,:,:3]=px[idx[0],idx[1],:3]
    guardar(px,especie+'_rgba')
    if especie=='ramas_pino':
        normal((px[:,:,1].astype(float)/130+f*.12)*(px[:,:,3]>0),'ramas_pino')
