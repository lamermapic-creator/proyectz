"""Voces originales por síntesis glotal. Requiere NumPy, SciPy y FFmpeg."""
from pathlib import Path
import subprocess

import numpy as np
from scipy.signal import butter, iirpeak, lfilter, sosfilt

DESTINO = Path(__file__).resolve().parents[1] / "sonidos"
HZ = 24000
# Duración, curva de tono, intensidad del soplo, resonancias, ataque y salida en segundos.
VOCES = {
    "ZReposo": (1.55, (67, 83, 72, 55), .60, (410, 890, 2100), .23, .46),
    "ZAlerta": (1.18, (71, 114, 132, 86), .34, (730, 1220, 2550), .10, .29),
    "ZAtaque": (.52, (109, 151, 97, 64), .55, (810, 1390, 2700), .025, .21),
    "ZBusca": (.93, (59, 72, 92, 78), .88, (360, 1050, 1950), .16, .22),
    "ZDolor": (.46, (120, 171, 118, 82), .43, (620, 1620, 2400), .016, .20),
    "ZCaida": (1.25, (92, 110, 62, 39), .75, (480, 1130, 2220), .05, .55),
}


def suave(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def voz(nombre, indice, rng):
    dur, tonos, aire, formantes, ataque, salida = VOCES[nombre]
    dur *= rng.uniform(.8, 1.18)
    t = np.arange(int(HZ * dur)) / HZ
    u = t / dur

    def deriva(hz):
        puntos = rng.normal(size=max(3, round(dur * hz)))
        return np.interp(u, np.linspace(0, 1, len(puntos)), puntos)

    # La tensión cambia durante la exhalación. La irregularidad de los pulsos
    # varía de ciclo en ciclo, en vez de añadir ruido blanco a la frecuencia.
    registro = rng.uniform(.81, 1.12)
    tono = np.interp(u, (0, rng.uniform(.13, .31), rng.uniform(.52, .76), 1), tonos)
    tono *= registro * np.clip(1 + .053 * deriva(13) + .042 * deriva(90), .72, 1.26)
    fase = np.cumsum(tono) / HZ
    ciclo = fase % 1
    cierre = np.clip(.52 + .055 * deriva(16), .37, .71)
    pulso = suave(ciclo / cierre) - suave((ciclo - cierre) / .15)
    pulso *= np.clip(1 + .18 * deriva(65) + .24 * np.sin(np.pi * fase), .27, 1.6)
    glotis = np.diff(pulso, prepend=0) * HZ / tono

    # Aire filtrado y un breve quiebro de voz, en momentos distintos por toma.
    ruido = rng.normal(size=len(t))
    soplo = sosfilt(butter(2, (155, 3200), fs=HZ, btype="bandpass", output="sos"), ruido)
    quiebro = np.exp(-((u - rng.uniform(.28, .8)) / rng.uniform(.04, .16)) ** 2)
    fuente = glotis * (1 - rng.uniform(.33, .87) * quiebro)
    fuente += soplo * aire * (2.3 + 3 * u**2 + 2 * quiebro)

    # La mandíbula se abre con el esfuerzo. Interpolar dos resonancias por
    # formante evita saltos de timbre y filtra también el aire de la garganta.
    apertura = suave(t / (ataque * 1.6)) * suave((dur - t) / (salida * 1.4))
    apertura = np.clip(apertura + .1 * deriva(7) - .38 * quiebro, 0, 1)
    resultado = .24 * fuente
    timbre = rng.uniform(.86, 1.08)
    for f, peso, cambio in zip(formantes, (2.2, 1.12, .46), (.27, .16, .08)):
        q = rng.uniform(3.4, 6.1)
        for factor, mezcla in ((1 - cambio, 1 - apertura), (1., apertura)):
            b, a = iirpeak(f * timbre * factor, q, fs=HZ)
            resultado += mezcla * peso * lfilter(b, a, fuente)
    resultado = sosfilt(butter(2, (65, 3450), fs=HZ, btype="bandpass", output="sos"), resultado)
    envolvente = suave(t / ataque) * suave((dur - t) / salida)
    envolvente *= np.clip(.91 + .13 * deriva(8) - .21 * quiebro, .45, 1.15)
    # Compresión suave y margen para la codificación Vorbis y la mezcla 3D.
    resultado = np.tanh(.47 * resultado / np.std(resultado)) * envolvente
    ganancia = min(.74 / np.max(np.abs(resultado)), .14 / np.std(resultado))
    datos = (resultado * ganancia * 32767).astype("<i2")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(HZ),
                    "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5",
                    str(DESTINO / f"{nombre}_{indice}.ogg")], input=datos.tobytes(), check=True)


if __name__ == "__main__":
    for evento, nombre in enumerate(VOCES):
        for numero in range(1, 9):
            voz(nombre, numero, np.random.default_rng([720, evento, numero]))
