"""Genera cuatro grupos modulares de atrezzo para el Barrio del Canal.

blender -b -t 2 --python animaciones/blender/canal/atrezzo.py
"""
from pathlib import Path
from math import radians

import bpy

RAIZ = Path(__file__).resolve().parents[3]
bpy.ops.wm.read_factory_settings(use_empty=True)
PALETA = {
    "hierro": ("343b3d", 0.68, 0.55),
    "laton": ("b78249", 0.38, 0.66),
    "crema": ("c4c6ab", 0.66, 0.0),
    "rojo": ("813b36", 0.73, 0.0),
    "verde": ("335756", 0.69, 0.0),
    "madera": ("70503a", 0.82, 0.0),
    "pantalla": ("182f32", 0.25, 0.15),
    "papel": ("e0d4ae", 0.96, 0.0),
}
materiales = {}
for nombre, (hexa, roughness, metallic) in PALETA.items():
    mat = bpy.data.materials.new(nombre)
    mat.use_nodes = True
    pbr = mat.node_tree.nodes.get("Principled BSDF")
    color = [int(hexa[i:i+2], 16) / 255 for i in (0, 2, 4)]
    pbr.inputs["Base Color"].default_value = (*(c**2.2 for c in color), 1)
    pbr.inputs["Roughness"].default_value = roughness
    pbr.inputs["Metallic"].default_value = metallic
    materiales[nombre] = mat


def caja(nombre, posicion, dimensiones, material, giro=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=posicion, rotation=(0, 0, radians(giro)))
    obj = bpy.context.object
    obj.name = nombre
    obj.dimensions = dimensiones
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(materiales[material])
    bisel = obj.modifiers.new("Cantos", "BEVEL")
    bisel.width = min(0.075, min(dimensiones) * 0.18)
    bisel.segments = 2
    bpy.ops.object.modifier_apply(modifier=bisel.name)
    return obj


def juntar(nombre):
    objetos = list(bpy.context.scene.objects)
    nuevos = [obj for obj in objetos if obj.type == "MESH" and not obj.get("grupo")]
    bpy.ops.object.select_all(action="DESELECT")
    for obj in nuevos:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = nuevos[0]
    bpy.ops.object.join()
    obj = bpy.context.object
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    obj.name = nombre
    obj["grupo"] = True


caja("Caja registradora", (-1.5, 0, 0.22), (2.0, 1.55, .44), "hierro")
caja("Visor", (-1.5, .32, .49), (1.56, .48, .25), "pantalla")
for i in range(5):
    for j in range(3):
        caja("Tecla", (-2.03+i*.25, -.51+j*.19, .45), (.16,.13,.08), "crema")
for i in range(3):
    caja("Lata", (.36+i*.52, -.23+i*.10,.29), (.37,.39,.58), ("rojo","verde","rojo")[i], i*9)
    caja("Etiqueta", (.36+i*.52, -.44+i*.10,.3), (.31,.02,.22), "papel")
juntar("Mercado")

caja("Equipo médico", (-.8, 0, .63), (1.65,.82,1.26), "crema")
caja("Monitor", (-.8,-.428,.75), (1.32,.045,.76), "pantalla")
for i, z in enumerate((.77,.81,.91,.65,.70,.78)):
    caja("Indicador", (-1.27+i*.18,-.459,z), (.14,.025,.035), "verde")
caja("Maletín", (1.02,-.17,.32), (1.58,1.16,.64), "rojo", -8)
caja("Asa", (1.02,-.16,.68), (.82,.18,.13), "hierro", -8)
juntar("Clinica")

caja("Caja de herramientas", (-1.23, .1,.39), (2.23,1.36,.78), "rojo")
for z in (.17,.41,.66):
    caja("Tirador", (-1.23,-.61,z), (1.67,.13,.09), "hierro")
caja("Base de tornillo", (1.45,-.31,.13), (1.36,.97,.26), "hierro")
caja("Mordaza fija", (1.1,-.31,.41), (.4,.85,.53), "laton")
caja("Mordaza móvil", (1.82,-.31,.41), (.4,.85,.53), "laton")
caja("Husillo", (2.06,-.31,.28), (.59,.12,.12), "hierro")
juntar("Taller")

caja("Radio", (-1.36,.16,.44), (1.96,.92,.88), "madera")
caja("Dial", (-1.46,-.326,.63), (1.54,.04,.23), "papel")
for z in (.18,.27,.36,.45):
    caja("Rejilla", (-1.52,-.333,z), (1.43,.035,.026), "hierro")
for i in range(3):
    caja("Libro", (1.24,-.18,.10+i*.16), (1.2,.9,.16), ("verde","rojo","madera")[i], i*7)
juntar("Vivienda")

salida = RAIZ / "assets/canal"
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_suffix(".blend")))
bpy.ops.export_scene.gltf(filepath=str(salida / "atrezzo.glb"), export_format="GLB")
