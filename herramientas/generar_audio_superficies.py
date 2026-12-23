"""Genera pisadas por material. Los impactos se editan en editar_grabaciones_impactos.py."""
from array import array
from functools import lru_cache
from math import exp, pi, sin, tanh
from pathlib import Path
from random import Random
import subprocess

CARPETA = Path(__file__).resolve().parents[1] / "sonidos"
HZ = 24000
# Pasos originales, frecuencias de resonancia, cola, ruido granular.
MATERIALES = {
    "Concrete": (("Step_7", "Step_8", "Step_9", "Step_11"), (169, 645, 1130), .12, .50),
    "Asphalt": (("Step_9", "Step_11", "Step_3", "Step_10"), (116, 394, 705), .10, .76),
    "Brick": (("Step_1", "Step_2", "Step_4", "Step_6"), (221, 749, 1460), .13, .65),
    "Tile": (("Step_7", "Step_10", "Step_11", "Step_12"), (279, 1410, 2630), .18, .31),
    "Wood": (("FootWood_1", "FootWood_2", "Step_7", "Step_8"), (137, 269, 517), .21, .24),
    "Dirt": (("FootGrass_1", "FootGrass_2", "Step_3", "Step_6"), (75, 182, 345), .15, .89),
    "Metal": (("FootMetal_1", "FootMetal_2", "Step_6", "Step_9"), (388, 907, 2070), .35, .23),
    "Plastic": (("Step_8", "Step_10", "FootWood_1", "Step_12"), (245, 540, 1245), .085, .47),
    "Glass": (("FootMetal_1", "Step_7", "Step_8", "Step_11"), (1601, 2917, 4103), .27, .56),
    "Rubber": (("FootGrass_2", "Step_9", "Land_2", "Step_11"), (69, 174, 370), .065, .12),
}


@lru_cache(maxsize=None)
def fuente(nombre):
    pcm = subprocess.check_output([
        "ffmpeg", "-loglevel", "error", "-i", str(CARPETA / (nombre + ".ogg")),
        "-ac", "1", "-ar", str(HZ), "-f", "f32le", "-",
    ])
    datos = array("f")
    datos.frombytes(pcm)
    pico = max(abs(v) for v in datos) or 1
    return [v / pico for v in datos]


def mezclar(nombre, fuentes, modos, cola, textura, firme, semilla):
    azar = Random(semilla)
    sonido = fuente(azar.choice(fuentes))
    reproduccion = azar.uniform(.86, 1.15) * (1.04 if firme else .93)
    limite = cola + .16
    frecuencias = [f * azar.uniform(.88, 1.12) for f in modos]
    fases = [azar.uniform(0, pi) for _ in modos]
    gotas = sorted((azar.uniform(.009, limite * .69), azar.uniform(.2, .9)) for _ in range(5))
    datos = array("f")
    color = 0.0
    ruido_previo = 0.0
    for i in range(round(limite * HZ)):
        t = i / HZ
        grano = azar.uniform(-1.0, 1.0)
        color += (grano - color) * (.14 if modos[-1] < 1500 else .43)
        chasquido = grano - ruido_previo
        ruido_previo = grano
        ruido = color * .65 + chasquido * .09
        env = exp(-t / (cola * .30))
        pulso = sum(a * exp(-(t - instante) * 90)
                    for instante, a in gotas if t >= instante)
        resonancia = sum(sin(2 * pi * hz * t + fase) * exp(-t * (j + 1.1) / cola) / (j + 1)
                         for j, (hz, fase) in enumerate(zip(frecuencias, fases)))
        m = int(i * reproduccion)
        crudo = sonido[m] if m < len(sonido) else 0.0
        base = exp(-t * 5)
        mezcla = crudo * base * .62
        mezcla += ruido * textura * (.65 * env + .23 * pulso)
        mezcla += resonancia * .12 * env
        entrada = min(1.0, t * 400)
        salida = min(1.0, (limite - t) * 32)
        datos.append(tanh(mezcla * (1.25 if firme else .83)) * entrada * salida)
    subprocess.run([
        "ffmpeg", "-loglevel", "error", "-y", "-f", "f32le", "-ar", str(HZ), "-ac", "1",
        "-i", "-", "-c:a", "libvorbis", "-q:a", "3", str(CARPETA / (nombre + ".ogg")),
    ], input=datos.tobytes(), check=True)


for i, (material, (pasos, modos, cola, textura)) in enumerate(MATERIALES.items()):
    for sufijo, firme in (("Suave", False), ("Firme", True)):
        for variante in range(1, 6):
            mezclar(f"Paso{material}{sufijo}_{variante}", pasos, modos, cola, textura, firme,
                    4099 + i * 100 + variante + 10 * firme)
