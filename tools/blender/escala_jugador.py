"""Studs de Godot medidos con tests/medidas_isla.gd a 60 Hz. Un metro en studs."""
M = 1 / .31
H, R, H_CAM = 5.961683, .85, 6.115972
MOTO_ANCHO, MOTO_LARGO, MOTO_ALTO = 2.13394, 6.609862, 3.942793
H_EN_MOTO = .184569 + 5.857382  # desde el plano de apoyo
PUERTA = max(.55*H, 2*R+.40*M), 1.20*H
DOBLE = 1.10*H, 1.30*H
PORTON = max(2.6*M, 2.2*MOTO_ANCHO), max(2.5*M, 1.35*H_EN_MOTO)
MANILLA = BARANDA = .55*H
CASA, OFICINA, NAVE = 1.8*H, 2.1*H, 3*H
ANTEPECHO, VENTANA = .50*H, .62*H
HUELLA, ESCALON = .17*H, .10*H
MESA, ASIENTO, BANCO = .42*H, .25*H, .5*H
AUTO = H, .8*H, 2.5*H
ACERA, BORDILLO = 1.05*H, .08*H
MURO, MARCO, VUELO = .22*M, .072*M, .08*M
CIMIENTO = 2*M

# La geometría CC0 se almacena normalizada. El orden en Blender es X, profundidad, alto.
def cotas_prop(nombre):
    return {
        'sedan': (AUTO[0], AUTO[2], AUTO[1]),
        'camioneta': (AUTO[0], AUTO[2], AUTO[1]*1.13),
        'furgon': (AUTO[0], AUTO[2], AUTO[1]*1.35),
        'mesa': (4.6, 2.4, MESA), 'banco': (8., 3., BANCO),
        'cama': (4.6, 7., ASIENTO),
    }.get(nombre)
