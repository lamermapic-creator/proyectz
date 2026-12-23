"""Recorta las preescuchas CC0 indicadas en docs/SONIDOS.md.

Uso: python3 herramientas/editar_grabaciones_impactos.py CARPETA
CARPETA contiene las preescuchas originales como <id>.mp3. Requiere FFmpeg.
"""
import argparse
from array import array
from functools import lru_cache
from pathlib import Path
import subprocess

HZ = 32000
SONIDOS = Path(__file__).resolve().parents[1] / "sonidos"

# Grabaciones por familia, duración del recorte y paso bajo.
IMPACTOS = {
    "Punch": ((652658, 178581), .26, 6800),
    "Kick": ((178581, 608368), .31, 3900),
    "Stomp": ((583064, 608368), .32, 3750),
    "Block": ((652658, 319709), .21, 5300),
    "Blade": ((760374, 339052), .24, 8100),
    "BatHit": ((178581, 651320), .31, 4300),
    "BulletBody": ((652658, 339052), .22, 5100),
    "BulletSurface": ((489924, 843547), .26, 7000),
    "Crash": ((532873, 267284), .53, 6600),
    "BikeClunk": ((54850, 532873), .29, 5200),
    "Blunt": ((178581, 652658), .30, 4500),
    "BodyFall": ((608368, 583064), .47, 5500),
    "Flesh": ((760374, 339052), .24, 5600),
    "Sever": ((339052, 760374), .29, 7200),
    "Land": ((583064, 583068), .28, 4800),
    "Impact": ((489924,), .23, 6900),
    "Ricochet": ((392975, 489924, 492020, 523788, 54850), .38, 8500),
}
SUPERFICIES = {
    "Concrete": (583068, 489924, 583064, 843547),
    "Asphalt": (435841, 843547, 435841, 843547),
    "Brick": (843547, 489924, 583068, 435841),
    "Tile": (583068, 439594, 583064, 610392),
    "Wood": (319709, 651320, 319709, 651320),
    "Dirt": (435841, 843547, 435841, 583064),
    "Metal": (492020, 489924, 523788, 54850),
    "Plastic": (525099, 525099, 525099, 525099),
    "Glass": (439594, 610392, 861044, 439594),
    "Rubber": (456318, 354111, 456318, 354111),
}


@lru_cache(maxsize=None)
def leer(ruta, canales, filtro, inicio=0, duracion=0):
    limite = ["-t", str(duracion)] if duracion else []
    pcm = subprocess.check_output([
        "ffmpeg", "-v", "error", "-ss", str(inicio), "-i", str(ruta), *limite,
        "-af", filtro, "-ar", str(HZ), "-ac", str(canales), "-f", "f32le", "-",
    ])
    datos = array("f")
    datos.frombytes(pcm)
    return datos


def guardar(destino, datos, canales=1):
    subprocess.run([
        "ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(HZ),
        "-ac", str(canales), "-i", "-", "-c:a", "libvorbis", "-q:a", "5",
        str(SONIDOS / f"{destino}.ogg"),
    ], input=datos.tobytes(), check=True)


def aislar(datos, toma, duracion, pico_objetivo):
    paso = HZ // 250
    niveles = [max(map(abs, datos[i:i + paso])) for i in range(0, len(datos), paso)]
    mayor = max(niveles)
    if mayor < .00001:
        raise ValueError("Grabación muda")
    picos = []
    distancia = round(min(.32, duracion) * HZ / paso)
    for candidato in sorted(range(len(niveles)), key=niveles.__getitem__, reverse=True):
        if niveles[candidato] < mayor * .18 or len(picos) >= 8:
            break
        if all(abs(candidato - p) > distancia for p in picos):
            picos.append(candidato)
    pico = picos[toma % len(picos)]
    inicio = pico
    while inicio > max(0, pico - 19) and niveles[inicio - 1] > niveles[pico] * .12:
        inicio -= 1
    inicio = max(0, (inicio - 1) * paso)
    n = round(duracion * HZ)
    sonido = datos[inicio:inicio + n]
    sonido.extend([0.0] * (n - len(sonido)))
    ganancia = pico_objetivo / max(.001, max(map(abs, sonido)))
    entrada = round(HZ * .0025)
    salida = round(HZ * min(.08, duracion * .28))
    return array("f", (
        ganancia * v * min(1.0, i / entrada, (n - 1 - i) / salida)
        for i, v in enumerate(sonido)
    ))


def impacto(origen, destino, sonido, toma, duracion, hp, lp, intensidad, tono=1.0):
    filtro = (
        f"aresample={HZ},asetrate={round(HZ * tono)},aresample={HZ},"
        f"highpass=f={hp},lowpass=f={lp}"
    )
    datos = leer(origen / f"{sonido}.mp3", 1, filtro)
    guardar(destino, aislar(datos, toma, duracion, intensidad))


def ambiente(origen):
    datos = leer(origen / "516533.mp3", 2, "highpass=f=118,lowpass=f=7100", 4, 35)
    fundido = HZ * 2 * 2
    if len(datos) < HZ * 2 * 30:
        raise ValueError("La preescucha urbana debe tener al menos 34 segundos descargados")
    bucle = datos[fundido:-fundido]
    for i in range(0, fundido, 2):
        k = i / fundido
        for canal in range(2):
            bucle.append(datos[-fundido + i + canal] * (1.0 - k) + datos[i + canal] * k)
    ganancia = .54 / max(.001, max(map(abs, bucle)))
    guardar("BarrioExterior", array("f", (v * ganancia for v in bucle)), 2)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("preescuchas", type=Path)
    args = parser.parse_args()
    for familia, (fuentes, duracion, lp) in IMPACTOS.items():
        for i, fuente in enumerate(fuentes):
            impacto(args.preescuchas, f"{familia}_{i + 1}", fuente, 0, duracion, 63, lp, .67)
    for material, fuentes in SUPERFICIES.items():
        for firme in (False, True):
            for i, fuente in enumerate(fuentes):
                hp = 90 if firme else 180
                lp = 6300 if firme else 8500
                if material in ("Dirt", "Rubber"):
                    lp = 4300
                tono = (1.0, 1.035, .962, 1.071)[i] * (.97 if firme else 1.04)
                duracion = .31 if firme else .22
                if material in ("Metal", "Glass"):
                    duracion += .10
                # Un golpe leve al vidrio usa los toques. El estallido entra solo en la familia fuerte.
                if material == "Glass" and not firme and fuente == 861044:
                    fuente = 610392
                impacto(args.preescuchas, f"Bala{material}{'Fuerte' if firme else 'Leve'}_{i + 1}",
                        fuente, i + 2 * int(firme), duracion, hp, lp, .68 if firme else .42, tono)
    ambiente(args.preescuchas)


if __name__ == "__main__":
    main()
