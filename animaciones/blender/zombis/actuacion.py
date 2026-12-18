"""Poses de los seis clips R15. Las distancias están en studs y los giros en grados."""
from math import acos, atan2, cos, degrees, hypot, pi, sin, tau
from mathutils import Vector


def tramo(u, a, b):
    x = min(1, max(0, (u - a) / (b - a)))
    return x*x*(3 - 2*x)


def pierna(avance, altura, talon):
    # Inversa en el plano sagital para muslo de 1.30 y pantorrilla de 1.25.
    # El tobillo se coloca bajo la rodilla durante el apoyo.
    d = min(2.549, max(.051, hypot(avance, altura)))
    rodilla = acos((d*d - 1.30**2 - 1.25**2) / (2 * 1.30 * 1.25))
    cadera = atan2(avance, altura) + atan2(1.25*sin(rodilla), 1.30 + 1.25*cos(rodilla))
    return degrees(cadera), -degrees(rodilla), degrees(rodilla-cadera) + talon


def pose(clip, u, joint, index):
    # Repartir el lado dominante y la rigidez del hombro entre las doce variantes.
    lado = -1 if joint.startswith('Left') else 1
    dominante = (-1, 1)[index % 2]
    rigido = lado == dominante
    fase = tau*u
    aire = sin(fase)
    peso = cos(fase)
    caida = (5 + index % 4 * 2) * dominante
    paso = clip in ('caminar', 'perseguir')
    carrera = clip == 'perseguir'
    raiz = Vector((.047*peso, -.064+.024*aire, 0))
    cintura = [-14 + 2.4*aire, 4*peso, -caida*.38 + 2*peso]
    cuello = [8 + 2*sin(fase-.52), 7*sin(fase-.37), caida + 2*aire]
    hombro = [23 if rigido else 9, -lado*6, lado*(11+2*aire)]
    codo = [19 + 6*sin(fase-.39) if rigido else 10 + 4*aire, 0, 0]
    mano = [-11 + 5*sin(fase-.79), 0, -lado*6]
    giro = 0
    avance, elevacion, talon = (.15 if rigido else -.15), 0, 0

    if paso:
        # Apoyo a velocidad constante y recobro en arco con entrada y salida
        # tangentes al apoyo. El talón solo gira en la fase libre.
        x = (u + (.5 if lado == 1 else 0)) % 1
        apoyo = .43 if carrera else .61
        largo = .73 if carrera else .515
        onda = cos(tau*(x - apoyo*.5))
        balance = cos(2*fase - .45)
        raiz.x = -.042 * cos(fase - pi*apoyo)
        raiz.y = (-.18 if carrera else -.109) - (.089 if carrera else .046)*balance
        avance = largo*(1-2*x/apoyo)
        if x > apoyo:
            v = (x-apoyo)/(1-apoyo)
            arco = sin(pi*v)**2
            avance += (2*largo/apoyo)*tramo(v,0,1)
            elevacion = (.73 if carrera else .295)*arco*(1+.21*sin(tau*v))
            talon = (-32 if carrera else -18)*sin(tau*v)*arco
        cintura = [(-25 if carrera else -17) - 2*balance, -9*cos(fase), -caida*.4 + 4*aire]
        cuello = [13 + 2*cos(2*fase-.91), 6*cos(fase-.36), caida - 4*sin(fase-.48)]
        braceo = cos(tau*x-.19)
        hombro[0] = (48 if carrera else 24) - (21 if rigido else 34)*braceo
        hombro[2] += lado*4*onda
        codo[0] = (42 if carrera else 22) - 12*cos(tau*x-.58)
        mano[0] = -16 + 9*cos(tau*x-.85)
    elif clip == 'atacar':
        carga = tramo(u,0,.31) - tramo(u,.31,.56)
        golpe = tramo(u,.29,.53) - tramo(u,.58,1)
        brazo = tramo(u,.15,.49) - tramo(u,.57,.95)
        garra = tramo(u,.32,.61) - tramo(u,.66,1)
        cintura[0] += 13*carga - 26*golpe
        cintura[1] += dominante*(21*carga - 29*golpe)
        cuello[0] += 16*garra - 8*carga
        raiz.z += .15*carga - .28*golpe
        avance += raiz.z
        raiz.y -= .16*carga + .075*golpe
        hombro[0] += (96 if rigido else 75)*brazo
        hombro[2] += lado*(24*carga - 9*garra)
        codo[0] += 29*carga - 9*golpe
        mano[0] += 24*garra
    elif clip == 'herido':
        impacto = tramo(u,0,.13) - tramo(u,.19,.89)
        latigo = tramo(u,.046,.21) - tramo(u,.23,.75)
        cede = tramo(u,.1,.33) - tramo(u,.36,1)
        cintura[0] += 32*impacto - 12*cede
        cintura[2] -= dominante*19*impacto
        cuello[0] -= 25*latigo
        cuello[1] += dominante*19*latigo
        hombro[0] -= 28*latigo
        hombro[2] += lado*25*cede
        raiz.y -= .29*cede
        raiz.z += .21*impacto
        avance += raiz.z
    elif clip == 'morir':
        hunde = tramo(u,.04,.37) - tramo(u,.40,.74)
        cae = tramo(u,.22,.73)
        rebote = tramo(u,.73,.79) - tramo(u,.79,.93)
        giro = 90*cae - 6*rebote
        raiz.y = -.064 - .74*hunde - 2.62*cae + .078*rebote
        raiz.z = 2.37*cae
        cintura = [-14*(1-cae) - 21*hunde + 3*rebote, 0, 0]
        cuello = [8*(1-cae) + 12*rebote, 31*dominante*cae, 0]
        hombro = [18*(1-cae) + 34*hunde, 0, lado*(12+27*cae)]
        codo[0] = 15+34*hunde
    angulos = pierna(avance, 2.55 + raiz.y - elevacion, talon)
    if clip == 'morir':
        angulos = (14 + 38*hunde - 14*cae, -27 - 59*hunde + 27*cae, 13 + 10*hunde - 13*cae)
    if joint == 'Root':
        return (giro,0,0), raiz
    rotaciones = {'Waist':cintura, 'Neck':cuello, 'Shoulder':hombro,
                  'Elbow':codo, 'Wrist':mano, 'Hip':(angulos[0],0,0),
                  'Knee':(angulos[1],0,0), 'Ankle':(angulos[2],0,0)}
    return rotaciones[joint.removeprefix('Left').removeprefix('Right')], Vector((0,0,0))
