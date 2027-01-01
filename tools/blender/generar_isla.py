"""Desde la raíz: blender --background --python tools/blender/generar_isla.py.
Coordenadas de diseño X este, Z sur, altura Y. Blender usa (X,-Z,Y).
"""
from pathlib import Path
import json, math, struct, zlib, random
import bpy, sys
sys.path.insert(0,str(Path(__file__).parent))
from escala_jugador import *
from fachadas import frente, materiales as registrar, uv_metricas
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
TEX = ROOT/'texturas/mundo'
MOD = ROOT/'modelos/mundo'
DATA = ROOT/'recursos/terrain_data'
for path in [TEX, MOD, DATA]:
    path.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(841)
random.seed(841)
N = 2048
z,x = np.mgrid[-1024:1024,-1024:1024].astype('f')

def smooth(v):
    t = np.clip(v,0,1)
    return t*t*(3-2*t)

def noise(n):
    # Interpolación separable de ruido a distintas escalas.
    a = rng.normal(size=(n+1,n+1)).astype('f')
    for _ in range(2):
        i = np.arange(N)*n/N
        k = i.astype(int)
        a = (a[k]+(a[k+1]-a[k])*smooth(i-k).astype('f')[:,None]).T
    return a

fine = noise(256)*.42+noise(700)*.22+noise(1500)*.11
rock = noise(16)*3+noise(40)*2+noise(94)+fine
coast = 1-(abs(x/930)**3+abs(z/887)**3)**(1/3)+noise(10)*.052+rock*.006
coast = np.minimum(coast,(1004-np.maximum(abs(x),abs(z)))/370)
h = 9+rock+noise(8)*5
mount = np.exp(-((x+240)/555)**2-((z+583)/217)**2)
h += mount*(126+rock*3+noise(13)*18-abs(noise(23))*19)
h += 135*np.exp(-((x+150)/105)**2-((z+620)/99)**2)
h = np.maximum(h,4+fine)
h = 4+(h-4)*176/(h.max()-4)
h = -20+(h+20)*smooth((coast+.071)/.129)
rio = 185+84*np.sin(z*.006)+39*np.sin(z*.013)
bank = abs(x-rio)-48-130*smooth((z-395)/415)+rock*1.3
h = -20+(h+20)*smooth((bank+32)/66)
# Marismas y brazos del delta.
for i in range(3):
    d = abs(x+105-i*84+36*np.sin(z*.021+i))
    h -= (h+6)*smooth((z-480)/185)*smooth((30-d)/21)*(h>0)
# Bancos de extracción desplazados y planos de corte oblicuos.
u,v = (x+371)*.84,z+323
fractura = 2.2*rock+1.5*fine
pit = np.full_like(h,-10)
for i, radio in enumerate([21,42,66,81,103,121,139]):
    a,b = u+7*math.sin(i*1.8), v+6*math.cos(i*1.1)
    r = np.maximum.reduce((np.hypot(a,b)*.91, 1.31*a+.29*b,
                           -.66*a-1.09*b, .49*a-1.11*b, -.97*a+.8*b))
    borde = r+fractura+3*np.sin(.07*a+.043*b+i)+fine*i
    pit += (4 if i<3 else 5)*smooth((borde-radio)/3.5)
pit += (.66*fine+.28*rock)*smooth((r-16)/18)
h += (pit-h)*smooth((169-borde)/31)
del pit, borde, a, b, u, v, fractura

def pad(a,b,w,d,y):
    global h
    k = smooth((26-np.maximum(abs(x-a)-w,abs(z-b)-d))/26)
    h += (y-h)*k

for p in [(-487,516,242,196,6),(-630,27,152,152,6),(-90,180,115,242,6),
          (505,123,133,305,6),(566,-415,96,84,9),(-395,-175,67,36,6),
          (-150,-620,16,17,180),(-177,-610,8,8,179),(-120,584,46,39,4),(719,112,68,187,6),(554,528,96,68,5)]:
    pad(*p)
roads = np.zeros_like(h)
def road(points,width=12):
    nearest = np.full_like(h,1000) if len(points)>20 else None
    for (a,b,c),(d,e,f) in zip(points,points[1:]):
        sl = np.s_[min(b,e)-24+1024:max(b,e)+1049,min(a,d)-24+1024:max(a,d)+1049]
        dx,dz = d-a,e-b
        t = np.clip(((x[sl]-a)*dx+(z[sl]-b)*dz)/(dx*dx+dz*dz),0,1)
        dist = np.hypot(x[sl]-a-dx*t,z[sl]-b-dz*t)-width/2
        blend = smooth((16-dist)/14)
        if nearest is not None:
            blend *= dist < nearest[sl]
            nearest[sl] = np.minimum(dist,nearest[sl])
        h[sl] += (c+t*(f-c)-h[sl])*blend
        roads[sl] = np.maximum(roads[sl],smooth(1-dist))

