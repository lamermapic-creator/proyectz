# Isla de supervivencia

Abrir `res://escenas/mundo/isla_principal.tscn` en Godot 4.7.2 y ejecutar con **F6**. Esperar a que termine la importación inicial de modelos. Las **64 regiones de Terrain3D 1.1.0 ya están horneadas**. No se requiere Blender ni activar una casilla para jugar.

El jugador aparece en (-607, 10.6, 634), frente al porche del prólogo en Barrio Viejo. La moto está seis unidades al este y una al sur. Acercarse y pulsar **F**. Para inspeccionar la isla, pulsar **F7** o **F8** (el editor puede reservar F8 para detener la partida). Usar el ratón para mirar, WASD para volar, E/Q para subir o bajar y Mayús para acelerar. Repetir la tecla de inspección para volver.

Ver [densidad, pruebas de Jolt y expansión](DENSIDAD_ISLA.md) para la revisión actual. Las vistas siguientes documentan fases anteriores.

[Vista aérea](capturas/isla-aerea.png) · [Aparición en Barrio Viejo](capturas/isla-barrio.png) · [Interior del prólogo](capturas/isla-casa.png) · [Acceso al taller de Elena](capturas/isla-taller.png)

[Cantera](capturas/isla-revision-cantera.png) · [Torre](capturas/isla-revision-torre.png) · [Bombeo](capturas/isla-revision-portal.png) · [Pavimento](capturas/isla-revision-suelo.png) · [Centro](capturas/isla-revision-centro.png) · [Calle](capturas/isla-revision-calle.png) · [Patio de carga](capturas/isla-revision-patio.png)

## Medición y escala

[Porche](capturas/escala-prologo.png) · [Entrada doble](capturas/escala-centro.png) · [Portón](capturas/escala-taller.png) · [Centro](capturas/escala-calle.png) · [Aceras](capturas/escala-barrio.png)

[Suburbios](capturas/escala-casa.png) · [Cabaña](capturas/escala-refugio.png) · [Contenedores](capturas/escala-muelle.png) · [Patio de carga](capturas/escala-carga.png)

[Montaña](capturas/escala-montana.png) · [Guardarraíl](capturas/escala-curva.png) · [Orilla](capturas/escala-litoral.png) · [Bosque costero](capturas/escala-costa.png)

Godot 4.7.2, 60 pasos por segundo en la isla. El modelo de pie mide **H = 5,961683 studs** de alto. La cápsula del torso mide 2,5 studs y tiene **R = 0,85**. La caja de la cabeza termina a 5,55 sobre el suelo. La cámara al hombro quedó a 6,115972 y el pivote de la cabeza a 5,098974. La envolvente visual de la moto mide **2,133940 de ancho × 6,609862 de largo × 3,942793 de alto**. La coronilla del piloto sentado alcanza 6,041951 sobre el plano de apoyo. Estas medidas varían ligeramente con la animación. La conversión del proyecto es 0,31 m por stud.

| Elemento | Ancho × alto en studs | Ancho × alto en m aprox. |
|---|---:|---:|
| Puerta | 3.2789 × 7.1540 | 1.016 × 2.218 |
| Ventana de casa | 3.6962 × 4.1732 | 1.146 × 1.294 |
| Puerta doble | 6.5579 × 7.7502 | 2.033 × 2.403 |
| Ventana de acceso público | 3.6962 × 4.7693 | 1.146 × 1.478 |
| Portón | 8.3871 × 8.1566 | 2.600 × 2.529 |
| Ventana junto al portón | 3.6962 × 5.1758 | 1.146 × 1.604 |
| Antepecho | 2.9808 | 0.924 |
| Manilla y barandal | 3.2789 | 1.016 |
| Casa | 10.7310 | 3.327 |
| Oficina | 12.5195 | 3.881 |
| Nave | 17.8850 | 5.544 |
| Acera y bordillo | 6.2598 × 0.4769 | 1.941 × 0.148 |
| Mesa | 2.5039 | 0.776 |
| Asiento | 1.4904 | 0.462 |
| Banco de trabajo | 2.9808 | 0.924 |

La altura de ventana es el dintel menos el antepecho. Los vanos se miden desde el suelo terminado. El porche queda a 0,12 studs sobre la parcela y la rampa salva los 0,60 del taller. Los cimientos penetran dos metros. Las casas transitables y el taller tienen paso real. Los edificios de fondo usan hojas cerradas y un núcleo sólido.

Ejecutar `godot --headless --fixed-fps 60 -s tests/medidas_isla.gd` si cambia el modelo. Actualizar `tools/blender/escala_jugador.py` antes de regenerar terreno y edificios. El plano y `recursos/escala_isla.json` se escriben juntos al generar la isla. Las coordenadas del terreno se mantienen en las unidades originales.

