"""Desde la raíz: blender --background --python tools/blender/generar_isla.py.
Coordenadas de diseño X este, Z sur, altura Y. Blender usa (X,-Z,Y).
"""
from pathlib import Path
import json, math, struct, zlib, random
import bpy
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
r = np.hypot((x+371)*.86,z+323)+rock*.6
pit = np.maximum(-20,-10+np.floor(r/23)*4)
h = h+(pit-h)*smooth((161-r)/38)

def pad(a,b,w,d,y):
    global h
    k = smooth((26-np.maximum(abs(x-a)-w,abs(z-b)-d))/26)
    h += (y-h)*k

for p in [(-487,516,242,196,6),(-630,27,152,152,6),(-90,180,115,242,6),
          (505,123,133,305,6),(566,-415,96,84,9),(-395,-175,67,26,6),
          (-150,-620,16,17,180),(-120,584,46,39,4),(719,112,68,187,6),(554,528,96,68,5)]:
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
road(route,14)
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
(DATA/'isla_meta.json').write_text(json.dumps(meta,indent=2)+'\n')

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
# R reserva la calzada y arcenes. G acumula proyecciones de las estructuras.
mask = np.zeros((N,N,3), dtype='u1')
mask[:,:,0] = (roads > .01)*255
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
    co,si=math.cos(angle),math.sin(angle)
    verts=[(a+u*co-v*si,-b+v*co+u*si,y+t) for t in (0,l)
           for u,v in [(-w/2,-d/2),(w/2,-d/2),(w/2,d/2),(-w/2,d/2)]]
    if solid:
        xs,ys,_ = zip(*verts)
        mask[1024-int(max(ys))-4:1024-int(min(ys))+5,
             1024+int(min(xs))-4:1024+int(max(xs))+5,1] = 255
    mesh('Estructura-col' if solid else 'Detalles',verts,
         [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],m)

def export(name):
    for key,(vs,fs,ids) in parts.items():
        data=bpy.data.meshes.new(key)
        data.from_pydata(vs,[],fs)
        for mat in materials:
            data.materials.append(mat)
        data.polygons.foreach_set('material_index',np.array(ids,dtype='i'))
        obj=bpy.data.objects.new(key,data)
        bpy.context.collection.objects.link(obj)
    bpy.ops.export_scene.gltf(filepath=str(MOD/(name+'.glb')),export_format='GLB',export_yup=True)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete()
    parts.clear()

def building(a,b,y,w,d,l):
    cube(a,b,y-1,w,d,l+1,random.choice([0,1,3,5]))
    cube(a,b,y+l,w+.6,d+.6,.6,2)
    cube(a+2,b,y+l+.6,w*.36,d*.45,2,3)
    for j in range(2,l-1,5):
        for side in [-1,1]:
            cube(a,b+side*d/2,y+j,w*.83,.13,1.7,6,False)
            cube(a+side*w/2,b,y+j,.13,d*.8,1.7,6,False)
    cube(a,b+d/2,y,3,.3,3,8,False)
    # Molduras salientes, paños oscuros retranqueados y balcones rotos.
    if a>0 or -210<a<0:
        for sign in (-1,1):
            for j in range(2,l-1,5):
                for u in [-.41,-.2,0,.2,.41]:
                    cube(a+w*u,b+sign*(d/2+.16),y+j-.17,.32,.41,2.14,3,False)
                cube(a,b+sign*(d/2+.17),y+j-.3,w*.87,.63,.28,0,False)
                if j%15==7:
                    cube(a-2,b+sign*(d/2+1),y+j-.43,w*.39,2.2,.29,0)
                    cube(a-2,b+sign*(d/2+2),y+j+.73,w*.39,.13,.14,2,False)
                    for n in [-1,0,1]:
                        cube(a-2+n*w*.18,b+sign*(d/2+2),y+j-.3,.14,.14,1.12,2,False)
        cube(a,b,y+l-.58,w+1,d+1,.4,3,False)
        cube(a-w*.29,b+d*.24,y+l+.6,3.6,2,2,0)
        for k in range(5):
            cube(a-w*.29,b+d*.24+1.02,y+l+.9+k*.27,3.3,.12,.13,2,False)

