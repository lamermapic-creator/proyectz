"""Blender 4.3 -b -P tools/blender/extraer_arboleda.py -- /ruta/a/paquetes
Fuentes, atribución y nombres de descarga en docs/ARBOLEDA.md.
"""
from pathlib import Path
import sys
from collections import Counter
import bpy
import bmesh
from mathutils import Matrix, Vector

src = Path(sys.argv[sys.argv.index('--') + 1]).resolve()
dest = Path(__file__).resolve().parents[2] / 'modelos/mundo/vegetacion'


def importar(numero, nombres):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(src / (numero + '.glb')))
    piezas = {}
    resumen = Counter()
    for o in bpy.context.scene.objects:
        if o.type == 'MESH':
            resumen[o.data.materials[0].name, len(o.data.loop_triangles), len(o.data.color_attributes)] += 1
            if o.parent.name in nombres:
                piezas[o.parent.name] = o
    print('Material, triángulos, colores de vértice', resumen)
    assert set(piezas) == set(nombres)
    bpy.data.batch_remove([o for o in bpy.data.objects if o.type == 'MESH' and o not in piezas.values()])
    for o in piezas.values():
        matriz = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = Matrix.Identity(4)
        o.data.transform(matriz)
    for i in bpy.data.images:
        print('Imagen', i.name, tuple(i.size), i.packed_file.size)
    return piezas


def unir(objetos):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objetos:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objetos[0]
    if len(objetos) > 1:
        bpy.ops.object.join()
    return objetos[0]


def material(o, nombre, imagen, alfa=False):
    m = bpy.data.materials.new(nombre)
    m.use_nodes = True
    m.use_backface_culling = not alfa
    nodos = m.node_tree
    bsdf = nodos.nodes.get('Principled BSDF')
    tex = nodos.nodes.new('ShaderNodeTexImage')
    tex.image = bpy.data.images['Image_' + str(imagen)]
    nodos.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = .91
    if alfa:
        clip = nodos.nodes.new('ShaderNodeMath')
        clip.operation = 'GREATER_THAN'
        clip.inputs[1].default_value = .37
        nodos.links.new(tex.outputs['Alpha'], clip.inputs[0])
        nodos.links.new(clip.outputs[0], bsdf.inputs['Alpha'])
    o.data.materials.clear()
    o.data.materials.append(m)


def exportar(o, nombre):
    o.name = o.data.name = nombre
    unir([o])
    n = len(o.data.loop_triangles)
    print('Salida', nombre, n, tuple(o.dimensions), flush=True)
    assert n <= 15000 and o.data.uv_layers
    bpy.ops.export_scene.gltf(filepath=str(dest / (nombre + '.glb')), use_selection=True,
                              export_format='GLB', export_animations=False)


def ajustar(o, alto, arbol=False):
    verts = o.data.vertices
    z = min(v.co.z for v in verts)
    h = max(v.co.z for v in verts)-z
    # Algunas puntas de follaje tocan el suelo. Centrar sólo el pie de madera.
    if arbol:
        madera = {i for f in o.data.polygons if f.material_index == 0 for i in f.vertices}
        base = [verts[i].co for i in sorted(madera) if verts[i].co.z < z+.02*h]
    else:
        base = [v.co for v in verts]
    centro = sum(base, Vector()) / len(base)
    centro.z = z
    for v in verts:
        v.co = (v.co-centro)*(alto/h)


def variante(base, nombre, curva, corte=None):
    o = base.copy()
    o.data = base.data.copy()
    bpy.context.collection.objects.link(o)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    if corte:
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index and
                                   f.calc_center_median().x > corte], context='FACES')
    for v in bm.verts:
        v.co.x += curva*(v.co.z/14)**2
    bm.to_mesh(o.data)
    bm.free()
    exportar(o, nombre)


pares = [('Bark.001_2669','Leaves_2668'), ('Bark_2671','Leaves.001_2670')]
pastos = ['Grass_B_Low_Small_1','Grass_B_Low_Dense_2']
partes = importar('low_poly_tree_scene_free', [n for par in pares for n in par]+pastos)
for i, (a,b) in enumerate(pares):
    tronco, copa = partes[a], partes[b]
    material(tronco, 'MaderaHumeda', 0)
    material(copa, 'HojaRibera', 9, True)
    if i == 0:
        seco = tronco.copy()
        seco.data = tronco.data.copy()
        bpy.context.collection.objects.link(seco)
        ajustar(seco, 12, True)
        exportar(seco, 'arbol_muerto_ribera')
    arbol = unir([tronco, copa])
    ajustar(arbol, [15, 12][i], True)
    exportar(arbol, ['ribera_alto', 'ribera_medio'][i])
    if i == 0:
        variante(arbol, 'ribera_inclinado', 1.6)
    else:
        variante(arbol, 'ribera_quebrado', -.81, 1.45)

for i, nombre in enumerate(['pasto_ribera','maleza_ribera']):
    pieza = partes[pastos[i]]
    ajustar(pieza, [.94,1.04][i])
    material(pieza, nombre, 3, True)
    exportar(pieza, nombre)

rocas = importar('smooth_rocks_pack', ['Rock.002_1','Rock_7'])
for origen, nombre, alto in [('Rock.002_1','canto_rio',.83), ('Rock_7','roca_lavada',2.4)]:
    pieza = rocas[origen]
    ajustar(pieza, alto)
    material(pieza, nombre, 0)
    exportar(pieza, nombre)
