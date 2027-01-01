# Isla de supervivencia

Abrir `res://escenas/mundo/isla_principal.tscn` en Godot 4.7.2 y ejecutar con **F6**. Esperar a que termine la importación inicial de modelos. Las **64 regiones de Terrain3D 1.1.0 ya están horneadas**. No se requiere Blender ni activar una casilla para jugar.

El jugador aparece en (-607, 10.6, 634), frente al porche del prólogo en Barrio Viejo. La moto está seis unidades al este y tres al norte. Acercarse y pulsar **F**. Para inspeccionar la isla, pulsar **F7** o **F8** (el editor puede reservar F8 para detener la partida). Usar el ratón para mirar, WASD para volar, E/Q para subir o bajar y Mayús para acelerar. Repetir la tecla de inspección para volver.

[Vista aérea](capturas/isla-aerea.png) · [Aparición en Barrio Viejo](capturas/isla-barrio.png) · [Interior del prólogo](capturas/isla-casa.png) · [Acceso al taller de Elena](capturas/isla-taller.png)

[Cantera](capturas/isla-revision-cantera.png) · [Torre](capturas/isla-revision-torre.png) · [Bombeo](capturas/isla-revision-portal.png) · [Pavimento](capturas/isla-revision-suelo.png) · [Centro](capturas/isla-revision-centro.png) · [Calle](capturas/isla-revision-calle.png) · [Patio de carga](capturas/isla-revision-patio.png)

### Reproducir la revisión visual

Las siete vistas de revisión muestran la [integración CC0](creditos_assets.md) del commit `216e839`. Para repetir el recorrido desde la raíz del proyecto, usar una sesión gráfica con Vulkan o D3D12 y ejecutar

```sh
godot --audio-driver Dummy --resolution 900x540 --fixed-fps 60 --rendering-method forward_plus -s tests/capturas_isla.gd
```

El script activa la cámara de inspección, guarda las imágenes en `user://capturas_isla/` e imprime la ruta local. Revisar los PNG antes de copiarlos a `docs/capturas/`. El paso de tiempo fijo sirve para comparar vistas y no mide el rendimiento de la GPU.

## Biomas y rendimiento

La isla abre con la pintura y el bosque guardados. `recursos/terrain_data/isla_assets.tres` registra roca, musgo, grava costera, asfalto y lodo de humedal en ese orden. El Auto Shader combina las dos primeras capas según la pendiente y la altitud. El horneado diferencia el lodo de tierras bajas y la grava de costa hasta 3 m, lo mezcla con musgo hasta 4,5 m y asigna asfalto en las vías y zonas construidas por encima de esa franja.

Cada par en `texturas/mundo/pbr/` contiene albedo RGB con altura en alfa y normal RGB con rugosidad en alfa. Las normales de Poly Haven se renormalizan después de ajustar su intensidad. Se conservan los cuatro canales y los mipmaps. La altura del material aporta detalle visual y no desplaza el suelo de Jolt.

`mapa_mascaras.png` corresponde al EXR píxel a píxel. Sumar 1024 a X y Z para obtener columna y fila. Rojo protege vías, puentes y raíles. Verde protege construcciones, accesos y bombeo. Azul marca bosque húmedo y baja hacia cero en los humedales.

`VegetacionMundo` usa 64 sectores de 256 m. El pasto y los helechos se generan en subsectores de 32 m, uno por fotograma, hasta 90 m con una transición de 18 m. Los árboles detallados se muestran hasta 255–270 m y las rocas hasta 350 m. Las copas lejanas usan siluetas recortadas que miran a la cámara. Los dos pinos altos y los troncos grandes de la [arboleda](ARBOLEDA.md) generan cilindros en capa 1 por sector. Las tarjetas de follaje, los arbustos y el pasto no tienen colisión. Las sombras, el agua y la niebla requieren medir el rendimiento con la GPU y resolución de destino. Un paso de 16,67 ms corresponde a 60 FPS.

### Escaneos CC0

Consultar [fuentes y preparación](creditos_assets.md) para los siete pares de `res://texturas/mundo/pbr/`. Conservar sus archivos `.import`, la lista y los identificadores de `recursos/terrain_data/isla_assets.tres`.

| ID y uso | RGB albedo sRGB, alfa altura lineal | RGB normal OpenGL, alfa rugosidad lineal |
|---|---|---|
| 0 · roca | `roca_acantilado_albedo_height.png` | `roca_acantilado_normal_roughness.png` |
| 1 · suelo | `pasto_musgo_albedo_height.png` | `pasto_musgo_normal_roughness.png` |
| 2 · costa | `barro_costa_albedo_height.png` | `barro_costa_normal_roughness.png` |
| 3 · carretera | `tierra_asfalto_roto_albedo_height.png` | `tierra_asfalto_roto_normal_roughness.png` |
| 4 · humedal | `lodo_pantano_albedo_height.png` | `lodo_pantano_normal_roughness.png` |

Los dos pares de hormigón y ladrillo los carga `acabados.gd`.

