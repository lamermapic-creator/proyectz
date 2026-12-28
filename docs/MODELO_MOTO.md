# Faro

![La Faro montada en Godot](capturas/moto-faro.jpg)

Moto de servicio en azul petróleo, marfil y ámbar. Tiene motor monocilíndrico, doble cuna, protector de bajos, radiador, escape lateral, maletas rígidas, parrilla, faro rectangular y ruedas con radios en Y.

La fuente editable es `animaciones/blender/moto/Faro.blend`. El archivo `assets/moto/faro.glb` contiene 14 560 triángulos repartidos en cinco mecanismos antes de los niveles de detalle de Godot. Se evalúan los modificadores de Blender al exportar. Las maletas acompañan al chasis tanto en el barrido de impactos como en la caída física.

## Conducción

Con W o RT/R2 se acelera. Con S o LT/L2 se frena y, tras 0,35 segundos parado, se retrocede. A y D o el stick izquierdo mueven el manillar. Espacio o A/Cruz combinan el bloqueo trasero con frenada delantera. Soltar el freno permite recuperar la adherencia.

En `scripts/vehiculos/moto.gd`, `_traccion` calcula empuje, resistencia, pendiente y fuerza de frenado a partir de las cargas que devuelve la suspensión. `_transmision` cambia antes con poco acelerador. El paso del selector reduce el empuje y mueve la bota del piloto. La entrega se limita si la rueda motriz se queda sin apoyo.

`_paso_direccion` calcula el radio en función de la batalla y el ángulo del manillar. Integra la orientación en intervalos de hasta 1/120 s. El agarre disponible se comparte entre aceleración, frenada y giro. Al bloquear la rueda trasera, la trayectoria conserva una parte del impulso de entrada mientras gira el chasis. El límite de velocidad con motor es de unos 50 studs/s en llano, aproximadamente 56 km/h.

El terreno se sigue con dos ruedas y suspensión independiente. Una comprobación vertical bajo cada eje permite conservar el apoyo junto a paredes bajas cuando el canto oculta el suelo. En un choque frontal fuerte la velocidad normal determina el rebote de la moto y la tangente determina cuánto desliza por la pared. El piloto conserva su impulso hacia delante al entrar en ragdoll.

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
godot --headless --fixed-fps 60 -s tests/manejo_moto.gd
godot --headless --fixed-fps 60 -s tests/recorrido_canal.gd
godot --headless --fixed-fps 60 -s tests/contactos_moto.gd
godot --headless --fixed-fps 60 -s tests/detalles_moto.gd
godot --headless --fixed-fps 60 -s tests/suspension_dinamica.gd
```

Para revisar la moto montada desde distintos ángulos, ejecutar `godot tests/escena_moto.tscn -- --modo=vitrina --video`.