Para repetir las vistas de esta revisión ejecutar `godot --resolution 1000x600 --fixed-fps 60 --rendering-method forward_plus -s tests/vistas_escala.gd`. Para ver la cabaña, el muelle, la curva y el litoral, añadir `-- --extras`. Los PNG se guardan en `user://`. La cámara de inspección usa el entorno del juego.

## Biomas y rendimiento

La isla abre con la pintura y el bosque guardados. `recursos/terrain_data/isla_assets.tres` registra roca, musgo, grava costera, asfalto y lodo de humedal en ese orden. El Auto Shader combina las dos primeras capas según la pendiente y la altitud. El horneado diferencia el lodo de tierras bajas y la grava de costa hasta 3 m, lo mezcla con musgo hasta 4,5 m y asigna asfalto en las vías y zonas construidas por encima de esa franja.

Cada par en `texturas/mundo/pbr/` contiene albedo RGB con altura en alfa y normal RGB con rugosidad en alfa. Las normales de Poly Haven se renormalizan después de ajustar su intensidad. Se conservan los cuatro canales y los mipmaps. La altura del material aporta detalle visual y no desplaza el suelo de Jolt.

`mapa_mascaras.png` corresponde al EXR píxel a píxel. Sumar 1024 a X y Z para obtener columna y fila. Rojo protege vías, puentes y raíles. Verde protege construcciones, accesos y bombeo. Azul marca bosque húmedo y baja hacia cero en los humedales.

`VegetacionMundo` usa 64 sectores de 256 m. El pasto y los helechos se generan en subsectores de 32 m, uno por fotograma, hasta 90 m con una transición de 18 m. Los árboles detallados se muestran hasta 255–270 m y las rocas hasta 350 m. Las copas lejanas usan siluetas recortadas que miran a la cámara. Los dos pinos altos y los troncos grandes de la [arboleda](ARBOLEDA.md) generan cilindros en capa 1 por sector. Las tarjetas de follaje, los arbustos y el pasto no tienen colisión. Las sombras, el agua y la niebla requieren medir el rendimiento con la GPU y resolución de destino. Un paso de 16,67 ms corresponde a 60 FPS.

### Escaneos CC0

Consultar [fuentes y preparación](creditos_assets.md) para los nueve pares de `res://texturas/mundo/pbr/`. Conservar sus archivos `.import`, la lista y los identificadores de `recursos/terrain_data/isla_assets.tres`.

| ID y uso | RGB albedo sRGB, alfa altura lineal | RGB normal OpenGL, alfa rugosidad lineal |
|---|---|---|
| 0 · roca | `roca_acantilado_albedo_height.png` | `roca_acantilado_normal_roughness.png` |
| 1 · suelo | `pasto_musgo_albedo_height.png` | `pasto_musgo_normal_roughness.png` |
| 2 · costa | `barro_costa_albedo_height.png` | `barro_costa_normal_roughness.png` |
| 3 · carretera | `tierra_asfalto_roto_albedo_height.png` | `tierra_asfalto_roto_normal_roughness.png` |
| 4 · humedal | `lodo_pantano_albedo_height.png` | `lodo_pantano_normal_roughness.png` |

Los dos pares de hormigón y ladrillo los carga `acabados.gd`.

Para AmbientCG o Poly Haven usar mapas repetibles de 1024 × 1024, RGBA de 8 bits, mismo encuadre y orientación por par. Si solo hay normal DirectX, invertir el verde antes de empaquetar. Usar altura con blanco en las crestas. Si hay oclusión, multiplicar la normal decodificada por la oclusión antes de volver a codificarla. Mantener mipmaps y los cuatro canales. Reimportar los PNG en Godot. No hay que hornear alturas ni regenerar árboles. Evitar ejecutar `pbr_isla.py` después de sustituirlos porque volvería a escribir los PNG procedurales.

Terrain3D proyecta en laderas y aplica variación de baja frecuencia y doble escala en el suelo. El auto shader mezcla roca y musgo. La cantera tiene una mezcla específica de roca y sedimento. El asfalto de puentes y Barrio Viejo usa el mismo par del ID 3. La carretera se reserva en rojo y las construcciones en verde. El generador exige 8 studs adicionales de margen para los árboles, 15 studs respecto a centros de vehículos y 2 studs de margen para las piedras.

## Interiores y controles de edición

Entrar por la puerta abierta frente al inicio. El distrito tiene 195 edificios transitables. Las seis casas de porche se distribuyen alrededor del prólogo, cuatro en Z = 546 y dos en Z = 486. El taller de Elena se abre hacia el sur. Conducir en dirección norte por X = -564 desde Z = 31 para entrar por la rampa. Las fachadas del centro urbano y de los suburbios del sur siguen siendo exteriores.

