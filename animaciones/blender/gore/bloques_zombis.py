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

PASO = 0.18
DIRECTORIO = Path("modelos/zombis")
SALIDA = Path("modelos/efectos/bloques_zombis.tres")
TEJIDOS = {
    "musculo": 0x77313C,
    "grasa": 0xC59768,
    "hueso": 0xC8B49B,
    "cerebro": 0xA67A82,
    "pulmon": 0xAC777F,
    "corazon": 0x812A40,
    "higado": 0x57303C,
    "intestino": 0xAE746A,
    "tendon": 0xB3A391,
    "medula": 0x83544D,
}
INDICES = {nombre: i for i, nombre in enumerate(TEJIDOS)}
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


def dentro(p, centro, radios):
    return sum(((valor - origen) / radio) ** 2
               for valor, origen, radio in zip(p, centro, radios)) <= 1.0


def tejido_en(nombre, p, profundidad, paso):
    # Coordenadas locales del rig. Los volúmenes se muestrean en una cuadrícula.
    x, y, z = p
    if nombre == "Head":
        cerebro = dentro(p, (0, 0.17, 0.02), (0.34, 0.37, 0.37))
        if cerebro:
            return "cerebro"
        if dentro(p, (0, 0.15, 0.02), (0.46, 0.48, 0.45)) or (
            -0.45 < y < -0.17 and abs(x) < 0.24 and 0.0 < z < 0.21
        ):
            return "hueso"
        if y < -0.25 and abs(x) < 0.14:
            return "tendon"
    elif nombre == "UpperTorso":
        if abs(x) < 0.13 and 0.18 < z < 0.4:
            return "hueso"
        if abs(x) < 0.11 and -0.39 < z < -0.27 and -0.34 < y < 0.44:
            return "hueso"
        if 0.21 < abs(x) < 0.65 and -0.39 < z < 0.29 and -0.35 < y < 0.43:
            arco = y - abs(x) * 0.21 + z * 0.16
            if (arco + 0.11) % 0.29 < 0.08 and (z < -0.14 or abs(x) > 0.48):
                return "hueso"
        if dentro(p, (-0.13, -0.12, -0.15), (0.18, 0.24, 0.19)):
            return "corazon"
        if dentro(p, (0.26, -0.46, -0.04), (0.31, 0.16, 0.28)):
            return "higado"
        if dentro(p, (math.copysign(0.32, x), 0.06, 0.0), (0.27, 0.49, 0.28)):
            return "pulmon"
    elif nombre == "LowerTorso":
        if (abs(x) > 0.29 and z > 0.06 and y < 0.08) or (abs(x) < 0.12 and z > 0.20):
            return "hueso"
        if abs(x) < 0.42 and abs(z) < 0.25 and abs(y) < 0.25:
            return "intestino" if (z + 0.06 * math.cos(x * 14.0) + y * 0.47) % 0.21 < 0.14 else "grasa"
    else:
        centro_z = -0.14 if nombre.endswith("Foot") else 0.0
        centro_x = 0.0
        if "Lower" in nombre:
            centro_x = math.copysign(0.095, x)
        radio = 0.195 if "Leg" in nombre else 0.11
        distancia = math.hypot(x - centro_x, z - centro_z)
        if distancia < radio * 0.43:
            return "medula"
        if distancia < radio:
            return "hueso"
        if ("Hand" in nombre or "Foot" in nombre) and abs(x) < 0.17:
            return "tendon"
    return "grasa" if profundidad < paso * 0.54 else "musculo"


def hornear(parte, imagenes):
    paso = 0.10 if parte.name.endswith("Hand") else PASO
    if parte.name in ("Head", "UpperTorso", "LowerTorso") or parte.name.endswith("Foot"):
        paso = 0.14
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
                # Ropa superpuesta puede invertir el lado de la cara más próxima.
                # Rellenar el núcleo torácico dentro de las dimensiones del rig.
                local = (p.x, p.z, -p.y)
                nucleo = parte.name == "UpperTorso" and dentro(local, (0, 0, 0), (0.61, 0.61, 0.31))
                if not nucleo and (p - cercano).dot(normal) > 0 and distancia > paso * 0.23:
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
                tejido = tejido_en(parte.name, local, distancia, paso)
                celdas.extend((x, z, -y, color | (INDICES[tejido] << 24)))
    if len(celdas) < 16:
        raise RuntimeError(f"{parte.name} tiene muy pocas celdas")
    return [round(paso * 1000), *celdas]


def main():
    lineas = ['[gd_resource type="Resource" format=3]', '', '[resource]',
              f'metadata/tejidos = PackedInt32Array({", ".join(map(str, TEJIDOS.values()))})',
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
