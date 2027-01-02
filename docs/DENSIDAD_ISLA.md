# Isla principal · edificios, interiores y expansión

Abrir `escenas/mundo/isla_principal.tscn` en Godot 4.7.2, esperar la importación y pulsar **F6**. La escena contiene los datos de Terrain3D y la distribución vegetal. El nodo Distrito prepara primero las plantas cercanas. No hace falta marcar casillas. La isla sigue siendo una escena de pruebas separada del menú.

## Escala y geometría

Se repitió `tests/medidas_isla.gd` en el punto de aparición. Un stud equivale a 0,31 m. La pose medida dio H = 5,945035 studs, R = 0,85, cámara a 6,115972 y pivote de cabeza a 5,099161. La moto mide 2,133940 × 6,609862 × 3,942793 studs de ancho, largo y alto. La coronilla con el piloto sentado alcanzó 6,037657. El ciclo de reposo cambia la caja visual. Se conservan las cotas superiores medidas de 5,961683 y 6,041951 en `escala_jugador.py`.

| Cota | Studs | Metros |
|---|---:|---:|
| Puerta de casa | 3,279 × 7,154 | 1,016 × 2,218 |
| Doble | 6,558 × 7,750 | 2,033 × 2,403 |
| Portón | 8,387 × 8,157 | 2,600 × 2,529 |
| Antepecho y ancho de vidrio | 2,981 y 3,696 | 0,924 y 1,146 |
| Casa, oficina, nave | 10,731 / 12,520 / 17,885 | 3,327 / 3,881 / 5,544 |
| Escalera, ancho nominal / huella / subida | 4,412 / 1,013 / 0,626 | 1,368 / 0,314 / 0,194 |

Los descansos dividen en dos el desnivel de cada piso. Las rampas de colisión quedan bajo los peldaños. El banco permite salir a la azotea. Las demás torres tienen dos a cuatro plantas sobre el vestíbulo, con la subida restante clausurada. El recuento de plantas habitables excluye los remates sin acceso y las cubiertas. La estación de bombeo conserva la altura especial de la infraestructura que sostiene.

## Cómo funciona

- `catastro.py` y `generar_cascarones.py` producen 20 modelos compartidos. Las cuatro mallas de prólogo, casas A/B y taller se mantienen por separado. Los tejados de las casas tienen dos faldones y un hastial por extremo. Las naves y el taller tienen una sola cubierta. Las seis casas del entorno inicial se separan por ocho studs entre muros.
- `parcelas.py` se ejecuta desde `generar_isla.py`. Registra 187 parcelas, recorta las aceras y comprueba la separación con las ocho instancias fijas. Los patios, marquesinas, surtidores y paradas se agrupan en `patios.glb`. La máscara verde y la caché de vegetación se recalculan a partir de las huellas.
- `generar_mobiliario.py` exporta una biblioteca común de mallas. `generador_interiores.gd` combina función, estado, planta y acabados a partir del nombre y las coordenadas redondeadas. El desempate se hace en el orden estable del catastro antes de cargar muebles. Cambiar el orden de las parcelas puede cambiar los desempates. Las 195 combinaciones se comprueban en toda la isla, incluso a más de 100 m. Las piezas se reutilizan. Los interiores se distinguen por la combinación, sin pretender que cada mueble o plano sea exclusivo.
- El pasillo central reserva al menos 1,10 m fuera del propio vano. La escalera tiene su banda libre. Las mesas y armarios emplean cajas en capa 1. El deterioro pequeño carece de colisión. Los marcadores de Nadia, Elena y Velázquez viven en la planta baja de prólogo, taller y bombeo. No se crean luces dinámicas por habitación.
- `gestor_streaming_interiores.gd` evalúa la distancia horizontal a la cámara en studs convertidos a metros. Hasta 130 m carga los interiores completos, con descarte adicional por distancia de detalles pequeños. Entre 130 y 220 m conserva tabiques. Más allá quedan cascarón y colisión estructural. La salida tiene 6 m de histéresis. Se actualizan hasta dos edificios por fotograma, cuatro al abrir. La cámara libre puede adelantarse a la cola si se teletransporta. Las torres tienen oclusores en los antepechos traseros. Se conservan las aberturas.

## Presupuesto y viabilidad

**El terreno actual mide 634,88 m por lado a la escala del personaje.** Terrain3D 1.1.0 informa de 64 regiones de 256 × 256 muestras, separación 1 stud y un límite de 32 regiones por eje. Son 2.048 studs por lado. La referencia de 4 km es un objetivo de diseño. Pasar de 4 a 16 km por lado multiplicaría el área por 16. Esta entrega conserva el relieve actual.

Las cifras siguientes son proyecciones si se conserva la separación de 0,31 m y la compresión observada de 13.572.255 bytes para las 64 regiones. Se cuenta la última región parcial por eje. La memoria estima 4 bytes de altura, 4 de control y 4 de color con mipmaps de color, unos 13,33 bytes por muestra y copia completa. La subida a VRAM puede requerir otra copia. Se excluyen texturas de materiales, colisiones, objetos y cachés. Los pesos no incluyen historial Git.

| Lado | Muestras por eje | Regiones de 256 por eje | Disco aprox. | Mapas completos por copia | ULP al borde centrado | Trayecto a 50 studs/s |
|---|---:|---:|---:|---:|---:|---:|
| 4 km | 12.904 | 51 | 0,50 GiB | 2,07 GiB | 0,151 mm | 4 min 18 s |
| 8 km | 25.807 | 101 | 2,01 GiB | 8,27 GiB | 0,303 mm | 8 min 36 s |
| 12 km | 38.710 | 152 | 4,52 GiB | 18,60 GiB | 0,605 mm | 12 min 54 s |
| 16 km | 51.613 | 202 | 8,03 GiB | 33,07 GiB | 0,605 mm | 17 min 12 s |

