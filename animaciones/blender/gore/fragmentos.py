"""Genera los fragmentos angulares del ragdoll para Proyecto Z.

Ejecutar desde la raíz con blender -b -t 2 --python animaciones/blender/gore/fragmentos.py.
"""
import bpy
import random

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
colores = [("Tejido", (0.24, 0.017, 0.023, 1.0)),
           ("Borde", (0.085, 0.005, 0.012, 1.0)),
           ("Interior", (0.52, 0.27, 0.21, 1.0))]
materiales = []
for nombre, color in colores:
    material = bpy.data.materials.new(nombre)
    material.use_nodes = True
    bsdf = material.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = 0.37
    materiales.append(material)

rng = random.Random(6201)
for i in range(4):
    bpy.ops.mesh.primitive_cube_add()
    pieza = bpy.context.object
    pieza.name = f"Fragmento{i}"
    for vertice in pieza.data.vertices:
        for eje in range(3):
            vertice.co[eje] = vertice.co[eje] * rng.uniform(0.35, 0.49)
    for material in materiales:
        pieza.data.materials.append(material)
    for cara in pieza.data.polygons:
        cara.material_index = rng.choices(range(3), [6, 4, 1])[0]
bpy.ops.export_scene.gltf(filepath="modelos/efectos/fragmentos.glb", export_format="GLB", export_yup=True)