def flat(*points):
    road([(a,b,6) for a,b in points])
for a in range(-697,-276,60):
    flat((a,336),(a,696))
for b in range(336,697,60):
    flat((-697,b),(-277,b))
for a in [-180,-110,-40,400,470,540,610]:
    flat((a,-54),(a,396))
for b in [-54,36,126,216,306,396]:
    flat((-180,b),(-40,b))
    flat((400,b),(610,b))
flat((-637,336),(-630,130),(-630,-95),(-498,-170),(-394,-170))
flat((-630,36),(-340,36),(-180,36))
flat((-277,396),(-180,396))
for b in [-54,36,126,216]:
    flat((610,b),(762,b))
for a in [683,762]:
    flat((a,-54),(a,279))
road([(540,396,6),(540,528,5),(611,528,5)])
# Explanadas de carga con acceso desde los almacenes, sin dedos de hormigón en tierra.
pad(-788,42,23,80,6)
flat((-789,36),(-630,36))
road([(540,528,5),(540,565,5),(618,565,5)])
road([(540,565,5),(489,565,5)])
road([(-277,576,6),(-120,584,4)])
road([(540,-54,6),(550,-224,7),(566,-415,9)])
# Serpentinas con descansos y curvas de radio amplio.
route = [(-180,-54,6),(-144,-189,17),(-80,-280,38),(12,-354,57),
         (-13,-396,67),(-182,-430,98),(-215,-464,107),(-170,-495,116),
         (4,-513,139),(23,-562,146),(-34,-600,160),(-150,-620,180)]
for _ in range(3):
    route = [route[0]]+[tuple(round(a*(1-t)+b*t) for a,b in zip(u,v))
             for u,v in zip(route,route[1:]) for t in [.25,.75]]+[route[-1]]
# Perfil continuo por longitud de arco. No redondear cotas en las curvas.
distances = np.linalg.norm(np.diff(np.array(route)[:,:2],axis=0),axis=1)
lengths = np.r_[0,distances.cumsum()]
route = [(a,b,float(6+174*length/lengths[-1])) for (a,b,_),length in zip(route,lengths)]
# Una sola mezcla por píxel. Ponderar cotas de ramales vecinos fuera de la
# plataforma evita saltos en la bisectriz entre dos curvas de distinta altura.
def serpentinas():
    suma=np.zeros_like(h)
    pesos=np.zeros_like(h)
    distancia=np.full_like(h,1e3)
    rasante=np.zeros_like(h)
    for (a,b,c),(u,v,w) in zip(route,route[1:]):
        sl=np.s_[min(b,v)+958:max(b,v)+1091,min(a,u)+958:max(a,u)+1091]
        dx,dz=u-a,v-b
        t=np.clip(((x[sl]-a)*dx+(z[sl]-b)*dz)/(dx*dx+dz*dz),0,1)
        r=np.hypot(x[sl]-a-t*dx,z[sl]-b-t*dz)
        nivel=c+t*(w-c)
        peso=smooth((64-r)/55)**2/(r+1)**2
        suma[sl]+=peso*nivel
        pesos[sl]+=peso
        rasante[sl]=np.where(r<distancia[sl],nivel,rasante[sl])
        distancia[sl]=np.minimum(distancia[sl],r)
    anillo=smooth((distancia-9)/16)
    media=suma/np.maximum(pesos,1e-14)
    objetivo=rasante+anillo*(media-rasante+.35*rock+.36*fine)
    mezcla=smooth((60-distancia)/51)
    mezcla*=smooth((np.hypot(x+177,z+610)-10)/15)
    h[:]+=(objetivo-h)*mezcla
    roads[:]=np.maximum(roads,smooth(8-distancia))
serpentinas()

bridges = []
for b in [36,216,396]:
    center = round(float(rio[1024+b,1024]))
    a,d = center-112,center+112
    flat((-40,b),(a,b))
    flat((d,b),(400,b))
    bank_area = h[1024+b-9:1024+b+10,1024+a:1024+d+1]
    np.minimum(bank_area,6,out=bank_area)
    bridges.append((a,d,b))
h = np.clip(h,-20,180).astype('<f4')
def height(a,b):
    return float(h[round(b)+1024,round(a)+1024])

# OpenEXR de un canal R FLOAT sin compresión ni transformación de color.
def le(i):
    return struct.pack('<I',i)
def attr(n,t,v):
    return n.encode()+b'\0'+t.encode()+b'\0'+le(len(v))+v
