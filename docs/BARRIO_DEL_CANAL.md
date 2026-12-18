# Barrio del Canal

![Avenida, canal e interiores en Godot](capturas/canal-reconstruido.jpg)

El barrio se carga desde **Jugar → Barrio del Canal**. La avenida une la entrada sur con el norte. Las paradas y las obras ofrecen cobertura a los lados. El puente central cruza al mirador y unas escaleras junto al puente comunican con el lecho del canal.

| Edificio | Distribución y uso |
| --- | --- |
| Mercado | Estanterías en el vestíbulo y almacén detrás de la mampara. |
| Clínica | Recepción, armario de suministros y dos puestos de atención. |
| Taller | Banco de trabajo, repuestos y altillo de inspección accesible por escalera. |
| Vivienda | Sala, zona de comedor, dormitorio y tabique que oculta la zona de servicio. |

Los cuatro edificios admiten entrada desde la calle y salida posterior. Sus puertas de 8 studs y sus recorridos centrales dejan espacio para la cámara y para los agentes de navegación. Las paredes, los muebles sólidos y las barreras se incluyen en la navegación y conservan su material acústico.

La escena `escenas/barrio_canal.tscn` contiene el entorno y el jugador. `scripts/nivel/barrio_canal.gd` monta la geometría por sectores y la publica en lotes por material antes de generar la navegación. No se usa una malla visual de colisión. El atrezzo de mostrador está en `assets/canal/atrezzo.glb` y las fuentes editables en `animaciones/blender/canal/`.

Para regenerar el GLB desde la raíz del repo, ejecutar `blender -b -t 2 --python animaciones/blender/canal/atrezzo.py`. Las pruebas `barrio_interiores`, `acceso_moto`, `detalles_moto` y `menu_redisenado -- --barrio` cubren el acceso al mapa, el movimiento a pie, la navegación y la moto.