La ULP es la separación de dos coordenadas float32 contiguas en el extremo de un eje. El error acumulado de los contactos de Jolt depende también de la velocidad, los pasos y los márgenes. El trayecto es recto a la velocidad nominal de la moto, sin aceleración, giros ni obstáculos.

**Recomendación**. Probar primero un sector de 4 km, con núcleos densos conectados por bosque, granjas y retenes. A 2 m por muestra (6,4516 studs) y regiones de 256, hacen falta 8, 16, 24 o 32 regiones por eje. En el último caso se ocupa todo el índice del complemento. Reservar mallas locales de precisión para carreteras, entradas y riberas. Cambiar solo el espaciado del EXR actual desalinearía el mapa con las estructuras. Rehacer las máscaras, la circulación y los puntos de interés en coordenadas métricas.

Una ventana futura de 5 × 5 regiones de 256 necesitaría unos 20,8 MiB por copia de mapas, tanto en 4 como en 16 km, si se implementa carga regional y expulsión efectiva. Verificar con un prototipo el coste de actualizar los arrays de Terrain3D. Para terrenos de máxima precisión, dividir en sectores con origen local y probar pasos entre sectores con la moto, los cuerpos de Jolt y los proyectiles. Mantener un anillo de precarga por delante del vehículo. Publicar los datos horneados por zona como paquetes de distribución para evitar conservar gigabytes de revisiones en Git. El código de esta fase descarga interiores. El terreno, las fachadas y sus colisiones siguen residentes y requieren sectorización antes de ampliar.

Medir el percentil 95 de tiempo por fotograma frente al presupuesto de 16,67 ms en la GPU de destino. Las pruebas headless miden memoria de Godot y lógica. Las capturas usan Forward+ con Vulkan por software. Ninguna de las dos pruebas certifica 60 FPS en hardware de juego.

## Pruebas reproducibles

En la carpeta raíz, después de importar el proyecto, ejecutar los siguientes comandos.

```sh
godot --headless --fixed-fps 60 -s tests/densidad_isla.gd
godot --headless --fixed-fps 60 -s tests/interiores_isla.gd
godot --headless --fixed-fps 60 -s tests/mapa_isla.gd
godot --headless --fixed-fps 60 -s tests/biomas_isla.gd
godot --headless --fixed-fps 60 -s tests/isla_principal.gd
godot --resolution 1000x600 --fixed-fps 60 --rendering-method forward_plus -s tests/vistas_densidad.gd
```

En Godot 4.7.2 la prueba de densidad comprobó las 195 entradas con barridos de volumen en capa 1, las cajas de los muebles sólidos y los 156 tramos con sondas de altura y espacio libre. Se condujo una cápsula de radio 0,85 y altura 5,55 por los tres desniveles del banco, usando `move_and_slide`. Las otras escenas se prueban con los controles del personaje en la casa del prólogo y la moto en el taller y los tres puentes. Los barridos automatizados no equivalen a recorrer manualmente cada habitación con todas las posturas.

Lectura headless con la cola de interiores vaciada en cada punto. El conteo de objetos incluye la escena y recursos cargados. Las mallas interiores incluyen revestimientos y tabiques. Los valores de memoria son los que comunica Godot, sin un dispositivo gráfico real.

| Posición | Completos | Tabiques | Solo exterior | Mallas interiores | Objetos | Memoria estática MiB |
|---|---:|---:|---:|---:|---:|---:|
| Prólogo | 70 | 47 | 78 | 920 | 16.736 | 554,6 |
| Centro este | 67 | 28 | 100 | 1.136 | 17.360 | 556,9 |
| Taller | 38 | 83 | 74 | 654 | 16.271 | 554,4 |
| Centro oeste | 59 | 103 | 33 | 1.163 | 17.803 | 558,0 |
| Central norte | 9 | 49 | 137 | 319 | 15.118 | 551,6 |
| Cima | 1 | 9 | 185 | 41 | 14.110 | 549,2 |
| Fuera de la isla | 0 | 0 | 195 | 0 | 13.935 | 548,8 |

Para repetir las vistas se instancia la escena jugable con la cámara libre F7, sin interfaz, cuadrícula ni manipuladores. Los PNG se escriben en `user://densidad-*.png`. El apartado de vehículos encuadra el aparcamiento fijo en Z = 25 y acerca el jugador y la moto para comparar proporciones.

## Capturas de la escena jugable

| Casas y barrio | Naves y centro |
|---|---|
| ![Porches separados, hastiales y ventanas](capturas/densidad-casas.png) | ![Naves con cubierta única](capturas/densidad-naves.png) |
| ![Calle de Barrio Viejo](capturas/densidad-barrio.png) | ![Comercios y callejón del Centro Urbano](capturas/densidad-centro.png) |

![Tres coches dañados frente al personaje y la moto](capturas/densidad-carros.png)

| Prólogo y vivienda saqueada | Taller de Elena y clínica |
|---|---|
| ![Radio y ventana tapiada](capturas/densidad-Prologo.png) | ![Banco de herramientas](capturas/densidad-TallerElena.png) |
| ![Vivienda saqueada](capturas/densidad-saqueada.png) | ![Clínica](capturas/densidad-clinica.png) |