box = le(0)*2+le(N-1)*2
header = le(20000630)+le(2)+attr('channels','chlist',b'R\0'+le(2)+le(0)+le(1)*2+b'\0')
header += attr('compression','compression',b'\0')+attr('dataWindow','box2i',box)+attr('displayWindow','box2i',box)
header += attr('lineOrder','lineOrder',b'\0')+attr('pixelAspectRatio','float',struct.pack('<f',1))
header += attr('screenWindowCenter','v2f',bytes(8))+attr('screenWindowWidth','float',struct.pack('<f',1))
header += b'\0'
with (TEX/'isla_heightmap.exr').open('wb') as out:
    out.write(header)
    for i in range(N):
        out.write(struct.pack('<Q',len(header)+8*N+i*(8+4*N)))
    for i,row in enumerate(h):
        out.write(le(i)+le(4*N)+row.tobytes())

def png(name,data,depth,kind):
    def chunk(key,body):
        return struct.pack('>I',len(body))+key+body+struct.pack('>I',zlib.crc32(key+body))
    content = b''.join(b'\0'+row.tobytes() for row in data)
    (TEX/name).write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',data.shape[1],data.shape[0],depth,kind,0,0,0))
                           +chunk(b'IDAT',zlib.compress(content))+chunk(b'IEND',b''))
png('isla_heightmap_16bit.png',np.rint((h+20)*327.675).astype('>u2'),16,0)
slope = np.hypot(*np.gradient(h))
color = np.full((N,N,3),[86,97,72],dtype='f')
for mask,tint in [(smooth((4-h)/3),[167,154,126]),(smooth((slope-.24)*2),[113,110,101]),(roads,[58,60,59])]:
    color += (tint-color)*mask[:,:,None]
color += (fine*13+rock*1.3)[:,:,None]*(1-.8*roads[:,:,None])
png('grano.png',rng.integers(207,256,(128,128,1),dtype='u1').repeat(3,axis=2),8,2)
png('suelo.png',color.clip(0,255).astype('u1'),8,2)
zones = dict(centro_urbano=(470,126),barrio_viejo=(-637,576),zona_industrial=(-630,36),
             suburbios_sur=(-120,584),estacion_norte=(-150,-620),central_costera=(566,-415),
             delta=(140,700),cantera_oculta=(-371,-323),bombeo=(-394,-170))
meta = dict(min_height=float(h.min()),max_height=float(h.max()),size=N,
            zonas={k:[a,round(height(a,b),2),b] for k,(a,b) in zones.items()},puentes=bridges,ruta=route)
