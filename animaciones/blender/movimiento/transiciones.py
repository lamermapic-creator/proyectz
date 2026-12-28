"""Curvas aditivas para la locomoción del jugador.
Desde la raíz: blender -b --factory-startup -P animaciones/blender/movimiento/transiciones.py
"""
from pathlib import Path
import bpy

# Segundos, carga de pelvis (studs), inclinación y giro (rad), desplazamiento
# lateral (studs), altura adicional de bota, escala de paso y balanceo de brazo.
# El giro positivo de la tabla se refleja hacia el destino al reproducir.
acciones = {
    "salida": (.39, .085, -.105, .035, .055, .055, -.18, .11),
    "impulso": (.47, .15, -.17, .055, .08, .105, -.22, .19),
    "acelerar": (.35, .065, -.085, .032, .045, .075, .045, .13),
    "reducir": (.36, .09, .065, .022, .04, .02, -.16, .08),
    "parar": (.34, .095, .075, .035, .05, -.025, -.27, .075),
    "frenar": (.56, .235, .145, .075, .085, -.05, -.32, .19),
    "curva": (.34, .05, -.035, .09, .075, .045, -.05, .07),
    "corte": (.43, .13, -.055, .19, .12, .08, -.19, .15),
    "pivote": (.53, .20, .065, .26, .125, .115, -.30, .21),
    "inversion": (.59, .24, .095, .31, .105, .13, -.35, .24),
}
# Acentos escalonados. El torso anticipa el cambio, la pelvis recibe
# el peso y el pie libre termina de recuperar su altura después.
curvas = [
    [(0, 0), (.26, .84), (.42, 1), (.78, .16), (1, 0)],
    [(0, 0), (.23, 1), (.53, .61), (.85, -.07), (1, 0)],
    [(0, 0), (.22, .86), (.37, 1), (.75, .24), (1, 0)],
    [(0, 0), (.21, -.32), (.56, 1), (.82, .32), (1, 0)],
    [(0, 0), (.34, .50), (.56, 1), (.90, .12), (1, 0)],
    [(0, 0), (.23, 1), (.56, .86), (.88, .12), (1, 0)],
    [(0, 0), (.30, 1), (.70, -.25), (1, 0)],
]


def muestrear(accion, canal, amplitud, perfil):
    curva = accion.fcurves.new(data_path='["%s"]' % canal)
    for tiempo, valor in perfil:
        clave = curva.keyframe_points.insert(30 * tiempo, amplitud * valor)
        clave.interpolation = "BEZIER"
        clave.handle_left_type = clave.handle_right_type = "AUTO_CLAMPED"
    curva.update()
    return ", ".join(f"{curva.evaluate(i):.5f}" for i in range(31))


salida = Path(__file__).resolve().parents[3] / "scripts/jugador/transiciones_marcha.gd"
lineas = ["extends RefCounted", "## Generado con Blender desde animaciones/blender/movimiento/transiciones.py.",
          "const ACCIONES := {"]
for nombre, (duracion, *valores) in acciones.items():
    accion = bpy.data.actions.new(nombre)
    lineas.append(f'\t"{nombre}": {{"dur": {duracion},')
    for canal, amplitud, perfil in zip("baja inclina gira lateral eleva paso brazo".split(), valores, curvas):
        if canal == "inclina" and nombre in ("inversion", "pivote"):
            perfil = [(0, 0), (.24, 1), (.45, .18), (.68, -.93), (1, 0)]
        lineas.append(f'\t\t"{canal}": [{muestrear(accion, canal, amplitud, perfil)}],')
    lineas.append("\t},")
lineas.append("}")
# Pasos de giro en el sitio. La planta abre antes de recibir el peso.
lineas.append("const PIVOTES := [")
for grados, dur, altura, arco, carga in [
    (22, .215, .085, .024, .032), (40, .19, .135, .048, .050),
    (65, .165, .185, .080, .068), (95, .148, .225, .105, .077),
]:
    accion = bpy.data.actions.new(f"giro_{grados}")
    lineas.append(f'\t{{"grados": {grados}, "dur": {dur},')
    for canal, amplitud, perfil in [
        ("avance", 1, [(0, 0), (.15, .05), (.58, .7), (.92, .99), (1, 1)]),
        ("rumbo", 1, [(0, 0), (.22, .14), (.70, .9), (1, 1)]),
        ("altura", altura, [(0, 0), (.24, .65), (.46, 1), (.79, .32), (1, 0)]),
        ("arco", arco, [(0, 0), (.46, 1), (.80, .32), (1, 0)]),
        ("carga", carga, [(0, 0), (.19, .8), (.41, 1), (.78, .3), (1, 0)]),
    ]:
        lineas.append(f'\t\t"{canal}": [{muestrear(accion, canal, amplitud, perfil)}],')
    lineas.append("\t},")
lineas.append("]")
salida.write_text("\n".join(lineas) + "\n")
