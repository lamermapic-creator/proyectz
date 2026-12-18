# Senda

La moto combina cinco conjuntos modelados en Blender con los mecanismos del juego. El archivo editable está en `animaciones/blender/moto/Senda.blend`. El archivo que distribuye Godot es `assets/moto/senda.glb` y contiene 32 736 triángulos antes de generar los niveles de detalle. Las piezas repetidas comparten datos en el fuente. Para exportar se evalúan los modificadores de bisel y normales y se agrupan las superficies por material y mecanismo.

## Anclajes

Todo se dibuja en posición de reposo, en studs de 0,31 m. En Blender el frente es +Y y la vertical +Z. La exportación glTF convierte la dirección de avance a −Z y la vertical a +Y. El origen está en el suelo entre los dos ejes.

| Colección de Blender | Movimiento en Godot |
| --- | --- |
| Bastidor | Chasis, depósito, sillín, motor y escape acompañan el cabeceo y la inclinación. |
| Transmision | Brazos y cadena basculan alrededor de PIVOTE_BASC. La cadena es una representación estática entre los piñones. |
| AletaFrontal | El guardabarros y sus tirantes giran y se deslizan con las botellas. |
| RadiosDel y RadiosTras | Los radios, los bujes y los discos giran alrededor del eje correspondiente. Las pinzas quedan en los soportes. |

`ModeloMoto.construir` monta los conjuntos aplicando la inversa del anclaje en reposo. Las cubiertas y los aros, los dos muelles, las barras telescópicas, el manillar, los instrumentos, las luces y los mandos se añaden en Godot. El archivo de Blender por separado muestra solo las piezas exportadas.

## Regeneración

Desde la raíz, con Blender 4.3.2 y Godot 4.7.2, ejecutar los siguientes comandos. La primera orden reemplaza tanto el archivo editable como el GLB. Para conservar los cambios, hacerlos en el generador o guardar una copia del archivo editado a mano.

```sh
blender -b -t 4 -P animaciones/blender/moto/fabricar.py
godot --headless --import
godot --headless --fixed-fps 60 -s tests/detalles_moto.gd
godot --headless --fixed-fps 60 -s tests/suspension_dinamica.gd
```

Para revisar la moto montada desde distintos ángulos, ejecutar `godot tests/escena_moto.tscn -- --modo=vitrina --video`.
