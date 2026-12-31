# Isla de supervivencia

Abrir `res://escenas/mundo/isla_principal.tscn` en Godot 4.7.2 y ejecutar con **F6**. Esperar a que termine la importación inicial de modelos. Las **64 regiones de Terrain3D 1.1.0 ya están horneadas**. No se requiere Blender ni activar una casilla para jugar.

La aparición está en Barrio Viejo. La moto está cinco metros al este y tres al norte. Acercarse y pulsar **F**. Para inspeccionar la isla, pulsar **F7** o **F8** (el editor puede reservar F8 para detener la partida). Usar el ratón para mirar, WASD para volar, E/Q para subir o bajar y Mayús para acelerar. Repetir la tecla de inspección para volver.

[Vista aérea](capturas/isla-aerea.png) · [Aparición en Barrio Viejo](capturas/isla-barrio.png)

## Biomas y rendimiento

La isla abre con la pintura y el bosque guardados. `recursos/terrain_data/isla_assets.tres` registra roca, musgo, barro y asfalto en ese orden. El Auto Shader combina las dos primeras capas según la pendiente y la altitud. El horneado pinta barro hasta 3 m, lo mezcla con musgo hasta 4,5 m y asigna asfalto en las vías y zonas construidas por encima de esa franja.

Cada par en `texturas/mundo/pbr/` contiene albedo RGB con altura en alfa y normal RGB con rugosidad en alfa. La longitud de la normal codifica oclusión. Se conservan los cuatro canales y los mipmaps. La altura del material aporta detalle visual y no desplaza el suelo de Jolt.

`mapa_mascaras.png` corresponde al EXR píxel a píxel. Sumar 1024 a X y Z para obtener columna y fila. Rojo protege vías, puentes y raíles. Verde protege construcciones, accesos y bombeo. Azul marca bosque húmedo y baja hacia cero en los humedales.

`VegetacionMundo` usa 64 sectores de 256 m. Los MultiMesh de arbustos terminan a 140 m, las rocas a 350 m y los árboles a 390–450 m. Desde lejos los pinos pasan a copas de cinco lados sin sombras. Solo el pino alto genera cilindros de capa 1, agrupados por sector. Las sombras, el agua y la niebla requieren medir el rendimiento con la GPU y resolución de destino. Un paso de 16,67 ms corresponde a 60 FPS.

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

La casa del prólogo queda en (-607, 6, 606). El taller de Elena está en (-564, 6, 6). Seguir los raíles hasta el edificio de bombeo cerca de (-394, 6, -170). La boca oculta termina en un cierre provisional. La instalación subterránea no forma parte del blockout. El hospital está en (435, 6, 171). Los tres puentes de este a oeste cruzan en Z = 36, 216 y 396. Desde (-180, 6, -54) sale la carretera de montaña.

## Archivos y regeneración

- `tools/blender/generar_isla.py` crea geometría y mapas con semillas fijas. El plano de diseño es métrico. Se preservan las dimensiones y velocidades propias del jugador y de la moto de Proyecto Z, originalmente en studs.
- `modelos/mundo/` contiene centro_urbano, barrio_viejo, zona_industrial, suburbios_sur, estacion_norte, torres_radio, puentes_carreteras, cantera_oculta y terreno_preview en GLB con sus ajustes de importación. Las mallas -col generan geometría estática en capa 1.
- `texturas/mundo/` incluye isla_heightmap.exr en metros (canal R de 32 bits), isla_heightmap_16bit.png normalizado entre -20 y 180, suelo.png y grano.png.
- `recursos/terrain_data/` contiene isla_meta.json y las regiones .res de 256 × 256. Cada píxel representa un metro. La silueta y los hitos se estimaron a partir de la perspectiva de referencia.
- `scripts/mundo/isla.gd` activa la cámara y selecciona un solo suelo al iniciar. Si faltan regiones, sustituye Terrain3D por la malla de respaldo de menor resolución.
- `shaders/oceano_oscuro.gdshader` comparte nivel entre mar, río y cantera. El agua es visual. Los edificios son volúmenes de prueba sin interiores jugables.

Con el editor cerrado, desde la raíz, estos comandos regeneran los recursos y sustituyen cualquier edición manual del terreno. Se probaron con Blender 4.3.2 y Godot 4.7.2.

```sh
python3 tools/blender/pbr_isla.py
blender --background --python tools/blender/generar_isla.py
blender --background --python tools/blender/generar_vegetacion.py
godot --headless --editor --import
godot --headless -s scripts/mundo/hornear_isla.gd
godot --headless --fixed-fps 60 -s tests/isla_principal.gd
```

La síntesis de materiales utiliza NumPy, SciPy y Pillow. Si cambia la máscara o el relieve, reabrir la escena después del horneado y activar **VegetacionMundo → Regenerar** una vez para reemplazar `recursos/vegetacion_isla.res`. Si falta la caché, el generador calcula las posiciones al abrir. Validar con `godot --headless --fixed-fps 60 -s tests/biomas_isla.gd`. La prueba compara las alturas del EXR con las regiones, comprueba la pintura y repite la distribución.

## Integración opcional con Jugar

Se mantiene el menú actual. Para ofrecer un tercer destino, añadir el botón «Mapa Isla (Blockout)» al selector de mapas de `scripts/ui/menu_principal.gd` y conectar su señal `pressed` a una función que ejecute `_cargar_destino("res://escenas/mundo/isla_principal.tscn", false)`. Conservar ambos destinos actuales, actualizar el foco de teclado y mando y probar `tests/menu_redisenado.gd`.
