"""python3 tools/blender/preparar_vehiculos.py CARPETA. Preserva primitivas, atlas y UV originales."""
from pathlib import Path
import io,json,struct,sys
import numpy as np
from PIL import Image,ImageEnhance
from escala_jugador import H
destino=Path(__file__).resolve().parents[2]/'modelos/mundo/props/vehiculos'
destino.mkdir(exist_ok=True,parents=True)
def relleno(b,c=b'\0'):
    return b+c*(-len(b)%4)

for nombre in ['carro_danado','compacto_desguazado','auto_azul_abandonado','carrojodido']:
    b=next(Path(sys.argv[1]).rglob(nombre+'.glb')).read_bytes()
    n=struct.unpack_from('<I',b,12)[0]
    g=json.loads(b[20:20+n])
    assert len(g['nodes'])==9 and all(i['name'].endswith('-colonly') for i in g['nodes'][6:8])
    # Sustituir los colonly originales por una envolvente simple en Godot.
    g['meshes']=g['meshes'][:6]
    g['nodes']=g['nodes'][:6]+[dict(children=list(range(6)),name=nombre)]
    g['scenes'][0]['nodes']=[6]
    datos=[]
    for v in g['bufferViews']:
        i=28+n+v.get('byteOffset',0)
        datos.append(bytearray(b[i:i+v['byteLength']]))
    def arreglo(k):
        a=g['accessors'][k]
        assert a['componentType']==5126 and a['type']=='VEC3'
        return np.frombuffer(datos[a['bufferView']],'<f4',count=a['count']*3,offset=a.get('byteOffset',0)).reshape(-1,3)
    attrs=[p['attributes'] for m in g['meshes'] for p in m['primitives']]
    indices=set(v['POSITION'] for v in attrs)
    pos=np.concatenate([arreglo(i) for i in indices])
    tam=np.array([H,.8*H,2.5*H]) if nombre!='carro_danado' else H*np.array([1.08,.98,2.65])
    escala=tam/np.ptp(pos,axis=0)
    origen=(pos.min(0)+pos.max(0))*.5
    origen[1]=pos[:,1].min()
    for i in indices:
        a=arreglo(i)
        a[:]=(a-origen)*escala
        g['accessors'][i].update(min=a.min(0).tolist(),max=a.max(0).tolist())
    for k in set(v['NORMAL'] for v in attrs):
        a=arreglo(k)
        a[:]/=escala
        a[:]/=np.maximum(1e-7,np.linalg.norm(a,axis=1)[:,None])
    for m in g['materials']:
        p=m['pbrMetallicRoughness']
        if m['name'].startswith(('Vidrio','Cristal')):
            p.pop('metallicRoughnessTexture',None)
            p.update(roughnessFactor=.2,metallicFactor=.15,baseColorFactor=[.35,.44,.52,1])
        if 'Caucho' in m['name']:
            p.update(metallicFactor=0,baseColorFactor=[.52,.52,.52,1])
    for im in g['images']:
        i=im['bufferView']
        img=Image.open(io.BytesIO(datos[i])).convert('RGB')
        assert max(img.size)<=1024
        out=io.BytesIO()
        if im['name'].endswith('_base'):
            ImageEnhance.Color(img).enhance(.74).save(out,'JPEG',quality=88,optimize=True)
            im['mimeType']='image/jpeg'
        else:
            img.resize((512,512),Image.Resampling.LANCZOS).save(out,'PNG')
        datos[i]=out.getvalue()
    binario=bytearray()
    for d,v in zip(datos,g['bufferViews']):
        v.update(byteOffset=len(binario),byteLength=len(d))
        binario.extend(relleno(d))
    g['buffers'][0]['byteLength']=len(binario)
    js=relleno(json.dumps(g,separators=(',',':')).encode(),b' ')
    total=28+len(js)+len(binario)
    assert total<8000000
    (destino/(nombre+'.glb')).write_bytes(struct.pack('<4sIII4s',b'glTF',2,total,len(js),b'JSON')+js+struct.pack('<I4s',len(binario),b'BIN\0')+binario)
    print(nombre,total,tam)
