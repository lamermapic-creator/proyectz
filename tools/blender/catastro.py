"""Catálogo en studs. Plantas habitables incluyen el bajo. El ancho de calle es independiente."""
from escala_jugador import *
# ancho, fondo, número de plantas, niveles abiertos, familia, revestimiento
TIPOS={
 'estuco':(19,18,1,1,'casa','Pared'), 'ladrillo':(18,19,1,1,'casa','Ladrillo'),
 'cabana':(17,14,1,1,'casa','Hoja'), 'granja':(23,20,1,1,'casa','Pared'),
 'pareada':(20,21,1,1,'casa','Ladrillo'), 'tienda':(19,22,1,1,'local','Marino'),
 'clinica':(24,23,1,1,'local','Pared'), 'diner':(21,17,1,1,'local','Oxidado'),
 'escuela':(35,23,1,1,'local','Ladrillo'), 'gasolinera':(21,18,1,1,'local','Pared'),
 'control':(13,13,1,1,'casa','Militar'), 'garaje':(16,19,1,1,'local','Chapa'),
 'banco':(32,29,3,3,'torre','Pared'), 'oficinas':(34,30,6,4,'torre','Pared'),
 'apartamentos':(32,31,5,3,'torre','Ladrillo'),'central':(35,32,8,5,'torre','Pared'),
 'nave':(38,46,1,1,'nave','Chapa'), 'hangares':(32,39,1,1,'nave','Oxidado'),
 'taller':(26,31,1,1,'nave','Marino'), 'bombeo':(29,12,1,1,'bomba','Ladrillo'),
}
ALTOS=dict(casa=CASA,local=OFICINA,nave=NAVE,torre=OFICINA,bomba=9.48)
PASO=max(1.1*M,2*R+.55*M)
TRAMO=.74*H
PELDAÑOS=round(OFICINA*.5/ESCALON)
RECORRIDO=PELDAÑOS*HUELLA
def acceso(tipo):
    familia=TIPOS[tipo][4]
    if familia=='nave' or tipo=='garaje':
        return PORTON
    return PUERTA if familia in ('casa','bomba') else DOBLE