Los nodos **PobladorProps** y **VegetacionMundo** se inicializan solos. No hay que pulsar nada. Para reconstruir los objetos de carretera en el editor usar **PobladorProps → Regenerar**. El entorno submarino sigue a la cámara activa cuando su coordenada Y baja de cero y restaura el entorno previo al emerger. Con F7 y Q se puede inspeccionar el río sin mover al jugador.

## Coordenadas de referencia

X crece hacia el este, Z hacia el sur, Y es altura. El origen del terreno está centrado. El plano de agua está en Y = 0. En el delta y la cantera se indica la cota sumergida.

| Zona | X | Y | Z |
| --- | ---: | ---: | ---: |
| Centro urbano | 470 | 6 | 126 |
| Barrio Viejo | -637 | 6 | 576 |
| Distrito industrial | -630 | 6 | 36 |
| Suburbios de la Niebla | -120 | 4 | 584 |
| Estación de la cordillera norte | -150 | 180 | -620 |
| Central costera | 566 | 9 | -415 |
| Delta | 140 | -20 | 700 |
| Cantera inundada | -371 | -10 | -323 |

La casa del prólogo queda en (-607, 6, 606). El taller de Elena está en (-564, 6, 6). Seguir los raíles hasta el edificio de bombeo cerca de (-394, 6, -170). La galería ferroviaria tiene 46 studs y termina en una compuerta. Las cinco torres están en el campo `torres` de `isla_meta.json` en orden X, Y de la base, Z y altura de celosía. La instalación subterránea no forma parte del blockout. El hospital está en (435, 6, 171). Los tres puentes de este a oeste cruzan en Z = 36, 216 y 396. Desde (-180, 6, -54) sale la carretera de montaña.

## Archivos y regeneración

- `tools/blender/generar_isla.py` crea geometría y mapas con semillas fijas. El plano usa studs. Se preservan las dimensiones y velocidades propias del jugador y de la moto de Proyecto Z, originalmente en studs.
- `modelos/mundo/` contiene centro_urbano, barrio_viejo, zona_industrial, patios, arquitectura/cascarones, interiores, estacion_norte, torres_radio, puentes_carreteras, cantera_oculta y terreno_preview en GLB con sus ajustes de importación. Las mallas -col generan geometría estática en capa 1.
- `texturas/mundo/` incluye isla_heightmap.exr en studs (canal R de 32 bits), isla_heightmap_16bit.png normalizado entre -20 y 180, suelo.png y grano.png.
- `recursos/terrain_data/` contiene isla_meta.json y las regiones .res de 256 × 256. Cada píxel representa un stud. La silueta y los hitos se estimaron a partir de la perspectiva de referencia.
- `scripts/mundo/isla.gd` activa la cámara y selecciona un solo suelo al iniciar. Si faltan regiones, sustituye Terrain3D por la malla de respaldo de menor resolución.
- `shaders/oceano_oscuro.gdshader` comparte nivel entre mar, río y cantera. El agua es visual. El efecto subacuático no añade natación ni flotación.

Con el editor cerrado, desde la raíz, estos comandos regeneran los recursos y sustituyen cualquier edición manual del terreno. Se probaron con Blender 4.3.2 y Godot 4.7.2.

```sh
# Los escaneos y módulos CC0 ya están preparados. Ver creditos_assets.md.
# Conservar árboles, torres, vehículos y los demás recursos ya aprobados.
blender --background --python tools/blender/generar_isla.py
blender --background --python tools/blender/generar_cascarones.py
blender --background --python tools/blender/generar_mobiliario.py
blender --background --python tools/blender/generar_edificios_interiores.py
godot --headless --editor --import
godot --headless -s scripts/mundo/hornear_isla.gd
godot --headless --fixed-fps 60 -s tests/isla_principal.gd
godot --headless --fixed-fps 60 -s tests/interiores_isla.gd
godot --headless --fixed-fps 60 -s tests/mapa_isla.gd
godot --headless --fixed-fps 60 -s tests/densidad_isla.gd
```

La síntesis de materiales utiliza NumPy, SciPy y Pillow. Si cambia la máscara o el relieve, reabrir la escena después del horneado y activar **VegetacionMundo → Regenerar** una vez para reemplazar `recursos/vegetacion_isla.res`. Si falta la caché, el generador calcula las posiciones al abrir. Validar con `godot --headless --fixed-fps 60 -s tests/biomas_isla.gd`. La prueba compara las alturas del EXR con las regiones, comprueba la pintura y repite la distribución.

## Integración opcional con Jugar

Se mantiene el menú actual. Para ofrecer un tercer destino, añadir el botón «Mapa Isla (Blockout)» al selector de mapas de `scripts/ui/menu_principal.gd` y conectar su señal `pressed` a una función que ejecute `_cargar_destino("res://escenas/mundo/isla_principal.tscn", false)`. Conservar ambos destinos actuales, actualizar el foco de teclado y mando y probar `tests/menu_redisenado.gd`.
