"""Hornea celdas y colores de los GLB de zombis para daños localizados en Godot.

Desde la raíz: blender -b -t 2 --python animaciones/blender/gore/bloques_zombis.py
"""
import math
from array import array
from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform

PASO = 0.20
DIRECTORIO = Path("modelos/zombis")
SALIDA = Path("modelos/efectos/bloques_zombis.tres")
PIEZAS = ["Head", "UpperTorso", "LowerTorso"] + [
    lado + parte
    for lado in ("Left", "Right")
    for parte in ("UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot")
]


def empacar(rgb):
    canales = [round(255 * max(0, min(1, v))) for v in rgb]
    return (canales[0] << 16) | (canales[1] << 8) | canales[2]


def material_y_textura(material, imagenes):
    nodos = material.node_tree.nodes if material and material.use_nodes else ()
    bsdf = next((n for n in nodos if n.type == "BSDF_PRINCIPLED"), None)
    if not bsdf:
        return 0x68323A, None
    entrada = bsdf.inputs["Base Color"]
    for enlace in entrada.links:
        nodo = enlace.from_node
        if nodo.type == "TEX_IMAGE" and nodo.image:
            img = nodo.image
            if img.name not in imagenes:
                pixeles = array("f", [0.0]) * len(img.pixels)
                img.pixels.foreach_get(pixeles)
                imagenes[img.name] = (*img.size, pixeles)
            return 0x68323A, imagenes[img.name]
    rgb = [max(0, v) ** (1 / 2.2) for v in entrada.default_value[:3]]
    return empacar(rgb), None


def hornear(parte, imagenes):
    paso = 0.10 if parte.name.endswith("Hand") else (0.14 if parte.name.endswith("Foot") else PASO)
    vertices, triangulos, colores, mapeos = [], [], [], []
    for objeto in parte.children:
        if objeto.type != "MESH":
            continue
        datos = objeto.data
        matriz = parte.matrix_world.inverted() @ objeto.matrix_world
        base = len(vertices)
        vertices.extend(matriz @ vert.co for vert in datos.vertices)
        datos.calc_loop_triangles()
        tintas = [material_y_textura(m, imagenes) for m in datos.materials]
        uvs = datos.uv_layers.active
        for tri in datos.loop_triangles:
            # Una salpicadura con alfa es un decal, no parte del volumen sólido.
            if tintas and datos.materials[tri.material_index].name.startswith("SangreRopa"):
                continue
            triangulos.append(tuple(base + i for i in tri.vertices))
            color, imagen = tintas[tri.material_index] if tintas else (0x68323A, None)
            colores.append(color)
            mapeos.append((imagen, tuple(uvs.data[i].uv.to_3d() for i in tri.loops)) if imagen and uvs else None)

    if not triangulos:
        raise RuntimeError(f"{parte.name} no tiene superficie")
    arbol = BVHTree.FromPolygons(vertices, triangulos, all_triangles=True)
    limites = [
        range(math.floor(min(v[e] for v in vertices) / paso),
              math.ceil(max(v[e] for v in vertices) / paso) + 1)
        for e in range(3)
    ]
    celdas = []
    for x in limites[0]:
        for y in limites[1]:
            for z in limites[2]:
                p = Vector((x * paso, y * paso, z * paso))
                cercano, normal, indice, distancia = arbol.find_nearest(p)
                if cercano is None:
                    continue
                if (p - cercano).dot(normal) > 0 and distancia > paso * 0.23:
                    continue
                # Conversión de las coordenadas Blender Z-arriba a las del GLB Y-arriba.
                color = colores[indice]
                mapeo = mapeos[indice]
                if mapeo:
                    (ancho, alto, pixeles), uvs = mapeo
                    p0, p1, p2 = (vertices[i] for i in triangulos[indice])
                    uv = barycentric_transform(cercano, p0, p1, p2, *uvs)
                    texel = (int((uv.y % 1) * alto) * ancho + int((uv.x % 1) * ancho)) * 4
                    color = empacar(pixeles[texel:texel + 3])
                celdas.extend((x, z, -y, color))
    if len(celdas) < 16:
        raise RuntimeError(f"{parte.name} tiene muy pocas celdas")
    return [round(paso * 1000), *celdas]


def main():
    lineas = ['[gd_resource type="Resource" format=3]', '', '[resource]',
              'metadata/variantes = {']
    for ruta in sorted(DIRECTORIO.glob("*.glb")):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=str(ruta))
        bpy.context.view_layer.update()
        lineas.append(f'"zombi_{ruta.stem}": {{')
        cuenta = 0
        imagenes = {}
        for nombre in PIEZAS:
            celdas = hornear(bpy.data.objects[nombre], imagenes)
            valores = ", ".join(map(str, celdas))
            lineas.append(f'"{nombre}": PackedInt32Array({valores}),')
            cuenta += (len(celdas) - 1) // 4
        lineas.append('},')
        print(f"{ruta.stem}: {cuenta} bloques")
    lineas.append('}')
    SALIDA.write_text("\n".join(lineas) + "\n", encoding="utf-8")


main()
