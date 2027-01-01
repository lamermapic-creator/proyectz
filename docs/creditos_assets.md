# Isla principal · Recursos externos de esta revisión

Todos los originales de las tablas se publicaron bajo [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Las adaptaciones se distribuyen sin los paquetes originales. Los [árboles anteriores](ARBOLEDA.md) conservan sus propios créditos y materiales.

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