def house(a,b,y):
    building(a,b,y,16,14,8)
    cube(a,b+7.14,y,3.1,.3,5.6,8,False)
    cube(a,b+8.5,y+5.9,7,3.6,.33,3)
    for side in [-1,1]:
        cube(a+side*3,b+10,y,.26,.26,6,2)
        cube(a+side*5,b+7.2,y+3.6,3,.2,2.8,6,False)
    cube(a+8.7,b-2,y,1.35,12,1.35,10)
    for k in range(4):
        cube(a,b,y+8.6+k*.6,18,16-k*4,.61,4)
    cube(a-6,b-3,y+8,1,1,5,3)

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
                building(a,b+dz,6,random.randint(21,38),26,random.randint(35,108) if a>0 else random.randint(12,42))
for b in [-9,81,171,261]:
    for a in [667,705,742]:
        for offset in [-18,18]:
            house(a,b+offset,6)
for a in [490,579,618]:
    building(a,492,5,29,42,10)
    cube(a,654,-20,16,190,25,0)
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
                house(a+da,base,6)
random.choice([0,1,3,5])
mask[1024+591:1024+637,1024-622:1024-591,1]=255
export('barrio_viejo')
for a in [-735,-680,-574,-520]:
    for b in [-48,104]:
        building(a,b,6,39,73,12)
        for j in [-23,0,23]:
            cube(a+19.5,b+j,6,.2,12,8,2,False)
for a in [-598,-530]:
    cube(a,8,6,2,41,5,2)
cube(-564,-12,6,70,2,5,2)
random.choice([0,1,3,5])
mask[1024-10:1024+29,1024-588:1024-540,1]=255
for a in [-755,-721,-688]:
    cube(a,-85,6,6,6,47,4)
    cube(a,-85,49,6.2,6.2,2,5,False)
for b in [0,52,104]:
    cube(-872,b,-16,200,13,22,0)
# Ramal de carga con traviesas y dos carriles hasta bombeo.
for a,b,c,d in [(-625,120,-625,-91),(-625,-91,-495,-166),(-495,-166,-394,-166)]:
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
def mast(a,b,y,l):
    for i in [-2,2]:
        for j in [-2,2]:
            cube(a+i,b+j,y,.55,.55,l,4)
    for k in range(0,l,6):
        cube(a,b,y+k,5,5,.42,5 if k%12 else 9)
    cube(a,b,y+l,.65,.65,12,9)
building(-150,-631,179,18,9,7)
mast(-156,-615,180,60)
# Complejo de refrigeración de la costa noreste.
for a in [515,562,609]:
    building(a,-445,9,33,42,17)
for a in [533,603]:
    for i in range(12):
        w=20+.21*(i-8)**2
        cube(a,-383,9+i*4,w,w,4,5)
# Los árboles se distribuyen por sectores en Godot, sin geometría duplicada.
export('estacion_norte')
for a,b in [(-703,681),(690,344),(-538,-625),(694,-486)]:
    y=height(a,b)
    cube(a,b,y-10,12,12,11,0)
    mast(a,b,y+1,72)
export('torres_radio')
for a,d,b in bridges:
    # Tablero a ras de las dos plataformas, sin solapamiento de superficies.
    center=(a+d)/2
    cube(center,b,4.79,d-a,16,1.22,0)
    for side in [-7.7,7.7]:
        cube(center,b+side,6,.99*(d-a),.6,1.3,2)
    for i in range(a+24,d,36):
        cube(i,b,-22,4,13,27,0)
    for i in range(a+5,d,10):
        cube(i,b,6.025,5,.21,.02,7,False)
export('puentes_carreteras')
for b in [-172,-160]:
    cube(-383,b,6,32,4,9,0)
cube(-383,-166,15,32,16,3,0)
cube(-367,-166,6,1,9,9,6)
building(-402,-188,6,29,11,7)
for i in range(3):
    cube(-402+5*i,-199,5,3,14,3,2)
export('cantera_oculta')
axis=list(range(0,N,8))+[N-1]
n=len(axis)
mesh('Respaldo-col',[(a-1024,1024-b,float(h[b,a])) for b in axis for a in axis],
     [(k,k+n,k+n+1,k+1) for k in range(n*(n-1)) if k%n<n-1],10)
export('terreno_preview')

png('mapa_mascaras.png',mask,8,2)
