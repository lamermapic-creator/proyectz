"""Genera mapas PBR originales y periódicos. Requiere NumPy y Pillow."""
from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 256
OUTPUT = Path(__file__).resolve().parents[1] / "assets/pbr"
BIKE_OUTPUT = OUTPUT.parents[1] / "animaciones/blender/moto/texturas"
BIKE = {
    "Petroleo": ("146475", .27, "pintura"),
    "Marfil": ("ffe6b6", .32, "pintura"),
    "Ambar": ("ff9a19", .34, "pintura"),
    "Cromo": ("c7d1d2", .25, "acero"),
    "Pavonado": ("393f42", .38, "acero"),
    "Goma": ("18191a", .78, "goma"),
    "Cuero": ("352e2b", .58, "cuero"),
    "Hierro": ("777e82", .46, "acero"),
}


def save(name, data, directory=OUTPUT):
    Image.fromarray(np.uint8(np.clip(data, 0, 1) * 255 + .5)).save(directory / f"{name}.png")


def noise(rng, width, height):
    grid = rng.random((height, width))
    x = np.arange(SIZE) * width / SIZE
    y = np.arange(SIZE) * height / SIZE
    ix, iy = x.astype(int), y.astype(int)
    fx, fy = x - ix, y - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    stripe = grid[:, ix] * (1 - fx) + grid[:, (ix + 1) % width] * fx
    return stripe[iy] * (1 - fy[:, None]) + stripe[(iy + 1) % height] * fy[:, None]


def generate():
    OUTPUT.mkdir(exist_ok=True, parents=True)
    BIKE_OUTPUT.mkdir(exist_ok=True, parents=True)
    rng = np.random.default_rng(732)
    variations = [
        ("asfalto", 92, 70, .55, .91), ("hormigon", 64, 69, .32, .86),
        ("ladrillo", 55, 48, .48, .83), ("madera", 62, 5, .44, .69),
        ("baldosa", 21, 23, .15, .53), ("metal", 28, 5, .20, .49),
        ("tierra", 64, 43, .52, .92), ("pintura", 72, 70, .18, .30),
        ("acero", 98, 7, .24, .38), ("goma", 72, 72, .42, .78),
        ("cuero", 44, 57, .43, .58),
    ]
    surfaces = {}
    for name, width, height, strength, roughness in variations:
        coarse = noise(rng, 7, 6) - .5
        detail = noise(rng, width, height) - .5
        fine = noise(rng, 127, 113) - .5
        relief = strength * (.76 * detail + .24 * fine)
        tone = .86 + .22 * coarse + .52 * relief
        rough = roughness + .16 * coarse + .27 * relief
        surfaces[name] = (tone, relief, rough, roughness)
        if name in ("pintura", "acero", "goma", "cuero"):
            dx = np.roll(relief, -1, axis=1) - np.roll(relief, 1, axis=1)
            dy = np.roll(relief, -1, axis=0) - np.roll(relief, 1, axis=0)
            normals = np.stack((-dx, dy, np.ones_like(dx)), axis=-1)
            normals /= np.linalg.norm(normals, axis=-1, keepdims=True)
            save(f"faro_{name}_normal", .5 + .5 * normals, BIKE_OUTPUT)
        else:
            # R: modulación de color, G: altura, B: rugosidad.
            save(name, np.stack((tone, .5 + relief, rough), axis=-1))
    for name, (color, roughness, family) in BIKE.items():
        tone, _, rough, baseline = surfaces[family]
        rgb = np.array(list(bytes.fromhex(color))) / 255
        save(f"faro_{name}_base", tone[..., None] * rgb, BIKE_OUTPUT)
        save(f"faro_{name}_rough", rough - baseline + roughness, BIKE_OUTPUT)


if __name__ == "__main__":
    generate()
