"""Blender -b -P tools/blender/preparar_cc0.py -- /carpeta/de/paquetes
Consultar docs/creditos_assets.md. Solo se exporta la geometría elegida.
"""
import sys
from pathlib import Path
import bpy
import numpy as np
from mathutils import Vector
sys.path.insert(0,str(Path(__file__).parent))
from escala_jugador import cotas_prop

fuentes = Path(sys.argv[-1]).resolve()
raiz = Path(__file__).resolve().parents[2]/'modelos/mundo'
arquitectura = {
    'city-kit-commercial': dict(centro_a='building-skyscraper-a', centro_b='building-skyscraper-b',
                                centro_c='building-skyscraper-d', oficinas='building-f'),
    'city-kit-suburban': dict(casa_a='building-type-b',casa_b='building-type-j',
                              casa_c='building-type-q',casa_d='building-type-e'),
    'city-kit-industrial': dict(nave='building-b', galpon='building-i', silo='detail-tank-large',
                                deposito='water-tower', chimenea='chimney-basic'),
    'train-kit': dict(via='railroad-straight', cisterna='train-carriage-tank-large'),
    'modular-low-poly-pipes': dict(tubo='Pipe2-1',union='Pipe3-2'),
}
props = {
    'car-kit':dict(sedan='sedan',camioneta='truck',furgon='van',restos='debris-bumper'),
    'city-kit-industrial':dict(contenedor='shipping-container-b'),
    'city-kit-roads':dict(farola='light-curved',baliza='construction-barrier',poste='electricity-pole'),
    'nature-kit':dict(piedra_a='rock_largeA',piedra_b='rock_largeC',piedra_c='rock_largeF'),
    'survival-kit':dict(tronco='tree-log',barril='barrel',valla='fence',banco='workbench',
                        tablones='resource-planks'),
    'furniture-kit':dict(mesa='table',estante='bookcaseOpen',cama='bedSingle'),
}

def preparar(kit,nombre,original,carpeta):
    carpeta.mkdir(exist_ok=True)
    ruta=fuentes/(kit+'-kit')
    ext='.obj' if kit in ['modular-low-poly-pipes','furniture-kit'] else '.glb'
    archivo=next(ruta.rglob(original+ext))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if kit=='modular-low-poly-pipes':
        # Las rutas absolutas de las imágenes del MTL del autor no son portables.
        # Estas tuberías reciben la chapa local. Importar solo la geometría.
        from tempfile import TemporaryDirectory
        with TemporaryDirectory() as temp:
            obj=Path(temp)/archivo.name
            obj.write_bytes(b''.join(linea for linea in archivo.read_bytes().splitlines(True)
                                     if not linea.lstrip().startswith((b'mtllib ',b'usemtl '))))
            bpy.ops.wm.obj_import(filepath=str(obj))
    elif ext=='.obj':
        bpy.ops.wm.obj_import(filepath=str(archivo))
    else:
        bpy.ops.import_scene.gltf(filepath=str(archivo))
    # Una superficie por GLB. Transferir la paleta del atlas a colores de
    # vértice antes de eliminar las texturas y normalizar las dimensiones.
    atlas=None
    for img in bpy.data.images:
        w,h=img.size
        if w*h:
            assert max(w,h)<=2048
            atlas=np.empty(w*h*4,dtype='f')
            img.pixels.foreach_get(atlas)
            atlas=atlas.reshape(h,w,4)
            break
    verts,caras,colores=[],[],[]
    for obj in bpy.context.scene.objects:
        if obj.type!='MESH':
            continue
        m=obj.data
        off=len(verts)
        verts.extend(obj.matrix_world@v.co for v in m.vertices)
        for f in m.polygons:
            caras.append(tuple(off+i for i in f.vertices))
            if atlas is not None and m.uv_layers.active:
                u,v=m.uv_layers.active.data[f.loop_start].uv
                rgb=atlas[int(v*h)%h,int(u*w)%w,:3]
            elif kit=='modular-low-poly-pipes':
                rgb=np.array([.31,.14,.08])
            elif m.materials and m.materials[f.material_index]:
                rgb=np.array(m.materials[f.material_index].diffuse_color[:3])
            else:
                rgb=np.array([.27,.25,.21])
            valor=np.mean(rgb)
            tono=(rgb*.34+.66*valor)*[.35,.37,.38]+.009
            if nombre in ('camioneta','sedan','furgon','contenedor','cisterna','tubo','union','barril') and valor>.15:
                tono=tono*.51+[.093,.034,.013]
            if nombre in ('sedan','camioneta','furgon'):
                # Índices del atlas de Car Kit. No teñir ruedas, cristales y ópticas
                # con el pigmento oxidado de la carrocería. UV vertical de Blender.
                u,v=m.uv_layers.active.data[f.loop_start].uv
                columna,fila=int(u*8),int((1-v)*4)
                if obj.name.lower().startswith('wheel') or (fila==2 and columna==2):
                    tono=[.014,.015,.014]
                elif fila==3:
                    tono={0:[.014,.036,.068],1:[.36,.245,.121],2:[.21,.023,.017]}[columna]
                elif fila==2:
                    tono=[.066,.062,.057] if columna==3 else [.2,.195,.176]
                else:
                    tono={'sedan':[.21,.079,.052],'camioneta':[.061,.103,.083],
                          'furgon':[.09,.118,.122]}[nombre]
            if nombre.startswith('piedra'):
                tono=np.array([.053,.062,.057])+valor*.09
            colores.extend([(*tono,1.)]*len(f.vertices))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    v=np.array(verts)
    v=(v-v.min(0))/np.ptp(v,axis=0)-[.5,.5,0]
    if nombre=='valla':
        v[:,2]*=1-.58*np.maximum(0,v[:,0]+.19)
    medidas=cotas_prop(nombre)
    if medidas:
        # El GLB unitario se escala en el nodo. Verificar las dimensiones finales.
        assert np.allclose(np.ptp(v*medidas,axis=0),medidas)
    m=bpy.data.meshes.new(nombre)
    m.from_pydata(v.tolist(),[],caras)
    color=m.color_attributes.new(name='COLOR_0',type='FLOAT_COLOR',domain='CORNER')
    color.data.foreach_set('color',np.asarray(colores,dtype='f').ravel())
    obj=bpy.data.objects.new(nombre,m)
    bpy.context.collection.objects.link(obj)
    mat=bpy.data.materials.new('Patina')
    mat.roughness=.9
    m.materials.append(mat)
    bpy.ops.export_scene.gltf(filepath=str(carpeta/(nombre+'.glb')),export_format='GLB',
        export_vertex_color='ACTIVE',export_animations=False)
    print("HECHO",nombre,len(m.loop_triangles),flush=True)

for destino,origenes in [('arquitectura',arquitectura),('props',props)]:
    for kit,piezas in origenes.items():
        for nombre,original in piezas.items():
            preparar(kit,nombre,original,raiz/destino)