# Mallas por conjunto y material. Solo las estructuras portantes llevan -col.
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system = 'METRIC'
palette = ['625f55','807568','343b3c','473f37','704539','9d9583','253036','a39364','48352b','662e26','324336','475343']
materials=[]
for hexcolor in palette:
    mat=bpy.data.materials.new(hexcolor)
    mat.diffuse_color=tuple((int(hexcolor[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
    mat.roughness=.83
    materials.append(mat)
registrar(bpy,materials)
indices={m.name:i for i,m in enumerate(materials)}
# R reserva la calzada y arcenes. G acumula proyecciones de las estructuras.
mask = np.zeros((N,N,3), dtype='u1')
mask[:,:,0] = (roads > .01)*255
# Patios de maniobra continuos hasta los muelles. La explanada ya es horizontal.
def patio(x0,z0,x1,z1):
    area = np.s_[z0+1024:z1+1025,x0+1024:x1+1025]
    assert np.ptp(h[area])<.01
    mask[area][...,0] = 255

patio(-804,14,-760,64)
patio(-779,-22,-760,103)
patio(-800,103,-760,112)
for centro in [490,579,618]:
    patio(centro-15,513,centro+15,587)

mask[:,:,2] = np.rint(255*smooth((h-3)/4)*(1-smooth((z-430)/120))).astype('u1')
for a,d,b in bridges:
    mask[b+1013:b+1036,a+1021:d+1028,0] = 255
mask[1024-206:1024-144,1024-437:1024-352,1] = 255
parts={}
def mesh(key,verts,faces,m):
    vs,fs,ids=parts.setdefault(key,([],[],[]))
    off=len(vs)
    vs.extend(verts)
    fs.extend(tuple(off+k for k in face) for face in faces)
    ids.extend([m]*len(faces))

def cube(a,b,y,w,d,l,m=0,solid=True,angle=0):
    if isinstance(m,str): m=indices[m]
    co,si=math.cos(angle),math.sin(angle)
    verts=[(a+u*co-v*si,-b+v*co+u*si,y+t) for t in (0,l)
           for u,v in [(-w/2,-d/2),(w/2,-d/2),(w/2,d/2),(-w/2,d/2)]]
    if solid and m!=indices["Bordillo"]:
        xs,ys,_ = zip(*verts)
        mask[1024-int(max(ys))-4:1024-int(min(ys))+5,
             1024+int(min(xs))-4:1024+int(max(xs))+5,1] = 255
    mesh('Estructura-col' if solid else 'Detalles',verts,
         [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],m)

def export(name):
    for key,(vs,fs,ids) in parts.items():
        data=bpy.data.meshes.new(key)
        data.from_pydata(vs,[],fs)
        if name not in ('terreno_preview','torres_radio'):
            uv_metricas(data)
        for mat in materials:
            data.materials.append(mat)
        data.polygons.foreach_set('material_index',np.array(ids,dtype='i'))
        obj=bpy.data.objects.new(key,data)
        bpy.context.collection.objects.link(obj)
    bpy.ops.export_scene.gltf(filepath=str(MOD/(name+'.glb')),export_format='GLB',export_yup=True)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete()
    parts.clear()

def bloque(a,b,y,w,d,pisos,uso,estilo=0):
    vivienda=uso=='casa'
    industrial=uso=='nave'
    alto=CASA if vivienda else (NAVE if industrial else OFICINA)
    puerta=PUERTA if vivienda else (PORTON if industrial else DOBLE)
    pared=['Pared','Ladrillo','Pared','Ladrillo'][estilo%4]
    piso=y+.1
    cube(a,b,piso-CIMIENTO,w,d,CIMIENTO,'Alfeizar')
    # Núcleo cerrado detrás de los marcos. Los paños quedan en el plano exterior.
    cube(a,b,piso,w-2*MURO,d-2*MURO,alto*pisos,2)
    for k in range(pisos):
        base=piso+alto*k
        for lado in range(4):
            def panel(x,z,dy,an,f,h0,mat,col):
                if lado%2:
                    cube(a+(1 if lado==1 else -1)*(w/2+z),b+x,base+dy,f,an,h0,mat,False)
                else:
                    cube(a+x,b+(1 if lado==0 else -1)*(d/2+z),base+dy,an,f,h0,mat,False)
            # Acceso por ambas fachadas en oficinas. Costados sin puerta.
            acceso=k==0 and (lado==0 or (lado==2 and not vivienda))
            marco=puerta if acceso else (0,puerta[1])
            frente(panel,d-2*MURO if lado%2 else w,alto,marco,False,
                   'Chapa' if industrial else pared,k==0 and estilo==1 and lado==0)
        if not vivienda:
            cube(a,b,base+alto-.46,w+.56,d+.56,.44,'Marco',False)
    cima=piso+alto*pisos
    if vivienda:
        subida=H*(.43+.09*estilo)
        # Faldones inclinados con protección de aleros, sin hojas coplanares.
        for signo in [-1,1]:
            vs=[(a+dx,-b+signo*t,cima+subida*(1-t/(d/2))+dh)
                for dh in (0,.31) for t in (0,d/2+.72) for dx in (-w/2-.75,w/2+.75)]
            caras=[(0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)]
            mesh('Estructura-col',vs,caras if signo>0 else [f[::-1] for f in caras],indices['Pizarra' if estilo!=3 else 'Chapa'])
        vs=[(a+dx,-b+dz,cima+h0) for dx in [-w/2,w/2] for dz,h0 in [(-d/2,0),(d/2,0),(0,subida)]]
        mesh('Detalles',vs,[(2,1,0),(3,4,5)],indices[pared])
        cube(a-w*.29,b,cima,1.6,1.6,subida+1.65,'Ladrillo',False)
    else:
        cube(a,b,cima,w+.7,d+.7,.38,'Chapa' if industrial else 'Alfeizar')
        cube(a-w*.22,b,cima+.38,5,4,2.3,2)
        for j in range(5):
            cube(a-w*.22,b+2.08,cima+.67+j*.35,4,.16,.15,8,False)

def building(a,b,y,w,d,l):
    random.choice([0,1,3,5])
    uso='casa' if a==-150 else ('nave' if b<0 else 'oficina')
    bloque(a,b,y,w,d,1 if uso!='oficina' else max(1,round(l/OFICINA)),uso)

# El GLB normalizado se instancia con sus dimensiones de parcela en Godot.
modulos=[]
def modulo(nombre,a,b,y,w,d,l,giro=0,solido=True):
    modulos.append([nombre,a,b,y,w,d,l,giro,solido])
    if solido:
        rx=math.ceil((abs(math.cos(giro))*w+abs(math.sin(giro))*d)/2)+4
        rz=math.ceil((abs(math.cos(giro))*d+abs(math.sin(giro))*w)/2)+4
        mask[1024+round(b)-rz:1025+round(b)+rz,1024+round(a)-rx:1025+round(a)+rx,1]=255

def house(a,b,y):
    giro = random.choice([0,0,1,2,3])*math.pi/2
    w = random.choice([14,16,17])
    d = random.choice([12,14,15])
    l = random.choice([7,8,9])
    variante = random.choice(['casa_a','casa_b','casa_c','casa_d'])
    extra = random.choice([0,.3,.6,.9,1.2,1.5])
    bloque(a,b,y,w,d,1,'casa',ord(variante[-1])-97)

def manzana(a,b,w,d,l):
    random.choice([0,1,3,5])
    bloque(a,b,6,w,d,max(1,round(l/OFICINA)),'oficina',(a+b)%4)

def plaza(a,b,y):
    cube(a,b,y-.7,32,23,.81,0)
    for lado in [-1,1]:
        cube(a+lado*11,b,y+.11,3.5,16,.88,3)
        cube(a+lado*11,b,y+.99,3,15,.48,10,False)
        for j in [-6,5]:
            cube(a+lado*7,b+j,y+.11,1.7,4,1,8)

def ruina(a,b,y):
    cube(a,b,y-1,26,22,1.5,0)
    for i in range(4):
        for j in [-9,9]:
            cube(a-10+i*6,b+j,y+.5,1,1,random.uniform(5,10),0)
    cube(a-11,b,y+.5,1,19,7,3)
    for i in range(14):
        cube(a+random.uniform(-9,9),b+random.uniform(-8,8),y+.45,
             random.uniform(2,5),random.uniform(1,4),random.uniform(.6,3),random.choice([0,1,3]),True,i)

for a in [-145,-75,435,505,575]:
    for b in [-9,81,171,261,351]:
        if a==435 and b==171:
            building(a,b,6,46,32,19)
            building(a+12,b-19,6,18,17,31)
            cube(a-13,b+16.3,16,8,.6,2,9,False)
            cube(a-13,b+16.3,13,2,.6,8,9,False)
            for i in range(13):
                cube(a+random.uniform(-20,20),b+random.uniform(18,29),6,4,3,random.uniform(.6,3),0,True,i)
        else:
            for dz in [-18,18]:
                u,v = a+random.randint(-4,4), b+dz+random.randint(-2,2)
                tipo = random.random()
                if tipo<.15:
                    plaza(u,v,6)
                elif tipo<.26:
                    ruina(u,v,6)
                else:
                    w,d = random.randint(22,37),random.randint(18,27)
                    if random.random()<.35:
                        w,d = d,min(w,27)
                    manzana(u,v,w,d,random.randint(26,108) if a>0 else random.randint(12,42))
    if a in (435,505):
        export('manzanas_'+str(a))
for b in [-9,81,171,261]:
    for a in [656,706,739]:
        for offset in [-18,18]:
            if random.random()<.78:
                house(a+random.randint(-1,1),b+offset+random.randint(-4,4),6)
for a in [490,579,618]:
    bloque(a,492,5,29,42,1,'nave')

    for i in [-1,1]:
        x0=a+8*i
        tono=['Oxidado','Marino','Militar'][(a+i)%3]
        cube(x0,546,5,6,14,6.4,tono)
        for lado in [-1,1]:
            for dx in [-1.47,1.47]:
                cube(x0+dx,546+lado*7.08,5.12,2.88,.16,6.16,tono,False)
                for u in [-.89,.89]:
                    cube(x0+dx+u,546+lado*7.22,5.23,.12,.13,5.98,2,False)
                    cube(x0+dx+u-.23,546+lado*7.33,7,.56,.11,.14,8,False)
    for i in range(6):
        cube(a-12+i*4,580,5,.17,10,.04,7,False)
export('centro_urbano')
for a in range(-667,-277,60):
    for b in range(366,696,60):
        if abs(a+607)+abs(b-606)<110:
            continue
        for da in [-13,13]:
            base = b+random.randint(-8,8)
            if (a,b) in [(-667,546),(-547,546),(-607,486)]:
                random.choice([0,1,3,5])
                mask[b+1024-14:b+1024+17,a+da+1024-12:a+da+1024+13,1]=255
            else:
                if random.random()<.83:
                    house(a+da,base,6)
random.choice([0,1,3,5])
mask[1024+591:1024+637,1024-622:1024-591,1]=255
for a in range(-697,-277,60):
    for b in range(336,696,60):
        for lado in [-1,1]:
            offset=lado*(6+ACERA/2)
            cube(a+30,b+offset,5.7,48,ACERA,.30+BORDILLO,'Bordillo')
            cube(a+offset,b+30,5.7,ACERA,48-2*ACERA,.30+BORDILLO,'Bordillo')
export('barrio_viejo')
for a in [-735,-680,-574,-520]:
    for b in [-48,104]:
        bloque(a,b,6,39,73,1,'nave')
for a in [-598,-530]:
    cube(a,8,6,2,41,5,2)
cube(-564,-12,6,70,2,5,2)
random.choice([0,1,3,5])
mask[1024-10:1024+29,1024-588:1024-540,1]=255
for a in [-755,-721,-688]:
    cube(a,-85,6,6,6,47,4)
    cube(a,-85,49,6.2,6.2,2,5,False)
# Terminal de mercancías. Portones, muelles de carga, pilas y topes.
for b in [-5,83]:
    bloque(-792,b,6,26,35,1,'nave')
    cube(-775,b,5.75,8,35,1.34,0)
    for k in [-11,0,11]:

        cube(-774,b+k,7.09,7,5,3.8,9 if k else 8)
    for k in range(7):
        cube(-787+4*k,b+23,6,.22,9,.056,7,False)
# Vías de carga a ras del pavimento. El pasillo de Z=36 queda libre.
for a in [-765,-757]:
    for b in range(-14,107,12):
        modulo('via',a,b,6.015,3.7,12,.19,0,False)
    for b in [-10,2,76,88]:
        modulo('cisterna',a,b,6.19,4.8,10.6,5.8)
    cube(a,112,6,4,.72,1.4,8)
modulo('deposito',-536,-104,6,12,12,31)
cube(-625,120,6,3.5,.5,1.12,8)
# Ramal de carga con traviesas y dos carriles hasta bombeo.
for a,b,c,d in [(-625,120,-625,-91),(-625,-91,-495,-166),(-495,-166,-356,-166)]:
    length=math.hypot(c-a,d-b)
    theta=math.atan2(b-d,c-a)
    for t in np.linspace(0,1,int(length)+2):
        u,v = round(a+t*(c-a))+1024,round(b+t*(d-b))+1024
        mask[v-5:v+6,u-5:u+6,0] = 255
    for offset in [-1,1]:
        cube((a+c)/2-offset*math.sin(theta),(b+d)/2-offset*math.cos(theta),6.08,length,.14,.15,2,False,theta)
    for t in np.arange(0,1,2/length):
        cube(a+t*(c-a),b+t*(d-b),6,.34,3,.09,8,False,theta)
export('zona_industrial')
for a,b in [(-140,566),(-105,605),(-92,563),(-135,610)]:
    house(a,b,4)
export('suburbios_sur')
def barra(p,q,r,m=2,solid=False,n=6):
    """Perfil tubular entre centros, en orden X,Z,altura."""
    from mathutils import Vector
    a,b = [Vector((u,-v,w)) for u,v,w in (p,q)]
    rot = (b-a).to_track_quat('Z','Y')
    vs = [c+rot@Vector((r*math.cos(j*math.tau/n),r*math.sin(j*math.tau/n),0))
          for c in (a,b) for j in range(n)]
    fs = [(j,(j+1)%n,n+(j+1)%n,n+j) for j in range(n)]
    mesh('Estructura-col' if solid else 'Detalles',vs,fs+[tuple(reversed(range(n))),tuple(range(n,2*n))],m)

def mast(a,b,y,l):
    # Escalera interior, plataforma intermedia y antena auxiliar.
    for lado in [-1,1]:
        barra((a+lado*.59,b,y),(a+lado*.59,b,y+l),.092,2)
    for nivel in range(1,l):
        barra((a-.59,b,y+nivel),(a+.59,b,y+nivel),.065,8)
    cube(a,b,y+l/2,4.8,4.8,.28,2,False)
    modulo('poste',a,b,y+l+.2,2.7,1.4,9,0,False)
    def aro(k):
        r = 3.66-2.65*k/l
        return [(a+i*r,b+j*r,y+k) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    for x0,z0,_ in aro(0):
        cube(x0,z0,y,1.34,1.34,.47,2)
    for k in range(0,l,6):
        lo,hi = aro(k),aro(k+6)
        for j in range(4):
            barra(lo[j],hi[j],.225,9 if (k//12)%2 else 5,k==0)
            barra(hi[j-1],hi[j],.14)
            barra(lo[j-1],hi[j],.096,8)
            barra(lo[j],hi[j-1],.096,8)
    cube(a,b,y+l-.17,5.2,5.2,.38,2)
    for i in (-1,1):
        for k in [-2.4,0,2.4]:
            cube(a+k,b+2.4*i,y+l+.21,.1,.1,1.25,2,False)
            if not k:
                cube(a+2.4*i,b,y+l+.21,.1,.1,1.25,2,False)
        for h0 in [.8,1.41]:
            cube(a,b+2.4*i,y+l+h0,4.9,.11,.1,8,False)
            cube(a+2.4*i,b,y+l+h0,.11,4.9,.1,8,False)
        barra((a+i*2.3,b,y+l+.18),(a,b,y+l+4),.12)
        barra((a,b,y+l+5),(a+i*1.7,b,y+l+5),.11)
        cube(a+i*1.7,b,y+l+3.5,.48,.75,3.1,5,False)
    cube(a,b,y+l+.2,1.4,1.4,.83,8,False)
    barra((a,b,y+l),(a,b,y+l+9),.31,9)
    barra((a,b,y+l+8.9),(a,b,y+l+14),.14,5)
    cube(a,b,y+l+13.9,.43,.43,.55,9,False)

def claro(a,b):
    # Toda la zapata y otros 5 metros libres de calzada y estructuras.
    candidatos = []
    for i in range(a-85,a+86,3):
        for j in range(b-85,b+86,3):
            zona = np.s_[j+1013:j+1036,i+1013:i+1036]
            if mask[zona][:,:,:2].any() or h[zona].min()<5:
                continue
            candidatos.append((np.ptp(h[zona])+.018*math.hypot(i-a,j-b)-.018*height(i,j),i,j))
    _,i,j = min(candidatos)
    suelo = h[j+1018:j+1031,i+1018:i+1031]
    return i,j,float(suelo.min())-1,float(suelo.max())+.56

building(-150,-631,179,18,9,7)
# El acceso llega por el este. La torre queda al suroeste del refugio.
assert not mask[408:421,841:854,0].any()
cube(-177,-610,175,11,11,5,0)
mast(-177,-610,180,60)
# Complejo de refrigeración de la costa noreste.
for a in [515,562,609]:
    building(a,-445,9,33,42,17)
for a in [533,603]:
    for i in range(12):
        w=20+.21*(i-8)**2
        cube(a,-383,9+i*4,w,w,4,5)
# Los árboles se distribuyen por sectores en Godot, sin geometría duplicada.
export('estacion_norte')
meta['torres'] = [[-177,180,-610,60]]
for a,b in [(-703,681),(690,344),(-538,-625),(694,-486)]:
    a,b,base,y=claro(a,b)
    cube(a,b,base,12,12,y-base,0)
    mast(a,b,y,72)
    meta['torres'].append([a,y,b,72])
(DATA/'isla_meta.json').write_text(json.dumps(meta,indent=2)+'\n')
# Mantener el GLB aprobado si ya está instalado.
if not (MOD/'torres_radio.glb').exists():
    export('torres_radio')
else:
    parts.clear()
for a,d,b in bridges:
    # Tablero a ras de las dos plataformas, sin solapamiento de superficies.
    center=(a+d)/2
    cube(center,b,4.79,d-a,16,1.22,0)
    for side in [-7.7,7.7]:
        cube(center,b+side,6,.99*(d-a),.6,1.3,2)
    for i in range(a+24,d,36):
        cube(i,b,-22,4,13,27,0)
    # La señalización la pinta el shader del tablero.
for a,d,b in bridges:
    for lado in [-1,1]:
        for x0 in range(a+4,d-4,8):
            cube(x0,b+lado*7.31,6.01,.2,.21,BARANDA,2,False)
        cube((a+d)/2,b+lado*7.31,6.01+BARANDA-.32,d-a-7,.19,.32,8,False)
# Perfil de protección en el lado expuesto de las horquillas.
for k,((a,b,y),(u,v,y2)) in enumerate(zip(route,route[1:])):
    if y<45 or y>170:
        continue
    dx,dz=u-a,v-b
    largo=math.hypot(dx,dz)
    for lado in [-1,1]:
        nx,nz=-lado*dz/largo,lado*dx/largo
        if height((a+u)/2+nx*22,(b+v)/2+nz*22)>(y+y2)/2-2:
            continue
        p=(a+nx*7.48,b+nz*7.48,y)
        q=(u+nx*7.48,v+nz*7.48,y2)
        for t in np.arange(0,1,1/math.ceil(largo/6)):
            cube(p[0]+dx*t,p[1]+dz*t,y+(y2-y)*t-.55,.32,.32,BARANDA+.55,2)
        for nivel in [BARANDA-.17,BARANDA*.55]:
            barra((*p[:2],y+nivel),(*q[:2],y2+nivel),.17,2,True)
export('puentes_carreteras')
# Galería de 46 m. La vía entra desde el oeste y termina ante la compuerta.
for lado in [-1,1]:
    b = -166+lado*6
    cube(-376,b,5,46,2.4,11,2)
    cube(-399,b,5,3.5,3.8,12,0)
    cube(-401,b,5,1,1.2,11,8)
    for i in range(5):
        cube(-403-2*i,b+lado*(1+i*.82),5,2.2,3.8,11-1.68*i,0)
        cube(-403-2*i,b+lado*(1+i*.82),16-1.68*i,2.27,4,.26,2,False)
    for j in range(9):
        cube(-398+5*j,b-lado*1.25,6,.46,.52,9.4,8,False)
    barra((-401,b-lado*1.66,13.5),(-354,b-lado*1.66,13.5),.35,9)
    for j in range(8):
        u,w = -411+j*.81,b+lado*(6+j*.43)
        cube(u,w,5.84,.7+j*.07,1,.56+.19*(j%4),3,True,j)
        for dx in (-.5,.3,.8):
            barra((u,w,6.1),(u+dx,w+.42,7.4+dx),.09,10)
cube(-376,-166,15,46,14.4,2,2)
cube(-400,-166,15.2,3.2,16,2.3,0)
cube(-401.68,-166,15.18,.41,16,.49,8,False)
cube(-401.72,-166,16,.36,7,1.18,2,False)
for j in range(8):
    barra((-402,-169+j*.8,16.12),(-402,-168.52+j*.8,17.05),.16,7)
for j in range(9):
    cube(-398+5*j,-166,14.6,.5,10,.49,8,False)
cube(-353,-166,6,1,10,9,6)
for i in range(12):
    cube(-353.6,-166,6.4+.7*i,.35,10,.18,2,False)
# Sala de bombas. Ventanas retranqueadas dentro de marcos de acero.
cube(-402,-188,5,29,12,10,3)
cube(-402,-188,14.98,30,13,.62,2)
cube(-402,-188,5,29.6,12.6,2,0)
for a in [-414,-409,-404,-399,-394,-389]:
    cube(a,-181.8,10,3.67,.47,3.15,6,False)
    for dx in [-1.86,0,1.86]:
        cube(a+dx,-181.48,9.91,.24,.36,3.5,2,False)
    for y in [9.82,13.21]:
        cube(a,-181.53,y,4,.68,.25,0,False)

cube(-416.76,-188,6,.64,5.4,6.4,8)
for j in range(8):
    cube(-417.14,-188,6.33+j*.73,.22,5.54,.15,2,False)
for a in [-415,-389]:
    barra((a,-181.41,6),(a,-181.41,15.2),.21,8)
barra((-416,-181.45,15.13),(-388,-181.45,15.13),.25,8)
for a in [-408,-399]:
    modulo('silo',a,-188,15.6,7,7,5)
    modulo('tubo',a,-201,7.15,16,1.7,1.7,math.pi/2,False)
    for b in [-196,-202,-208]:
        cube(a,b,height(a,b)-1,2.2,.52,8-height(a,b),0)
        barra((a,b-.15,8),(a,b+.15,8),1,2)
    barra((a,-209,8),(a,-209,height(a,-209)-1),.85,8)
modulo('union',-400,-166,17.5,2.6,7,1.7,math.pi/2,False)
modulo('chimenea',-391,-188,15.6,3,3,9)
modulo('tubo',-401,-166,17.5,13,1,1,math.pi/2,False)
export('cantera_oculta')
axis=list(range(0,N,8))+[N-1]
n=len(axis)
mesh('Respaldo-col',[(a-1024,1024-b,float(h[b,a])) for b in axis for a in axis],
     [(k,k+n,k+n+1,k+1) for k in range(n*(n-1)) if k%n<n-1],10)
export('terreno_preview')

# Interiores abiertos conservan sus muros, suelo y rampa originales.
modulo('mesa',-601,609.5,6.12,*cotas_prop('mesa'))
modulo('estante',-612,598.2,6.12,5,1.6,5.5)
modulo('cama',-601,601,6.12,*cotas_prop('cama'))
modulo('tablones',-613,609.4,6.12,5,2,.9)
for lado in (-1,1):
    modulo('banco',-564+lado*13,1,6.6,*cotas_prop('banco'))
    modulo('estante',-564+lado*13,-4.9,6.6,8,2,6.8)
    modulo('tubo',-564+lado*12,18.94,16.25,11,1,1,0,False)
modulo('silo',-591,5,6,8,9,10)

(ROOT/'recursos/modulos_isla.json').write_text(json.dumps(modulos,indent=1)+'\n')
png('mapa_mascaras.png',mask,8,2)

(ROOT/'recursos/escala_isla.json').write_text(json.dumps(dict(altura=H,auto=AUTO,bordillo=BORDILLO,
    puerta=PUERTA,doble=DOBLE,porton=PORTON,ventana=VENTANA,antepecho=ANTEPECHO),indent=2)+'\n')
