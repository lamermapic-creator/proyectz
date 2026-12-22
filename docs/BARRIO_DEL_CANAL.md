# Barrio del Canal

![Avenida, canal e interiores en Godot](capturas/canal-reconstruido.jpg)

El barrio se carga desde **Jugar → Barrio del Canal**. Ahí se elige **Mapa libre**, el mapa de pruebas de siempre, o **Sobrevivir**. En Sobrevivir el jugador empieza en la entrada sur, recoge con F tres suministros repartidos en el mercado, el taller y la vivienda, y sale por el norte. El mapa libre no muestra objetivo, contador ni esos suministros. En ambos modos hay botiquines y cajas de munición dentro de los edificios; se recogen con F y no cuentan como suministros. Al morir en el Mapa libre se ve «HAS MUERTO» y, a los 4 segundos, un resumen con el tiempo y los zombis eliminados, con Reintentar y Menú. Sobrevivir conserva su resumen con suministros y la pantalla «Has escapado». La avenida une la entrada sur con el norte. Las paradas y las obras ofrecen cobertura a los lados. El puente central cruza al mirador y unas escaleras junto al puente comunican con el lecho del canal.

| Edificio | Distribución y uso |
| --- | --- |
| Mercado | Estanterías en el vestíbulo y almacén detrás de la mampara. |
| Clínica | Recepción, armario de suministros y dos puestos de atención. |
| Taller | Banco de trabajo, repuestos y altillo de inspección accesible por escalera. |
| Vivienda | Sala, zona de comedor, dormitorio y tabique que oculta la zona de servicio. |

Los cuatro edificios admiten entrada desde la calle y salida posterior. Sus puertas de 8 studs y sus recorridos centrales dejan espacio para la cámara y para los agentes de navegación. Las paredes, los muebles sólidos y las barreras se incluyen en la navegación y conservan su material acústico.

La escena `escenas/barrio_canal.tscn` contiene el entorno y el jugador. `scripts/nivel/barrio_canal.gd` monta la geometría por sectores y la publica en lotes por material antes de generar la navegación. No se usa una malla visual de colisión. El atrezzo de mostrador está en `assets/canal/atrezzo.glb` y las fuentes editables en `animaciones/blender/canal/`. El ciclo día/noche vive en `scripts/nivel/ciclo_dia_noche.gd`: 15 minutos reales de día y 15 de noche, con luna y fases fijas de ocho noches. El sol y la luna iluminan con luces distintas y el paso de una a otra no salta de dirección. Las fases menguantes conservan el brillo de las crecientes, y la luna nueva deja el barrio legible. El modo Sobrevivir vive en `scripts/nivel/sobrevivir_barrio.gd` y solo se activa con `ModoBarrio.sobrevivir`. El resumen al morir del Mapa libre vive en `scripts/nivel/muerte_mapa_libre.gd` y comparte el panel con Sobrevivir (`scripts/ui/resumen_partida.gd`). Los botiquines y la munición viven en `scripts/nivel/recogibles_canal.gd`.

Para regenerar el GLB desde la raíz del repo, ejecutar `blender -b -t 2 --python animaciones/blender/canal/atrezzo.py`. Las pruebas `barrio_interiores`, `acceso_moto`, `detalles_moto`, `sobrevivir_barrio`, `recogibles_canal`, `muerte_sigilo` y `menu_redisenado -- --barrio` cubren el acceso al mapa, el movimiento a pie, la navegación, la moto, el modo Sobrevivir, los botiquines, la munición, la muerte del Mapa libre y las marcas de sospecha.


## Agua y calidad gráfica

![Comparación del contorno del personaje antes y después del ajuste](capturas/agua-contorno.jpg)

Izquierda, shader anterior. Derecha, refracción limitada a muestras bajo el agua. La espuma del cauce y las estelas se calculan por separado del contorno de los personajes.

El Canal tiene una zona de vadeo poco profunda. El shader y el volumen de agua usan las mismas ondas y la misma corriente. La profundidad regula la resistencia para el jugador, los zombis y la moto. Los cuerpos rígidos reciben empuje y arrastre según cuánto se sumergen. Al entrar, su masa y velocidad regulan el frenado y las salpicaduras. Los casquillos pierden velocidad dentro del agua y los disparos se atenúan hasta detenerse. El shader lee el color y la profundidad de la escena, refracta el fondo y dibuja reflejos, luz enfocada en el fondo, espuma y estelas. Las pruebas se ejecutan con `godot --headless --fixed-fps 60 -s tests/agua_canal.gd`.


