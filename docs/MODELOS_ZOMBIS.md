# Zombis del Canal · v8

![Las doce variantes en Blender](../animaciones/blender/zombis/catalogo.png)

Las doce variantes comparten las proporciones y los quince segmentos rígidos del superviviente. Se mantiene la dirección de [bloques limpios de v7](MODELOS_LIMPIOS_V7.md), con cráneos cerrados, superficies planas, piel mate y pequeñas salpicaduras cuadradas. Los oficios se distinguen por el equipo, el corte del pelo y los colores. Cada pieza de equipo acompaña al segmento que la sostiene.

## Catálogo

| Id | Rasgos |
|---|---|
| civil | Camisa de cuadros, barba y cuello abierto |
| sanitario | Uniforme verde, tarjeta con cruz, bolígrafos y coleta |
| obrero | Casco amarillo y bandas reflectantes en torso y extremidades |
| mecanico | Gorra oscura, mono azul de doble franja y bolsa de herramientas |
| policia | Chaleco con radio, placa y tres bolsas |
| bombero | Casco rojo, bandas reflectantes y dos botellas en la espalda |
| excursionista | Mochila naranja con esterilla, tirantes y tensores |
| oficinista | Gafas y corbata torcida |
| repartidor | Gorra roja, franja clara en el polo y mochila de reparto |
| paciente | Bata a rayas y pulsera |
| granjero | Sombrero con cinta y peto azul con hebillas |
| vagabundo | Gorro de vuelta, capucha y bufanda larga |

Cada GLB contiene entre 674 y 890 triángulos repartidos en 15 mallas y dos imágenes PNG de 512 × 512 integradas. Hay varias superficies por malla. El número de llamadas de dibujo depende de los materiales. Las cajas de impacto mantienen el tamaño de las piezas del rig. El catálogo JSON registra el tamaño en bytes, el hash SHA-256 y los nombres de los clips.

## Abrir y probar

Abrir `escenas/galeria_zombis.tscn` en Godot 4.7.2 y ejecutar esa escena (F6). Flechas izquierda/derecha:
animación; espacio: pausa; arrastrar con botón izquierdo: órbita; rueda: distancia. Muestra los doce GLB
con sus animaciones exportadas. Esta escena es una vitrina, sin navegación ni IA.

En el juego, `Zombi.variante_visual` admite `aleatorio` (predeterminado), un id de la tabla, o `""`
para el aspecto clásico. El director existente crea variantes automáticamente. Para forzar una variante,
asignar la propiedad **antes de añadir el zombi al árbol**. Las instancias comparten recursos importados.

## Rotura localizada

![Un torso intacto y el hueco abierto por un impacto fuerte](capturas/rotura-zombis.jpg)

Cada segmento tiene un perfil de bloques calculado a partir de sus mallas y materiales. Los zombis conservan las mallas originales hasta que un impacto rompe un segmento. En ese punto se dibujan los bloques restantes, con caras interiores visibles donde se desprendieron celdas. Un máximo de 64 bloques sueltos simultáneos tienen física. El contorno roto viaja con el rig y la colisión de los disparos usa los bloques restantes. Los cuerpos del ragdoll conservan sus colisionadores de contacto con el suelo.

Regenerar con `blender -b -t 2 --python animaciones/blender/gore/bloques_zombis.py` desde la raíz. Verificar con `godot --headless --fixed-fps 60 -s tests/rotura_zombis.gd`.

## Movimiento

![Marcha del sanitario](../animaciones/blender/zombis/caminar.gif)

Los archivos de Blender contienen seis pistas NLA a 24 fotogramas por segundo. Al abrirlos se ve `reposo`. Para editar otro movimiento, silenciar la pista de reposo y activar la deseada en los pivotes. Los ángulos del cuello y el lado dominante del brazo dependen de la variante.

| Clip | Fotogramas | Movimiento |
|---|---:|---|
| reposo | 72 | Respiración, transferencia de peso y mirada retrasada |
| caminar | 48 | Apoyo durante el 61 % del ciclo de cada pierna |
| perseguir | 28 | Apoyo durante el 43 %, fase aérea y recuperación del talón |
| atacar | 32 | Carga de un hombro, extensión, cierre de muñeca y recuperación |
| herido | 22 | Impacto, reacción tardía de la cabeza y flexión de piernas |
| morir | 48 | Las rodillas ceden antes de caer de espaldas |

Los tres primeros ciclos cierran en la pose inicial. Caminar y perseguir se reproducen en el sitio. La cinemática inversa resuelve la flexión de la rodilla según la altura de la cadera y el recorrido del tobillo. La caída incluye desplazamiento local de la raíz para la galería.

Durante una partida, `RigPersonaje` utiliza las mallas y el controlador procedural del juego dirige las articulaciones. La galería reproduce los clips exportados. El combate y el ragdoll siguen sus propios tiempos. Para la expresión facial en Godot, conservar el prefijo `Eye_` y el nombre de material de boca `Skin_6f4034`.

## Fuentes y regeneración

Las fuentes están en `animaciones/blender/zombis/`. El generador reutiliza las primitivas y dimensiones de `personaje/personaje.py` y lee los pivotes de `RigPersonaje.MOTORES`. Editar el vestuario y los rasgos en `refinado.py`, las texturas en `rostro.py` y `deterioro.py`, y la actuación en `actuacion.py`. Regenerar sobrescribe los doce archivos de Blender, sus GLB y el catálogo JSON.

Desde la raíz del proyecto, con Blender 4.3.2 y Python 3, ejecutar

```bash
blender -b -t 2 -P animaciones/blender/zombis/generar.py
python3 animaciones/blender/zombis/validar.py
blender -b -t 2 -P animaciones/blender/zombis/render_catalogo.py
blender -b -t 2 -P animaciones/blender/zombis/render_animacion.py -- --detalle
blender -b -t 2 -P animaciones/blender/zombis/render_animacion.py
convert -delay 17 -loop 0 /tmp/zombis-preview/??.png animaciones/blender/zombis/caminar.gif
```

El último comando necesita ImageMagick. El validador lee los bytes de cada GLB, comprueba hashes, texturas, normales planas, geometría, duración y continuidad de los ciclos. Para verificar la importación y el contrato de daño y derribo con Godot 4.7.2, ejecutar

```bash
godot --headless --path . --import
godot --headless --path . -s res://tests/modelos_zombis.gd
```
