# Arboleda de la isla

En Godot 4.7.2 abrir `res://escenas/mundo/isla_principal.tscn` y ejecutar con F6. **No marcar Regenerar**. El generador asigna especies a los puntos guardados al montar los 64 sectores. La hierba se carga por proximidad. No se necesitan las fuentes de Blender para jugar.

[Barrio Viejo](capturas/arboleda-patio.png) · [Orilla](capturas/arboleda-agua.png) · [Bosque](capturas/arboleda-bosque.png)

## Fuentes y licencia

Nicholas-3D ([Nicholas01](https://sketchfab.com/Nicholas01)), [Low Poly Tree Scene Free](https://sketchfab.com/3d-models/89daa5e21f0d4f08a59dba0d566e88bd) y [Smooth Rocks Pack](https://sketchfab.com/3d-models/4503b42e55fd4fd4b42f0f18abc43298), ambas obras bajo [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Conservar estos créditos al distribuir los modelos. Se extrajeron piezas, se cambió escala, pivote y material, se deformaron y podaron variantes y se añadió viento en Godot. El segundo paquete está enlazado por el autor en la descripción del primero. Se utilizó la copia GLB de [Objaverse](https://huggingface.co/datasets/allenai/objaverse/resolve/main/glbs/000-077/4503b42e55fd4fd4b42f0f18abc43298.glb) para las dos rocas.

## Auditoría de la escena recibida

Blender 4.3.2 importó 2.712 mallas del GLB de 53.854.892 bytes. El archivo no contiene arbustos independientes ni rocas. La mata ancha se usa como maleza junto a los helechos existentes. No hay atributos de color de vértice. El tronco es geometría opaca. Hojas y hierba son tarjetas UV con textura y recorte alfa. Se conserva MASK a doble cara. El viento usa la altura local de las superficies vegetales, sin animar madera ni piedra.

| Piezas originales | Cantidad | Triángulos por pieza |
|---|---:|---:|
| Bark grande | 14 | 2.775 |
| Leaves grande | 14 | 1.824 |
| Bark pequeño, incluido uno sin copa | 9 | 276 |
| Leaves pequeña | 8 | 1.530 |
| Grass B Low Small | 1.339 | 50 |
| Grass B Low Dense | 1.326 | 80 |
| Ground, excluido | 1 | 4.480 |
| Water, excluido | 1 | 32 |

Imágenes empacadas en orden de índice, tamaños en bytes.

| Uso | Resolución | Tamaños |
|---|---|---|
| Corteza 0–2 | 2048² | 2.974.986 / 1.607.252 / 10.322.145 |
| Pasto 3–4 | 1024² | 431.705 / 256.486 |
| Suelo 5–7 | 1024² | 2.151.985 / 637.164 / 1.923.574 |
| Agua 8 | 1024² | 596 |
| Hojas 9–10 | 1024² | 560.888 / 455.994 |

El agua de origen solo tiene un mapa de metal y rugosidad casi uniforme. Se conserva la absorción exponencial de la isla. A una unidad de espesor la transmisión máxima calculada es de 0,34 %.

## Exportación

En una carpeta **fuera del proyecto**, guardar los dos archivos como `low_poly_tree_scene_free.glb` y `smooth_rocks_pack.glb`. Desde la raíz ejecutar:

```sh
blender -b --python-exit-code 1 -P tools/blender/extraer_arboleda.py -- /ruta/a/paquetes
godot --headless --editor --import
godot --headless --fixed-fps 60 -s tests/biomas_isla.gd
```

Se usa un objeto por GLB con superficies separadas, origen al pie y alturas en unidades de la isla. No se aplicó reducción de polígonos. El recorte del árbol quebrado es intencional.

| Modelo | Altura | Triángulos |
|---|---:|---:|
| ribera_alto, ribera_inclinado | 15 | 4.599 cada uno |
| ribera_medio | 12 | 1.806 |
| ribera_quebrado | 12 | 1.674 |
| arbol_muerto_ribera | 12 | 2.775 |
| pasto_ribera | 0,94 | 50 |
| maleza_ribera | 1,04 | 80 |
| canto_rio | 0,83 | 768 |
| roca_lavada | 2,40 | 1.184 |
