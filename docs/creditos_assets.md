# Isla principal · Recursos externos de esta revisión

Los originales de las tablas de Poly Haven y OpenGameArt se publicaron bajo [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Las adaptaciones se distribuyen sin los paquetes originales. Los [árboles anteriores](ARBOLEDA.md) conservan sus propios créditos y materiales.

## Vehículos dañados aportados por el equipo

Los cuatro originales llegaron adjuntos al encargo. El remitente no indicó autoría ni licencia externa. Estos modelos quedan fuera de las tablas CC0. Antes de distribuirlos por separado o fuera del proyecto hay que confirmar los derechos con quien los aportó.

| Archivo en `modelos/mundo/props/vehiculos/` | Triángulos de entrada | Visibles finales | Imágenes de entrada, todas 1K | Bytes del GLB final |
|---|---:|---:|---:|---:|
| carro_danado.glb | 7.643 | 7.619 | 13 | 2.377.960 |
| compacto_desguazado.glb | 7.848 | 7.824 | 13 | 2.289.920 |
| auto_azul_abandonado.glb | 7.376 | 7.352 | 13 | 2.242.556 |
| carrojodido.glb | 7.164 | 7.140 | 15 | 2.643.400 |

La tabla cuenta los triángulos importados por Blender 4.3.2. Para la camioneta el índice bruto del GLB describe una cara adicional tanto antes como después de la conversión. La inspección encontró seis mallas visibles y dos volúmenes de colisión por archivo. Se conservaron las caras visibles, las UV y los atlas. Los 24 triángulos retirados eran exclusivamente las dos cajas originales. El poblador crea una caja por coche en capa 1. El capó forma parte del frontal y las ruedas están agrupadas con sus detalles. En la camioneta se pueden ocultar ambas puertas juntas. Los otros tres coches integran las puertas en la carrocería.

`python3 tools/blender/preparar_vehiculos.py CARPETA` lee las cuatro fuentes desde un directorio externo con NumPy y Pillow. Ajusta el origen al apoyo, transforma las normales según el cambio de escala, conserva el color base a 1.024 × 1.024 y empaqueta los mapas auxiliares a 512 × 512. Se usan las superficies originales de caucho, acero, ópticas y vidrio. Godot importa las imágenes dentro de cada escena. El poblador alterna azul marino, verde, blanco grisáceo, óxido y carbón en la pintura y simula una rueda baja en una de cada tres instancias. El sedán y los otros dos vehículos del Car Kit permanecen como biblioteca histórica, fuera del poblador.

## Poly Haven

[Licencia del catálogo](https://polyhaven.com/license). Mapas 1K con MD5 verificado contra la API. En una carpeta externa guardar los JPG como `<id>_<canal>.jpg` para Diffuse, nor_gl, Rough y Displacement. Ejecutar `python3 tools/blender/empaquetar_cc0.py CARPETA` con NumPy, Pillow y SciPy para generar los pares de albedo/altura y normal/rugosidad en `texturas/mundo/pbr`. El panorama HDR 1K va en `texturas/mundo/hdri`.

| Original | Autoría | Destino | Licencia |
|---|---|---|---|
| [Roof Tiles 14](https://polyhaven.com/a/roof_tiles_14) | Rob Tuytel | `teja_pizarra` | CC0 |
| [Rusty Corrugated Iron](https://polyhaven.com/a/rusty_corrugated_iron) | Charlotte Baglioni | `chapa_oxidada` | CC0 |
| [Withered Grass](https://polyhaven.com/a/withered_grass) | Charlotte Baglioni | `pasto_musgo` | CC0 |
| [Brown Mud 02](https://polyhaven.com/a/brown_mud_02) | Rob Tuytel | `lodo_pantano` | CC0 |
| [Gravelly Sand](https://polyhaven.com/a/gravelly_sand) | Dario Barresi | `barro_costa` | CC0 |
| [Dark Rock 02](https://polyhaven.com/a/dark_rock_02) | Amal Kumar | `roca_acantilado` | CC0 |
| [Aerial Asphalt 01](https://polyhaven.com/a/aerial_asphalt_01) | Rob Tuytel | `tierra_asfalto_roto` | CC0 |
| [Wet Mossy Concrete Wall](https://polyhaven.com/a/wet_mossy_concrete_wall) | Dario Barresi | `hormigon_humedo` | CC0 |
| [Brick Wall 003](https://polyhaven.com/a/brick_wall_003) | Rob Tuytel, Dimitrios Savva | `ladrillo_viejo` | CC0 |
| [Kloofendal Overcast (Pure Sky)](https://polyhaven.com/a/kloofendal_overcast_puresky) | Greg Zaal | `cielo_cubierto.hdr` | CC0 |

## OpenGameArt · modelos

Descomprimir cada archivo en `CARPETA/<slug>-kit/` donde slug es el último segmento de la URL de la ficha. Ejecutar `blender -b --python-exit-code 1 -P tools/blender/preparar_cc0.py -- CARPETA`. Los OBJ de tuberías y muebles y los GLB restantes se normalizan al pie, con paleta por vértice y pátina en Godot. Los nombres a la derecha de cada flecha corresponden a los GLB en `modelos/mundo/arquitectura` o `modelos/mundo/props`.

| Paquete | Autor | Original → módulo | Licencia |
|---|---|---|---|
| [Car Kit](https://opengameart.org/content/car-kit) | kenney | `sedan` → `sedan`, `truck` → `camioneta`, `van` → `furgon`, `debris-bumper` → `restos` | CC0 |
| [City Kit (Commercial)](https://opengameart.org/content/city-kit-commercial) | kenney | `building-skyscraper-a` → `centro_a`, `building-skyscraper-b` → `centro_b`, `building-skyscraper-d` → `centro_c`, `building-f` → `oficinas` | CC0 |
| [City Kit (Industrial)](https://opengameart.org/content/city-kit-industrial) | kenney | `building-b` → `nave`, `building-i` → `galpon`, `detail-tank-large` → `silo`, `water-tower` → `deposito`, `chimney-basic` → `chimenea`, `shipping-container-b` → `contenedor` | CC0 |
| [City Kit (Roads)](https://opengameart.org/content/city-kit-roads) | kenney | `light-curved` → `farola`, `construction-barrier` → `baliza`, `electricity-pole` → `poste` | CC0 |
| [City Kit (Suburban)](https://opengameart.org/content/city-kit-suburban) | kenney | `building-type-b` → `casa_a`, `building-type-j` → `casa_b`, `building-type-q` → `casa_c`, `building-type-e` → `casa_d` | CC0 |
| [Furniture Kit](https://opengameart.org/content/furniture-kit) | kenney | `table` → `mesa`, `bookcaseOpen` → `estante`, `bedSingle` → `cama` | CC0 |
| [Modular low-poly pipes](https://opengameart.org/content/modular-low-poly-pipes) | yanbu | `Pipe2-1` → `tubo`, `Pipe3-2` → `union` | CC0 |
| [Nature Kit](https://opengameart.org/content/nature-kit) | kenney | `rock_largeA` → `piedra_a`, `rock_largeC` → `piedra_b`, `rock_largeF` → `piedra_c` | CC0 |
| [Survival Kit](https://opengameart.org/content/survival-kit) | kenney | `tree-log` → `tronco`, `barrel` → `barril`, `fence` → `valla`, `workbench` → `banco`, `resource-planks` → `tablones` | CC0 |
| [Train Kit](https://opengameart.org/content/train-kit) | kenney | `railroad-straight` → `via`, `train-carriage-tank-large` → `cisterna` | CC0 |

Las casas, oficinas, naves y contenedores del catálogo se conservan como fuentes históricas. Las fachadas y contenedores en uso se construyen a escala en Blender.

La celosía de radio, los guardarrieles y el cuerpo de las barreras de hormigón son geometría propia. Las piezas de Kenney complementan esas estructuras. El taller conserva el volumen transitable del proyecto.

## OpenGameArt · ambiente

Fragmentos mono con filtrado, nivelado y fundido cruzado en `sonidos/mundo`. El sonido de bombeo simula maquinaria con una grabación filtrada.

| Grabación | Cuenta | Uso | Licencia |
|---|---|---|---|
| [Mild Wind Background Noise](https://opengameart.org/content/mild-wind-background-noise) | bashar3a | viento.ogg | CC0 |
| [Beach Ocean Waves](https://opengameart.org/content/beach-ocean-waves) | qubodup | oleaje.ogg (primer FLAC, jasinski) | CC0 |
| [underwater or space engine rumble](https://opengameart.org/content/underwater-or-space-engine-rumble) | gmason | bombeo.ogg (primer OGG) | CC0 |
| [windy ambient noise](https://opengameart.org/content/windy-ambient-noise) | some-weirdo | Evaluado y descartado | CC0 |
| [Low Rumbling](https://opengameart.org/content/low-rumbling) | musheran | Evaluado y descartado | CC0 |
