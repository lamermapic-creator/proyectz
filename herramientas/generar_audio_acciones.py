"""Genera variantes breves de foley a partir de las grabaciones CC0 del proyecto."""
from pathlib import Path
import subprocess

SONIDOS = Path(__file__).resolve().parents[1] / "sonidos"
# Dos grabaciones, duración, velocidad, filtro pasaaltos y pasabajos.
ACCIONES = {
    "FootGrass": ("Step_1", "Step_3", .25, .88, 75, 1050),
    "FootWood": ("Step_7", "Land_2", .22, 1.11, 105, 3200),
    "FootMetal": ("Shell_2", "Shell_4", .19, .79, 140, 4600),
    "Cloth": ("Draw_1", "Swing_2", .27, .86, 160, 1800),
    "Prone": ("BodyFall_2", "Land_2", .30, 1.13, 90, 1350),
    "JumpCloth": ("Swing_1", "Swing_2", .25, .88, 150, 1500),
    "VaultGrip": ("Step_5", "Land_1", .25, 1.18, 115, 2650),
    "LedgeGrip": ("Step_3", "Land_2", .19, 1.37, 120, 2700),
    "PackBuckle": ("ReloadPistol_1", "Draw_1", .24, 1.27, 240, 3400),
    "PackDrop": ("BodyFall_1", "BodyFall_2", .32, 1.24, 65, 1450),
    "PickupGear": ("Draw_1", "Pump_1", .20, 1.28, 175, 3200),
    "BikeMount": ("BodyFall_1", "Draw_1", .33, 1.20, 105, 1900),
    "BikeStand": ("Bolt_1", "Shell_1", .23, .77, 130, 4900),
    "BikeSwitch": ("Empty_1", "Shell_3", .11, 1.18, 260, 3700),
    "BikeClunk": ("Blunt_2", "Crash_2", .26, .91, 65, 2600),
    "UiTick": ("Empty_1", "Shell_2", .079, 1.53, 420, 3800),
    "UiOpen": ("Draw_1", "ReloadPistol_1", .15, 1.26, 240, 2500),
    "UiClose": ("Draw_1", "Bolt_1", .16, .83, 190, 2400),
    "Sever": ("Flesh_1", "Blade_2", .27, .75, 75, 2550),
}

for evento, (a, b, duracion, velocidad, hp, lp) in ACCIONES.items():
    for indice, origen in enumerate((a, b), 1):
        tono = velocidad * (0.96 if indice == 1 else 1.05)
        filtro = (
            f"aresample=44100,asetrate={round(44100 * tono)},aresample=44100,"
            f"highpass=f={hp},lowpass=f={lp},"
            f"afade=t=out:st={duracion * 0.7}:d={duracion * 0.3}"
        )
        subprocess.run(
            ["ffmpeg", "-loglevel", "error", "-y", "-i", str(SONIDOS / f"{origen}.ogg"),
             "-af", filtro, "-t", str(duracion), "-ac", "1", "-c:a", "libvorbis", "-q:a", "3",
             str(SONIDOS / f"{evento}_{indice}.ogg")],
            check=True,
        )

# Ambiente discreto para zonas exteriores. Síntesis y filtrado, sin descargas.
for nombre, banda, semilla in (("BarrioAmbiente", 370, 9801), ("PruebasAmbiente", 530, 4361)):
    subprocess.run(
        ["ffmpeg", "-loglevel", "error", "-y", "-f", "lavfi", "-i",
         f"anoisesrc=color=pink:amplitude=0.24:sample_rate=44100:seed={semilla}",
         "-af", f"highpass=f=70,lowpass=f={banda},afade=t=in:d=0.25,afade=t=out:st=11.75:d=0.25",
         "-t", "12", "-ac", "1", "-c:a", "libvorbis", "-q:a", "2",
         str(SONIDOS / f"{nombre}.ogg")],
        check=True,
    )
