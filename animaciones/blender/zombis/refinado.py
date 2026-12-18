"""v8: bloques limpios según las referencias del usuario, sin pliegues superpuestos."""
import bpy
from rostro import esculpir
from deterioro import aplicar as deteriorar


def aplicar(ns,index,spec):
    ident,_,shirt,pants,kind=spec
    # Rehacer solo el arte: se conservan los quince vacíos y sus centros R15.
    for piece in ns['vacios'].values():
        for ob in list(piece.children):
            bpy.data.objects.remove(ob,do_unlink=True)
    box=ns['caja']
    skin=[(155,183,167),(160,183,181),(169,184,162),(160,176,158)][index%4]
    boot=(35,38,40)
    # Paleta plana, con los tres ejemplos como anclas de color.
    if ident=='granjero': shirt,pants=(191,157,62),(73,105,132)
    if ident=='repartidor': shirt,pants=(173,70,66),(73,105,139)
    if ident=='vagabundo': shirt,pants=(103,90,77),(88,81,67)
    for part,(size,pos) in ns['PIEZAS'].items():
        category=part.replace('Left','').replace('Right','')
        color=skin if category in ['Head','LowerArm','Hand'] else pants if category in ['LowerTorso','UpperLeg','LowerLeg'] else boot if category=='Foot' else shirt
        ob=box(part,'Cuerpo_'+part,pos,size,color,'Skin' if color==skin else 'Fabric')
        if part=='Head':
            ob.name='Craneo'
            esculpir(ob,ns,index,skin,ident)
    # Rostros en relieve mínimo. La mirada lechosa queda bajo la ceja,
    # ligeramente torcida hacia el lado de la lesión.
    H='Head'; T='UpperTorso'; L='LowerTorso'
    metal=(164,161,139); hueso=(215,208,169); rojo=(126,42,36)
    pelo=[(48,37,33),(62,42,36),(61,55,48),(93,56,39),(31,32,38),(59,52,47),
          (117,64,37),(45,40,39),(52,38,27),(93,91,84),(76,65,53),(57,53,47)][index]
    sombra=tuple(int(v*.62) for v in shirt)
    cuero=(54,45,40) if index%2 else (33,36,41)
    lado=(-1,1)[index%2]
    for s in (-1,1):
        alto=.068 if s==lado else .085
        box(H,'Ojo',(s*.153,2.073,-.396),(.139,alto,.015),(213,210,165),'Eye')
        box(H,'Iris',(s*.148+.014*lado,2.075,-.406),(.048,.054,.008),(94,114,97),'Eye')
        box(H,'Ceja',(s*.155,2.153+.012*s*lado,-.404),(.184,.036,.032),pelo,'Hair',(0,0,s*(12 if s==lado else 5)))
        box(H,'Oreja',(s*.365,2.02,.015),(.052,.145,.093),skin,'Skin')
    box(H,'Nariz',(0,1.995,-.418),(.066,.092,.059),skin,'Skin')
    alto=.065+.022*(index%4)
    # Rostro.gd localiza la mandíbula por el nombre del material original.
    boca=box(H,'Boca',(0,1.818,-.395),(.225,alto,.013),(64,33,32),'Skin')
    boca.data.materials[0].name="Skin_6f4034"
    for i in range(4):
        if i!=(index%5):
            box(H,'Diente',(-.078+i*.052,1.8+alto/2,-.416),(.043,.034,.032),hueso,'Skin')
    box(H,'Mordida',(.114*lado,1.787,-.395),(.045,.095,.01),rojo,'Skin')
    box(H,'Sangre',(.114*lado,1.715,-.394),(.021,.054,.009),rojo,'Skin')
    if kind not in ('obra','bombero','gorra','peto','policia','capucha'):
        box(H,'Cabello',(0,2.399,.0),(.734,.164,.81),pelo,'Hair')
        box(H,'Nuca',(0,2.19,.37),(.738,.37,.091),pelo,'Hair')
        for s in (-1,1):
            box(H,'Sien',(s*.349,2.228,.062),(.045,.215,.624),pelo,'Hair')
        for i in range(3):
            h=(.055,.113,.076)[(i+index)%3]
            box(H,'Flequillo',((i-1)*.179*lado,2.327-h/2,-.403),(.18,h,.049),pelo,'Hair')
        if kind in ('medico','mochila'):
            box(H,'Coleta',(0,2.22,.516),(.356,.35,.29),pelo,'Hair')
    if kind in ('mono','peto','capucha','camisa'):
        box(H,'Barba',(0,1.653,-.378),(.67,.131,.079),pelo,'Hair')
        for s in (-1,1):
            box(H,'Patilla',(s*.29,1.804,-.39),(.114,.224,.044),pelo,'Hair')
    # Los puños, la suela y el cinturón siguen a su propio segmento.
    for s,prefix in [(-1,'Left'),(1,'Right')]:
        box(prefix+'Hand','Pulgar',(s*.754,-.78,-.028),(.068,.139,.112),skin,'Skin')
        for i in range(3):
            box(prefix+'Hand','DivisionDedos',(s*.92-.07+i*.07,-.94,-.111),(.006,.10,.003),tuple(int(c*.79) for c in skin),'Skin')
        box(prefix+'UpperArm','Ribete',(s*.92,.427,0),(.394,.115,.432),sombra)
        box(prefix+'Foot','Suela',(s*.33,-3.06,-.18),(.476,.082,1.018),(22,23,27),'Rubber')
        box(prefix+'Foot','Puntera',(s*.33,-2.92,-.58),(.47,.221,.217),cuero,'Leather')
        box(prefix+'LowerLeg','Botin',(s*.33,-2.651,0),(.46,.31,.494),cuero,'Leather')
        if kind in ('bombero','obra'):
            for miembro,y,tam in [('UpperArm',.68,.4),('LowerLeg',-2.31,.46)]:
                box(prefix+miembro,'Reflectante',(s*.92 if miembro=='UpperArm' else s*.33,y,0),(tam,.105,tam+.04),hueso)
        if kind in ('bombero','policia','mono','mochila'):
            box(prefix+'UpperLeg','Cargo',(s*.593,-.935,0),(.13,.486,.417),pants)
            box(prefix+'UpperLeg','CierreCargo',(s*.61,-.753,0),(.122,.103,.436),cuero)
    if kind!='paciente':
        box(L,'Cinturon',(0,.11,0),(1.246,.138,.71),cuero,'Leather')
        box(L,'Hebilla',(0,.11,-.367),(.24,.119,.047),metal,'Metal')
    # Equipo de cada oficio, con silueta legible también desde atrás.
    if kind in ('gorra','policia','mono'):
        gorra=cuero if kind=='mono' else shirt
        box(H,'Gorra',(0,2.416,.0),(.759,.213,.83),gorra)
        box(H,'Visera',(0,2.331,-.507),(.749,.049,.327),gorra)
        box(H,'Distintivo',(0,2.426,-.422),(.21,.097,.025),hueso)
    if kind in ('medico','camisa','corbata','mono'):
        for s in (-1,1):
            box(T,'Cuello',(s*.161,1.44,-.391),(.16,.296,.064),sombra,rot=(0,0,-s*36))
        box(T,'Bolsillo',(-.379,1.034,-.381),(.352,.32,.038),sombra)
        for i in range(3):
            box(T,'Boton',(0,.46+i*.25,-.385),(.052,.052,.035),metal)
    if kind=='medico':
        box(T,'Tarjeta',(.349,1.092,-.404),(.265,.314,.035),hueso)
        for w,h,z in [(.159,.061,-.425),(.061,.159,-.426)]:
            box(T,'Cruz',(.349,1.092,z),(w,h,.01),rojo)
        for i in range(2):
            box(T,'Boligrafo',(-.43+i*.08,1.215,-.38),(.038,.17,.016),[rojo,metal][i])
    if kind=='camisa':
        for x in [-.58,-.215,.215,.58]:
            box(T,'Cuadro',(x,.89,-.372),(.057,1.37,.006),sombra)
        for y in [.54,.92,1.30]:
            box(T,'Cuadro',(0,y,-.376),(1.42,.046,.006),sombra)
    if kind=='mono':
        for y in (.83,.964):
            box(T,'Banda',(.36,y,-.39),(.665,.085,.024),(212,144,68))
        box(L,'Herramientas',(-.506,-.016,-.401),(.318,.35,.203),cuero)
    if kind=='policia':
        box(T,'Chaleco',(0,.88,0),(1.242,1.158,.858),(32,39,48))
        box(T,'Placa',(-.34,1.186,-.449),(.18,.197,.046),(202,166,79),'Metal')
        box(T,'Radio',(.402,1.151,-.488),(.212,.342,.154),cuero)
        box(T,'Antena',(.462,1.452,-.487),(.036,.32,.045),cuero)
        for x in [-.39,0,.39]:
            box(T,'Bolsa',(x,.618,-.486),(.308,.406,.168),shirt)
    if kind in ('mochila','gorra'):
        color=(197,100,39) if kind=='mochila' else (156,57,49)
        box(T,'Mochila',(0,.932,.602),(1.19,1.254,.51),color)
        box(T,'BolsilloTrasero',(0,.713,.895),(.98,.552,.145),sombra)
        for x in [-.448,.448]:
            box(T,'Correa',(x,.909,-.394),(.132,1.326,.062),cuero)
            box(T,'Tensor',(x,.753,-.427),(.158,.102,.026),metal,'Metal')
        if kind=='mochila':
            box(T,'Esterilla',(0,1.593,.636),(1.49,.297,.324),pants)
        else:
            box(T,'Franja',(0,1.113,-.373),(1.417,.128,.009),hueso)
    if kind=='paciente':
        box('LeftLowerArm','Pulsera',(-.92,-.47,0),(.358,.091,.399),hueso)
        for x in [-.57,-.38,-.19,0,.19,.38,.57]:
            box(T,'Raya',(x,.89,-.373),(.041,1.379,.008),(81,123,126))
    if kind=='corbata':
        box(T,'Nudo',(0,1.397,-.427),(.163,.145,.065),rojo)
        box(T,'Corbata',(.06,.893,-.421),(.129,.893,.054),rojo,rot=(0,0,8))
        for s in (-1,1):
            box(H,'Montura',(s*.153,2.132,-.429),(.248,.026,.027),cuero)
            box(H,'PatillaGafas',(s*.357,2.122,-.216),(.031,.031,.451),cuero)
        box(H,'Puente',(0,2.097,-.445),(.093,.025,.033),cuero)
    if kind=='capucha':
        box(H,'Gorro',(0,2.41,0),(.792,.313,.841),sombra)
        box(H,'Vuelta',(0,2.283,0),(.816,.115,.866),pants)
        box(T,'Capucha',(0,1.388,.414),(1.089,.533,.39),sombra)
        box(T,'Bufanda',(0,1.489,0),(1.18,.195,.839),(131,64,45))
        box(T,'BufandaPunta',(.39,1.026,-.407),(.264,.84,.073),(131,64,45))
    if kind in ('obra','bombero'):
        color=(225,170,42) if kind=='obra' else (156,49,36)
        box(H,'Casco',(0,2.465,.024),(.822,.279,.895),color)
        box(H,'Ala',(0,2.337,.022),(.97,.055,1.109),color)
        box(H,'Cresta',(0,2.609,.034),(.123,.091,.796),color)
        box(H,'Frente',(0,2.46,-.448),(.236,.164,.065),hueso)
        for x in [-.438,.438]:
            box(T,'Reflectante',(x,.893,0),(.143,1.358,.761),hueso)
        box(T,'Reflectante',(0,.61,0),(1.436,.144,.78),hueso)
        if kind=='bombero':
            for x in (-.24,.24):
                box(T,'Botella',(x,.956,.543),(.338,1.104,.36),metal)
            box(T,'Sujecion',(0,.989,.72),(.902,.201,.068),cuero)
    if kind=='peto':
        box(H,'Sombrero',(0,2.49,.03),(.76,.28,.81),(165,132,83))
        box(H,'Cinta',(0,2.411,.03),(.777,.093,.828),cuero)
        box(H,'AlaSombrero',(0,2.34,-.03),(1.09,.064,1.12),(196,155,89))
        box(T,'Peto',(0,.707,-.383),(1.044,.946,.034),pants)
        for x in [-.452,.452]:
            box(T,'Tirante',(x,1.312,-.383),(.139,.521,.028),pants)
            box(T,'Hebilla',(x,1.144,-.414),(.122,.089,.031),metal,'Metal')
    frontal=-.442 if kind=='policia' else -.406
    deteriorar(ns,index,spec,frontal)
