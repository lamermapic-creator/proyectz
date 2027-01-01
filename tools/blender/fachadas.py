"""Fachadas de sección real. Todas las cotas se miden desde la cara superior del forjado."""
from escala_jugador import (H, MURO, VUELO, MARCO, PUERTA, DOBLE, PORTON, MANILLA,
                             ANTEPECHO, VENTANA, M)

ACABADOS = dict(Pared='78776d',Marco='433934',Alfeizar='73726c',Hoja='5d4637',
                VidrioOscuro='15212a',Chapa='614e46',Pizarra='383a3d',Ladrillo='683f31',
                Marino='334951',Militar='484c3a',Oxidado='733829',Bordillo='696862')

def materiales(bpy, lista):
    for nombre, rgb in ACABADOS.items():
        m=bpy.data.materials.new(nombre)
        m.diffuse_color=tuple((int(rgb[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
        m.roughness=.18 if nombre=='VidrioOscuro' else .83
        lista.append(m)

def uv_metricas(data):
    # Proyección por polígono con la vertical alineada a la pendiente del tejado.
    from mathutils import Vector
    data.update()
    uv=data.uv_layers.new(name='Metros')
    for cara in data.polygons:
        n=cara.normal
        u=Vector((-n.y,n.x,0)).normalized() if abs(n.z)<.999 else Vector((1,0,0))
        v=n.cross(u)
        for i in cara.loop_indices:
            p=data.vertices[data.loops[i].vertex_index].co
            uv.data[i].uv=(p.dot(u)/M,p.dot(v)/M)

def frente(caja, ancho, alto, puerta=PUERTA, abierto=False, pared='Pared', tapiar=False):
    """caja(u, profundidad, base, ancho, fondo, alto, material, colisión).
    Eje normal positivo hacia la calle. El plano exterior del muro es cero.
    """
    t=MURO
    f=MARCO
    dintel=puerta[1]
    acceso=puerta[0]
    # Paneles sólidos entre vanos, sin planos superpuestos.
    huecos=[]
    if acceso:
        huecos.append((0,acceso,0))
        espacio=(ancho-acceso)/2
        if espacio>VENTANA+3*f:
            for signo in (-1,1):
                n=max(1,int(espacio/(VENTANA+H*.28)))
                for i in range(n):
                    huecos.append((signo*(acceso/2+(i+.5)*espacio/n),VENTANA,ANTEPECHO))
    else:
        n=max(1,int(ancho/(VENTANA+H*.3)))
        huecos=[((i+.5)*ancho/n-ancho/2,VENTANA,ANTEPECHO) for i in range(n)]
    borde=-ancho/2
    for x,w,y in sorted(huecos):
        izq=x-w/2
        caja((izq+borde)/2,-t/2,0,izq-borde,t,dintel,pared,True)
        borde=x+w/2
        if y:
            caja(x,-t/2,0,w,t,y,pared,True)
            caja(x,VUELO/2,y-f,w+2*f,VUELO,f,'Alfeizar',False)
            caja(x,-.14*M,y,w,.04*M,dintel-y,'VidrioOscuro',True)
            caja(x,-.08*M,y,.14,.22,dintel-y,'Marco',False)
            caja(x,-.08*M,y+.62*(dintel-y),w,.23,.13,'Marco',False)
            if tapiar and x<0:
                for j in range(2):
                    caja(x,.23,y+.65+j*.78,w+.65,.18,.47,'Hoja',False)
        elif not abierto:
            hojas=2 if w>=DOBLE[0] else 1
            for i in range(hojas):
                centro=x-w/2+(i+.5)*w/hojas
                caja(centro,-.15*M,0,w/hojas,.14,dintel,'Chapa' if w>DOBLE[0] else 'Hoja',True)
                caja(centro+(1 if i==0 else -1)*(w/hojas/2-.35),-.24,MANILLA,.35,.4,.12,'Marco',False)
            if hojas==2:
                caja(x,-.26,0,.16,.25,dintel,'Marco',False)
        for s in [-1,1]:
            caja(x+s*(w+f)/2,-.07,y,f,.46,dintel-y,'Marco',False)
        caja(x,-.07,dintel,w+2*f,.46,f,'Marco',False)
    caja((borde+ancho/2)/2,-t/2,0,ancho/2-borde,t,dintel,pared,True)
    caja(0,-t/2,dintel,ancho,t,alto-dintel,pared,True)