Para AmbientCG o Poly Haven usar mapas repetibles de 1024 × 1024, RGBA de 8 bits, mismo encuadre y orientación por par. Si solo hay normal DirectX, invertir el verde antes de empaquetar. Usar altura con blanco en las crestas. Si hay oclusión, multiplicar la normal decodificada por la oclusión antes de volver a codificarla. Mantener mipmaps y los cuatro canales. Reimportar los PNG en Godot. No hay que hornear alturas ni regenerar árboles. Evitar ejecutar `pbr_isla.py` después de sustituirlos porque volvería a escribir los PNG procedurales.

Terrain3D proyecta en laderas y aplica variación de baja frecuencia y doble escala en el suelo. El auto shader mezcla roca y musgo. La cantera tiene una mezcla específica de roca y sedimento. El asfalto de puentes y Barrio Viejo usa el mismo par del ID 3. La carretera se reserva en rojo y las construcciones en verde. El generador exige 5 m adicionales de margen para los árboles, 12 m respecto a centros de vehículos y 2 m de margen para las piedras.

## Interiores y controles de edición

Entrar por la puerta abierta frente al inicio. Hay otras seis casas transitables, cuatro en Z = 546 y dos en Z = 486. El taller de Elena se abre hacia el sur. Conducir en dirección norte por X = -564 desde Z = 31 para entrar por la rampa. Las fachadas del centro urbano y de los suburbios del sur siguen siendo exteriores.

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

La casa del prólogo queda en (-607, 6, 606). El taller de Elena está en (-564, 6, 6). Seguir los raíles hasta el edificio de bombeo cerca de (-394, 6, -170). La galería ferroviaria tiene 46 m y termina en una compuerta. Las cinco torres están en el campo `torres` de `isla_meta.json` en orden X, Y de la base, Z y altura de celosía. La instalación subterránea no forma parte del blockout. El hospital está en (435, 6, 171). Los tres puentes de este a oeste cruzan en Z = 36, 216 y 396. Desde (-180, 6, -54) sale la carretera de montaña.

## Archivos y regeneración

- `tools/blender/generar_isla.py` crea geometría y mapas con semillas fijas. El plano de diseño es métrico. Se preservan las dimensiones y velocidades propias del jugador y de la moto de Proyecto Z, originalmente en studs.
- `modelos/mundo/` contiene centro_urbano, barrio_viejo, zona_industrial, suburbios_sur, estacion_norte, torres_radio, puentes_carreteras, cantera_oculta y terreno_preview en GLB con sus ajustes de importación. Las mallas -col generan geometría estática en capa 1.
- `texturas/mundo/` incluye isla_heightmap.exr en metros (canal R de 32 bits), isla_heightmap_16bit.png normalizado entre -20 y 180, suelo.png y grano.png.
- `recursos/terrain_data/` contiene isla_meta.json y las regiones .res de 256 × 256. Cada píxel representa un metro. La silueta y los hitos se estimaron a partir de la perspectiva de referencia.
- `scripts/mundo/isla.gd` activa la cámara y selecciona un solo suelo al iniciar. Si faltan regiones, sustituye Terrain3D por la malla de respaldo de menor resolución.
- `shaders/oceano_oscuro.gdshader` comparte nivel entre mar, río y cantera. El agua es visual. El efecto subacuático no añade natación ni flotación.

Con el editor cerrado, desde la raíz, estos comandos regeneran los recursos y sustituyen cualquier edición manual del terreno. Se probaron con Blender 4.3.2 y Godot 4.7.2.

```sh
# Los escaneos y módulos CC0 ya están preparados. Ver creditos_assets.md.
python3 tools/blender/texturas_vegetacion.py
blender --background --python tools/blender/generar_isla.py
blender --background --python tools/blender/generar_vegetacion.py
blender --background --python tools/blender/generar_props.py
blender --background --python tools/blender/generar_edificios_interiores.py
godot --headless --editor --import
godot --headless -s scripts/mundo/hornear_isla.gd
godot --headless --fixed-fps 60 -s tests/isla_principal.gd
godot --headless --fixed-fps 60 -s tests/interiores_isla.gd
godot --headless --fixed-fps 60 -s tests/mapa_isla.gd
```

La síntesis de materiales utiliza NumPy, SciPy y Pillow. Si cambia la máscara o el relieve, reabrir la escena después del horneado y activar **VegetacionMundo → Regenerar** una vez para reemplazar `recursos/vegetacion_isla.res`. Si falta la caché, el generador calcula las posiciones al abrir. Validar con `godot --headless --fixed-fps 60 -s tests/biomas_isla.gd`. La prueba compara las alturas del EXR con las regiones, comprueba la pintura y repite la distribución.

## Integración opcional con Jugar

Se mantiene el menú actual. Para ofrecer un tercer destino, añadir el botón «Mapa Isla (Blockout)» al selector de mapas de `scripts/ui/menu_principal.gd` y conectar su señal `pressed` a una función que ejecute `_cargar_destino("res://escenas/mundo/isla_principal.tscn", false)`. Conservar ambos destinos actuales, actualizar el foco de teclado y mando y probar `tests/menu_redisenado.gd`.
