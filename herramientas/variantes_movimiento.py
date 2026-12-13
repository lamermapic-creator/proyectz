"""Añade cuatro mezclas de movimiento por acción a las dos originales CC0."""
from pathlib import Path
import subprocess

SONIDOS = Path(__file__).resolve().parents[1] / "sonidos"
# Segunda capa, duración útil y límite de agudos.
CAPAS = {
    "Cloth": ("Swing", .24, 2100),
    "Prone": ("Cloth", .34, 1600),
    "JumpCloth": ("Cloth", .23, 2000),
    "VaultGrip": ("Cloth", .26, 2600),
    "LedgeGrip": ("FootWood", .21, 2300),
    "PackBuckle": ("Cloth", .25, 4100),
    "PackDrop": ("PackBuckle", .36, 2600),
    "PickupGear": ("Cloth", .26, 3300),
    "BikeMount": ("Cloth", .36, 2400),
    "BikeStand": ("BikeMount", .32, 3800),
}


def mezclar(evento, capa, dur, corte):
    for i, (tono, espera, volumen) in enumerate(
            ((.92, 18, .26), (1.06, 44, .37), (.83, 62, .42), (.96, 27, .31))):
        fondo = SONIDOS / f"{capa}_{1 + i // 2}.ogg"
        base = SONIDOS / f"{evento}_{1 + i % 2}.ogg"
        filtro = (f"[0:a]aresample=44100,asetrate={round(44100 * tono)},aresample=44100,volume=0.78[a];"
                  f"[1:a]aresample=44100,adelay={espera},volume={volumen}[b];"
                  f"[a][b]amix=inputs=2:normalize=0,highpass=f=65,lowpass=f={corte},"
                  f"afade=t=out:st={dur * .72}:d={dur * .28},alimiter=limit=0.9:level=false")
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(base), "-i", str(fondo),
                        "-filter_complex", filtro, "-t", str(dur), "-ac", "1", "-c:a", "libvorbis",
                        "-q:a", "4", str(SONIDOS / f"{evento}_{i + 3}.ogg")], check=True)


if __name__ == "__main__":
    for nombre, parametros in CAPAS.items():
        mezclar(nombre, *parametros)