Al moverse un objeto, el agua levanta una cresta delante y dibuja una estela en V. Los tramos conservan el rumbo con el que se formaron, se desplazan con la corriente y desaparecen gradualmente. Un cuerpo rectangular que gira deja una estela de otro ancho porque cambia su perfil frente al agua. La deformación de la superficie y la espuma se calculan en el shader. El empuje y el arrastre de los cuerpos usan la profundidad del canal. El shader conserva hasta 22 tramos visibles simultáneos, contando los cuerpos que siguen en movimiento.

[Estela de un cuerpo al girar](capturas/estela-canal.jpg).


La entrada por salto produce una depresión y una cresta radial. Las gotas se levantan según la velocidad de entrada y vuelven a caer con gravedad y arrastre. El vadeo normal desplaza la superficie con poca espuma. Cada paso en agua poco profunda puede levantar unas gotas.

[Comparación del vadeo y la caída tras un salto](capturas/vadeo-y-salto.jpg).

- En el juego, abre **Opciones → Calidad gráfica → Alta** para usar escala 3D del 100 %, MSAA 2×, sombras de 4096 y SSAO en los renderizadores compatibles. **Media** conserva la resolución y los reflejos del agua con un coste menor. **Baja** sustituye el reflejo de la escena por el del cielo.
- En el editor, selecciona **Forward+** en el selector de renderizador, arriba a la derecha, si la GPU admite Vulkan o Direct3D 12. **Compatibility** permite usar el agua en equipos con OpenGL y conserva los efectos principales.
- En **Ajustes del proyecto → Rendering → Anti Aliasing**, MSAA 4× puede ayudar con bordes en una GPU con margen. El menú del juego aplica su propio ajuste de MSAA al arrancar. Para que 4× afecte al juego, cambia el perfil Alta en `scripts/ui/opciones.gd`.
- Los reflejos del agua usan su propio shader. **SSR** del entorno no es un requisito para verlos.


## Vista sumergida y dispersión

La cámara bajo la superficie activa una pasada de absorción y neblina en función de la distancia visible en el agua. Por encima de ella se mantiene la refracción del fondo. Las dos vistas consultan hasta ocho nubes de tinte con las mismas posiciones y concentraciones. Las gotas interceptan primero la superficie del canal si la alcanzan antes que una pared o el lecho. Si la gota llega primero a un sólido, deja una marca o se suma a la más cercana. El tinte se amplía, se desplaza con la corriente y se atenúa durante 13 segundos. `tests/agua_canal.gd` comprueba la entrada desde el aire, los impactos sumergidos y la desaparición del tinte.

[Vista desde arriba y bajo la superficie](capturas/sangre-disuelta.jpg).


## Piscina de la Zona de pruebas

Desde el punto de inicio, ve a la izquierda y un poco hacia atrás. El cartel **PRUEBAS DE AGUA** queda junto a los escalones. Puedes entrar por la zona somera, caminar hacia el fondo o saltar desde la plataforma. Es el mismo sistema de agua que usa el Canal, con una corriente nula y una superficie de fondo más tranquila.

Los pies desplazan la superficie mientras se mueven, al apoyarse y al caer. El campo de agua calcula cómo viaja la perturbación entre puntos vecinos. Las ondas reflejan en los bordes físicos y se amortiguan en el borde móvil del campo. La cuadrícula de 64 × 64 cubre la piscina y sigue a la cámara en el Canal. La altura y los reflejos se interpolan entre los pasos de simulación. La moto y los cuerpos que se desplazan sobre la superficie conservan sus estelas continuas. Ejecuta `godot --headless --fixed-fps 60 -s tests/piscina_pruebas.gd` para verificar los apoyos, el rebote y la disipación.

[Ver la piscina en la Zona de pruebas](capturas/piscina-pruebas.jpg).


Al salir de la piscina o del Canal, solo gotean las piezas que estuvieron bajo la superficie. Las botas y la ropa pierden agua a ritmos distintos. La simulación conserva la velocidad lateral de las gotas al caminar y termina cuando las piezas se secan.


En la piscina y el Canal, **C** para agacharse y **Z** para acostarse funcionan si la boca queda por encima de la superficie. Los escalones someros permiten ambas posturas. En el fondo de la piscina puedes ir agachado, y al entrar en agua más profunda el personaje se incorpora si tiene espacio.
