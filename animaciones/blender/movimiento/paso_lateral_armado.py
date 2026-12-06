"""Hornea tres acciones de desplazamiento lateral para los objetivos IK de Godot.

blender -b -t 1 -P animaciones/blender/movimiento/paso_lateral_armado.py
"""
from pathlib import Path

import bpy


POSES = {
    # Avance hacia la huella, elevación normalizada y extensión del tobillo.
    "GUIA": [
        (0, 0.00, 0.00, 0.00),
        (4, 0.02, 0.24, -0.10),
        (10, 0.25, 0.90, -0.06),
        (16, 0.66, 0.82, 0.045),
        (23, 0.96, 0.28, 0.075),
        (30, 1.00, 0.00, 0.00),
    ],
    "RECOGE": [
        (0, 0.00, 0.00, 0.00),
        (5, 0.06, 0.42, -0.095),
        (11, 0.30, 0.94, -0.05),
        (18, 0.76, 0.60, 0.025),
        (25, 0.98, 0.12, 0.035),
        (30, 1.00, 0.00, 0.00),
    ],
    "CRUCE": [
        (0, 0.00, 0.00, 0.00),
        (6, 0.09, 0.67, -0.08),
        (13, 0.43, 1.00, -0.035),
        (21, 0.88, 0.44, 0.045),
        (27, 0.99, 0.07, 0.025),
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
