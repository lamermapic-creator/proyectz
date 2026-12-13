"""Voces originales por síntesis de pulsos glotales, aire y resonancias. Requiere numpy, scipy y ffmpeg."""
from pathlib import Path
import subprocess

import numpy as np
from scipy.signal import iirpeak, lfilter

DESTINO = Path(__file__).resolve().parents[1] / "sonidos"
HZ = 24000
# duración, tono inicial y final, aire, formantes
VOCES = {
    "ZReposo": (1.55, 84, 53, .48, (410, 890, 2100)),
    "ZAlerta": (1.18, 82, 129, .33, (730, 1220, 2550)),
    "ZAtaque": (.52, 148, 72, .52, (810, 1390, 2700)),
    "ZBusca": (.93, 64, 88, .78, (360, 1050, 1950)),
    "ZDolor": (.46, 165, 93, .37, (620, 1620, 2400)),
    "ZCaida": (1.25, 106, 38, .71, (480, 1130, 2220)),
}


def voz(nombre, indice, rng):
    dur, inicio, fin, aire, formantes = VOCES[nombre]
    timbre = rng.uniform(.8, 1.17)
    n = int(HZ * dur * rng.uniform(.78, 1.19))
    t = np.arange(n) / HZ
    u = np.arange(n) / n
    vibrato = np.sin(t * rng.uniform(22, 44))
    tono = timbre * (inicio + (fin - inicio) * u + 7 * vibrato)
    fase = np.cumsum(tono * rng.normal(1, .22, n)) / HZ
    pulsos = np.exp(-9 * (fase % 1)) * (1 + .52 * np.sin(np.pi * fase))
    ruido = rng.normal(0, .15, n)
    fuente = pulsos + ruido * (aire + u * .48)
    resultado = .3 * lfilter([1, -1], [1, -.89], fuente)
    for frecuencia, peso in zip(formantes, (2.4, 1, .46)):
        b, a = iirpeak(frecuencia * timbre, rng.uniform(3, 7), fs=HZ)
        resultado += peso * lfilter(b, a, fuente)
    resultado *= np.sin(np.pi * u) ** .63 * (1 + .21 * vibrato)
    resultado *= 1 + .32 * np.sin(t * rng.uniform(9, 20))
    datos = (resultado * (27500 / np.max(np.abs(resultado)))).astype("<i2")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(HZ),
                    "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5",
                    str(DESTINO / f"{nombre}_{indice}.ogg")], input=datos.tobytes(), check=True)


if __name__ == "__main__":
    generador = np.random.default_rng(720)
    for evento in VOCES:
        for numero in range(1, 9):
            voz(evento, numero, generador)
