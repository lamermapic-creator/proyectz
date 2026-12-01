"""Hornea dos acciones de desplazamiento lateral para los objetivos IK de Godot.

blender -b -t 1 -P animaciones/blender/movimiento/paso_lateral_armado.py
"""
from pathlib import Path

import bpy


POSES = {
    "GUIA": [
        (0, 0.00, 0.00, 0.00),
        (6, 0.07, 0.42, -0.04),
        (13, 0.47, 1.00, 0.02),
        (21, 0.88, 0.44, 0.09),
        (30, 1.00, 0.00, 0.00),
    ],
    "RECOGE": [
        (0, 0.00, 0.00, 0.00),
        (6, 0.09, 0.37, -0.08),
        (14, 0.57, 1.00, -0.02),
        (23, 0.93, 0.30, 0.04),
        (30, 1.00, 0.00, 0.00),
    ],
}


def accion(nombre, poses):
    clip = bpy.data.actions.new(nombre)
    canales = [clip.fcurves.new("location", index=eje) for eje in range(3)]
    for cuadro, *valores in poses:
        for canal, valor in zip(canales, valores):
            punto = canal.keyframe_points.insert(cuadro, valor)
            punto.interpolation = "BEZIER"
            punto.handle_left_type = "AUTO_CLAMPED"
            punto.handle_right_type = "AUTO_CLAMPED"
    return canales


def exportar():
    salida = Path(__file__).resolve().parents[3] / "scripts/jugador/paso_lateral_armado.gd"
    lineas = ["extends RefCounted", "# Generado por animaciones/blender/movimiento/paso_lateral_armado.py."]
    for nombre, poses in POSES.items():
        canales = accion(nombre, poses)
        lineas.append(f"const {nombre} := [")
        for cuadro in range(31):
            valores = ", ".join(f"{canal.evaluate(cuadro):.5f}" for canal in canales)
            lineas.append(f"\tVector3({valores}),")
        lineas.append("]")
    salida.write_text("\n".join(lineas) + "\n", encoding="utf-8")


exportar()
