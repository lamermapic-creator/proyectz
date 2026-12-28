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


def cells(rng, count):
    """Distancia al grano más próximo y a la junta, con bordes periódicos."""
    y, x = np.indices((SIZE, SIZE)) * (count / SIZE)
    ix, iy = x.astype(int), y.astype(int)
    seeds = rng.uniform(.08, .92, (count, count, 3))
    nearest = np.full_like(x, np.inf)
    second = nearest.copy()
    tone = np.zeros_like(x)
    for off_y in (-1, 0, 1):
        for off_x in (-1, 0, 1):
            cx, cy = ix + off_x, iy + off_y
            sample = seeds[cy % count, cx % count]
            d = np.hypot(cx + sample[..., 0] - x, cy + sample[..., 1] - y)
            tone = np.where(d < nearest, sample[..., 2], tone)
            second = np.minimum(second, np.maximum(nearest, d))
            nearest = np.minimum(nearest, d)
    return nearest, second - nearest, tone - .5


def normal_map(height):
    dx = np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)
    dy = np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    normals = np.stack((-dx, dy, np.ones_like(dx)), axis=-1)
    normals /= np.linalg.norm(normals, axis=-1, keepdims=True)
    return .5 + .5 * normals


def characters(rng):
    y, x = np.indices((SIZE, SIZE)) * (2 * np.pi / SIZE)
    fibre = noise(rng, 117, 108) - .5
    stains = noise(rng, 6, 8) - .5
    weave = np.sin(32 * x) * np.sin(32 * y)
    cloth = .13 * weave + .065 * np.cos(24 * (x - y)) + .09 * fibre
    pore, seam, grain = cells(rng, 43)
    leather = .12 * grain - .18 * np.exp(-seam * 13) + .10 * fibre
    skin = .045 * fibre - .065 * np.exp(-pore * 12)
    worn = np.clip(2.5 * stains + .8 * grain - .23, 0, 1)
    for name, height, dirt in [
        ("lona", cloth, 0), ("lona_usada", cloth, worn),
        ("cuero", leather, 0), ("piel", skin, 0),
        ("piel_enferma", skin - .035 * worn, worn),
        ("caucho", .12 * fibre, 0),
        ("cepillado", .09 * (noise(rng, 9, 121) - .5), 0),
    ]:
        shade = .94 + .38 * height + .085 * stains - .25 * dirt
        roughness = .88 - .38 * height + .12 * fibre + .09 * dirt
        save(name, np.stack((shade, shade, shade, roughness), axis=-1))
        save(name + "_normal", normal_map(height))


def generate():
    OUTPUT.mkdir(exist_ok=True, parents=True)
    BIKE_OUTPUT.mkdir(exist_ok=True, parents=True)
    rng = np.random.default_rng(732)
    characters(rng)
    y, x = np.indices((SIZE, SIZE)) * (2 * np.pi / SIZE)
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
        tint = .10 * coarse
        if name in ("asfalto", "tierra", "cuero"):
            _, gap, grain = cells(rng, 52 if name == "asfalto" else 33)
            crevice = np.exp(-gap * 12)
            relief = .36 * relief + .18 * grain - .18 * crevice
            tint += .28 * grain - .13 * crevice
        elif name in ("hormigon", "ladrillo"):
            pore, _, grain = cells(rng, 34)
            pits = np.clip((.16 - pore) * 9, 0, 1) * (grain + .5)
            relief -= .31 * pits
            tint += .11 * detail - .25 * pits
        elif name == "madera":
            phase = 23 * y + 3 * np.sin(x + 4 * y) + 6 * coarse
            vein = np.sin(phase) + .45 * np.cos(phase * 3)
            relief = .075 * vein + .12 * fine
            tint += .105 * vein
        elif name in ("metal", "acero"):
            brush = noise(rng, 8, 118) - .5
            relief = .13 * brush + .045 * fine
            tint += .14 * brush
        elif name == "pintura":
            tint = .035 * coarse + .045 * fine
            relief *= .44
        tone = .88 + tint + .39 * relief
        rough = roughness + .14 * coarse - .38 * relief
        surfaces[name] = (tone, relief, rough, roughness)
        if name in ("pintura", "acero", "goma", "cuero"):
            save(f"faro_{name}_normal", normal_map(relief), BIKE_OUTPUT)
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
