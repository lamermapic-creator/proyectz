# Barrio del Canal

![Puente de la Rambla entre el centro y el puerto](capturas/barrio-riberas.jpg)

En **Jugar → Barrio del Canal** elige **Mapa libre** para explorar o **Sobrevivir** para buscar tres suministros y escapar por la ronda norte. Ambos modos utilizan el mismo barrio de 1.020 × 1.040 studs, unos 316 × 322 m a escala del juego. Hay 28 zombis al comenzar la partida y cinco motos. El norte apunta hacia −Z.

## Primera vuelta en moto

La [Faro](MODELO_MOTO.md) más próxima está a la derecha y un poco detrás del punto de inicio. Pulsa F desde un costado. Sigue por el carril central de la aduana y gira a la derecha al llegar al primer cruce. Pasarás bajo los arcos rojos del puente central. La calle llega al bulevar del Astillero, entre las grúas del puerto.

![Curvas del Astillero en el puerto](capturas/barrio-astillero.jpg)

| Recorrido | Referencia en el plano |
| --- | --- |
| Ronda exterior | Cuatro curvas de radio 130 y dos rectas de 688 y dos de 700 studs. La vuelta completa mide unos 1,11 km. |
| Bulevar del Astillero | Entre Z −240 y 240. La calzada se desplaza hasta 42 studs a cada lado de X 328. |
| Cinco puentes | Cruzan de X 97 a 131, en Z −480, −240, 0, 240 y 480. |
| Paseos del canal | Los senderos recorren ambas orillas. Hay escaleras a nivel del agua en cada tramo. |
| Motos | En coordenadas (X, Z) están en (7, 80), (−192, −156), (236, 160), (436, −295) y (−108, 389). |

![Trazado de la ronda y depósitos junto al parque](capturas/barrio-ronda.jpg)

## Interiores y objetivo

Los 16 edificios rotulados ofrecen equipo y dos salidas. Hay cuatro distribuciones interiores. Las demás fachadas residenciales, los depósitos y las torres delimitan las manzanas. Las naves abiertas del puerto y las marquesinas de las estaciones se pueden atravesar.

| Distribución | Puntos de interés | Local principal (X, Z) |
| --- | --- | --- |
| Mercado | Estantes y almacén tras la mampara | Mercado de la Rambla (−50, 60) |
| Clínica | Recepción, armario y dos camillas | Clínica del Canal (39, 60) |
| Taller | Banco de trabajo, repuestos y altillo accesible | Taller del Dique 3 (189, −60) |
| Vivienda | Sala, comedor y dormitorio | Residencias Norte (−150, −180) |

En **Sobrevivir**, recoge con F los suministros del mercado, el taller y las residencias. El marcador señala el suministro más cercano y, al final, la salida en (0, −475). Los cuatro botiquines y las seis cajas de munición de los locales principales están disponibles en ambos modos y se contabilizan por separado. En Mapa libre, al morir aparece el resumen de tiempo y zombis eliminados, con Reintentar y Menú.

## Geometría y navegación

`escenas/barrio_canal.tscn` contiene el jugador y el entorno. `scripts/nivel/barrio_canal.gd` monta las parcelas, agrupa las piezas por material y reutiliza la misma malla base. Las marcas curvas son bandas sobre la calzada. Cada orilla tiene un asfalto continuo y los cinco tableros de los puentes están en la misma rasante.

La malla de navegación está en `assets/canal/navegacion.res`. Se valida con una firma de los sólidos antes de colocar zombis y vehículos. Si falta o cambia, el director vuelve a calcularla al entrar. Después de modificar colisiones, regenerar el recurso y guardarlo en el mismo commit. El generador escribe en un archivo temporal y lo renombra cuando ha terminado.

```sh
godot --headless -s herramientas/hornear_canal.gd
godot --headless --fixed-fps 60 -s tests/recorrido_canal.gd
godot --headless --fixed-fps 60 -s tests/barrio_interiores.gd
godot --headless --fixed-fps 60 -s tests/sobrevivir_barrio.gd
godot --headless --fixed-fps 60 -s tests/vista_luz.gd
```

El atrezzo de mostrador procede de `assets/canal/atrezzo.glb`. Para regenerarlo, ejecutar `blender -b -t 2 --python animaciones/blender/canal/atrezzo.py` desde la raíz. El ciclo día/noche de `scripts/nivel/ciclo_dia_noche.gd` conserva 15 minutos reales de día y 15 de noche, con ocho fases lunares.

## Agua y calidad gráfica

![Comparación del contorno del personaje antes y después del ajuste](capturas/agua-contorno.jpg)

Izquierda, shader anterior. Derecha, refracción limitada a muestras bajo el agua. La espuma del cauce y las estelas se calculan por separado del contorno de los personajes.

El Canal tiene una zona de vadeo poco profunda. El shader y el volumen de agua usan las mismas ondas y la misma corriente. La profundidad regula la resistencia para el jugador, los zombis y la moto. Los cuerpos rígidos reciben empuje y arrastre según cuánto se sumergen. Al entrar, su masa y velocidad regulan el frenado y las salpicaduras. Los casquillos pierden velocidad dentro del agua y los disparos se atenúan hasta detenerse. El shader lee el color y la profundidad de la escena, refracta el fondo y dibuja reflejos, luz enfocada en el fondo, espuma y estelas. Las pruebas se ejecutan con `godot --headless --fixed-fps 60 -s tests/agua_canal.gd`.


Al moverse un objeto, el agua levanta una cresta delante y dibuja una estela en V. Los tramos conservan el rumbo con el que se formaron, se desplazan con la corriente y desaparecen gradualmente. Un cuerpo rectangular que gira deja una estela de otro ancho porque cambia su perfil frente al agua. La deformación de la superficie y la espuma se calculan en el shader. El empuje y el arrastre de los cuerpos usan la profundidad del canal. El shader conserva hasta 22 tramos visibles simultáneos, contando los cuerpos que siguen en movimiento.

[Estela de un cuerpo al girar](capturas/estela-canal.jpg).


La entrada por salto produce una depresión y una cresta radial. Las gotas se levantan según la velocidad de entrada y vuelven a caer con gravedad y arrastre. El vadeo normal desplaza la superficie con poca espuma. Cada paso en agua poco profunda puede levantar unas gotas.

[Comparación del vadeo y la caída tras un salto](capturas/vadeo-y-salto.jpg).

- En el juego, abre **Opciones → Calidad gráfica → Alta** para usar escala 3D del 100 %, MSAA 2×, sombras de 4096 y SSAO en los renderizadores compatibles. **Media** conserva la resolución y los reflejos del agua con un coste menor. **Baja** sustituye el reflejo de la escena por el del cielo.
- En el editor, selecciona **Forward+** en el selector de renderizador, arriba a la derecha, si la GPU admite Vulkan o Direct3D 12. **Compatibility** permite usar el agua en equipos con OpenGL y conserva los efectos principales.
- En **Ajustes del proyecto → Rendering → Anti Aliasing**, MSAA 4× puede ayudar con bordes en una GPU con margen. El menú del juego aplica su propio ajuste de MSAA al arrancar. Para que 4× afecte al juego, cambia el perfil Alta en `scripts/ui/opciones.gd`.
- Los reflejos del agua usan su propio shader. **SSR** del entorno no es un requisito para verlos.


## Vista sumergida y dispersión

La cámara bajo la superficie activa una pasada de absorción y neblina en función de la distancia visible en el agua. Por encima de ella se mantiene la refracción del fondo. Las dos vistas consultan hasta ocho nubes de tinte con las mismas posiciones y concentraciones. Las gotas interceptan primero la superficie del canal si la alcanzan antes que una pared o el lecho. Si la gota llega primero a un sólido, deja una marca o se suma a la más cercana. El tinte se amplía, se desplaza con la corriente y se atenúa durante 13 segundos. `tests/agua_canal.gd` comprueba la entrada desde el aire, los impactos sumergidos y la desaparición del tinte.

[Vista desde arriba y bajo la superficie](capturas/sangre-disuelta.jpg).


## Piscina de la Zona de pruebas

Desde el punto de inicio, ve a la izquierda y un poco hacia atrás. El cartel **PRUEBAS DE AGUA** queda junto a los escalones. Puedes entrar por la zona somera, caminar hacia el fondo o saltar desde la plataforma. Es el mismo sistema de agua que usa el Canal, con una corriente nula y una superficie de fondo más tranquila.

Los pies desplazan la superficie mientras se mueven, al apoyarse y al caer. El campo de agua calcula cómo viaja la perturbación entre puntos vecinos. Las ondas reflejan en los bordes físicos y se amortiguan en el borde móvil del campo. La cuadrícula de 64 × 64 cubre la piscina y sigue a la cámara en el Canal. La altura y los reflejos se interpolan entre los pasos de simulación. La moto y los cuerpos que se desplazan sobre la superficie conservan sus estelas continuas. Ejecuta `godot --headless --fixed-fps 60 -s tests/piscina_pruebas.gd` para verificar los apoyos, el rebote y la disipación.

[Ver la piscina en la Zona de pruebas](capturas/piscina-pruebas.jpg).


Al salir de la piscina o del Canal, solo gotean las piezas que estuvieron bajo la superficie. Las botas y la ropa pierden agua a ritmos distintos. La simulación conserva la velocidad lateral de las gotas al caminar y termina cuando las piezas se secan.


En la piscina y el Canal, **C** para agacharse y **Z** para acostarse funcionan si la boca queda por encima de la superficie. Los escalones someros permiten ambas posturas. En el fondo de la piscina puedes ir agachado, y al entrar en agua más profunda el personaje se incorpora si tiene espacio.
