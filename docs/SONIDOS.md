# Sonidos del juego (`sonidos/`)

Las grabaciones son **CC0 (dominio público)** de [Freesound](https://freesound.org): se pueden usar, cambiar y vender sin pedir
permiso ni citar al autor. Aun así se apuntan aquí por orden y por si alguien quiere el original.
Recortados, pasados a mono, nivelados por volumen y guardados en OGG con `/home/claude/sfx/proc.py` (sesión de Claude).

Los nombres siguen `<Tipo>_<n>.ogg`: `Efectos.sonido(ctx, "Tipo", ...)` elige una variante al azar. Para añadir
variantes basta con poner `Tipo_<n+1>.ogg` en la carpeta. Si un tipo no tiene archivo, se sintetiza como antes.

| Archivos | Original en Freesound | Autor |
|---|---|---|
| Pistol_1.ogg | [9mm pistol shot](https://freesound.org/s/427592/) | michorvath |
| Revolver_1.ogg | [22 magnum pistol shot](https://freesound.org/s/427594/) | michorvath |
| Rifle_1-4.ogg | [AR15 rifle shot](https://freesound.org/s/427596/), de la misma serie que la pistola; cola recortada para que suene seco y 4 variantes de tono/brillo (2026-10-27; script `/home/claude/sfx/rifle_build2.py`) | michorvath |
| SMG_1.ogg | [Thompson SMG Shot](https://freesound.org/s/258198/) | wadaltmon |
| SMG_2.ogg | [M3 Grease Gun Firing](https://freesound.org/s/258257/) | wadaltmon |
| Shotgun_1.ogg | [20 gauge shotgun gunshot](https://freesound.org/s/427595/) | michorvath |
| Sniper_1.ogg | [FPS Sniper Shot](https://freesound.org/s/816114/) | qubodup |
| Pump_1.ogg | [Pump Action Shotgun](https://freesound.org/s/387190/) | awrmacd |
| Bolt_1.ogg | [22 Bolt](https://freesound.org/s/204204/) | Danwardvs |
| ReloadRifle_1.ogg | [Rifle-or-shotgun-reload](https://freesound.org/s/432141/) | MaximBomba |
| ReloadPistol_1.ogg | [PistolReloadSound](https://freesound.org/s/432139/) | MaximBomba |
| Empty_1.ogg | [Gun Hammer Click](https://freesound.org/s/523087/) | magnuswaker |
| Draw_1.ogg | [Holster Pistol](https://freesound.org/s/388819/) | nioczkus |
| Shell_1.ogg | [12 guage shotgun shell drop](https://freesound.org/s/773860/) | MrGungus |
| Shell_2.ogg, Shell_3.ogg, Shell_4.ogg, Shell_5.ogg | [Brass bullet shell casing drop onto concrete](https://freesound.org/s/210102/) | GrayJoy |
| Swing_1.ogg | [Whoosh](https://freesound.org/s/60013/) | qubodup |
| Swing_2.ogg | [SWOSH-01](https://freesound.org/s/59988/) | qubodup |
| Flesh_1.ogg | [Knife Stab](https://freesound.org/s/179222/) | Mixedupmoviestuff |
| Flesh_2.ogg | [body_hit](https://freesound.org/s/276600/) | insanity54 |
| Blunt_1.ogg | [Foley_Punch_Edu_01](https://freesound.org/s/344394/) | soleilmadrid |
| Blunt_2.ogg | [Hit by metal baseball bat](https://freesound.org/s/684607/) | trader_one |
| Ricochet_1.ogg, Ricochet_2.ogg, Ricochet_3.ogg, Ricochet_4.ogg | [ricochet](https://freesound.org/s/148840/) | cedarstudios |
| Ricochet_5.ogg | [Ricochet 2](https://freesound.org/s/392975/) | morganpurkis |
| Impact_1.ogg | [HeavyBulletPing](https://freesound.org/s/351371/) | wilhellboy |
| Step_1.ogg, Step_2.ogg, Step_3.ogg, Step_4.ogg, Step_5.ogg, Step_6.ogg | [Hiking Boot Footsteps on Stone](https://freesound.org/s/521590/) | Fission9 |
| Step_7.ogg, Step_8.ogg, Step_9.ogg, Step_10.ogg, Step_11.ogg, Step_12.ogg | [Footsteps on concrete](https://freesound.org/s/459964/) | florianreichelt |
| Land_1.ogg | [Human Impact on Ground](https://freesound.org/s/364690/) | alegemaate |
| Land_2.ogg | [Jump Landing](https://freesound.org/s/172960/) | qubodup |
| BodyFall_1.ogg | [Body fall](https://freesound.org/s/417994/) | DylanTheFish |
| BodyFall_2.ogg | [BODY FALL - V HVY - DIRT](https://freesound.org/s/504626/) | leonelmail |


## Impactos de 0.6V

Cada familia tiene dos variantes OGG mono. Las mezclas recortan y combinan las grabaciones CC0 de la tabla. El audio se reproduce en el punto del contacto y, en los ataques físicos, el volumen sigue la fuerza del impacto.

| Familia | Grabaciones base |
|---|---|
| Punch | Blunt_1 y Flesh_2 |
| Kick | Flesh_2 y Land_1 |
| Stomp | Land_1 y BodyFall_2 |
| Block | Blunt_1 y Step_8 |
| Blade | Recortes secos de Flesh_1 y Flesh_2 |
| BatHit | Recortes secos de Flesh_2 y Land_1 |
| BulletBody | Flesh_2 y Flesh_1 |
| BulletSurface | Step_8 e Impact_1 |
| Crash | BodyFall_1 e Impact_1 |


## Propagación en el nivel

Godot atenúa los emisores 3D según su distancia a la cámara, incluida la diferencia de altura. Los efectos, voces y sonidos de moto comprueban si hay una superficie estática entre el emisor y la cámara. Una pared resta hasta 11 dB y baja el corte a 1450 Hz. Un piso o techo resta hasta 16 dB y baja el corte a 850 Hz. El roce del neumático aumenta según el deslizamiento y la velocidad. Los impactos conservan la intensidad de la colisión que los produce.


## Acciones y superficies

El script `herramientas/generar_audio_acciones.py` exporta dos variantes de cada acción a partir de las grabaciones CC0 ya incluidas. Los pasos cambian en madera, tierra o metal según el suelo. Las acciones de movimiento, parkour, equipo, moto, interfaz y cortes tienen eventos independientes. Los ambientes sintéticos generados por esta herramienta se conservan como material de referencia. Los dos mapas usan las grabaciones de viento de la sección siguiente.


## Selección por material y fuerza

`herramientas/generar_audio_superficies.py` mezcla grabaciones CC0 ya incluidas con resonancias y ruido granular. Exporta 100 pisadas y 80 impactos de bala para hormigón, asfalto, ladrillo, baldosa, madera, tierra, metal, plástico, vidrio y goma.

La propiedad `metadata/superficie_audio` se puede añadir a un cuerpo o a una forma de colisión. La forma tiene prioridad. Los materiales del escenario también se reconocen por su acabado de shader, transparencia o brillo metálico. El tono y el volumen acompañan la fuerza e incidencia, y cada familia agota sus clips en orden aleatorio antes de iniciar otra ronda. La escopeta reproduce hasta tres impactos audibles por disparo.

## Voces y acciones del Canal

- `python3 herramientas/generar_voces.py` produce 48 voces originales en mono a 24 kHz. Requiere NumPy, SciPy y FFmpeg. Cada estado tiene ocho clips con semillas independientes. Se distinguen reposo, alerta, búsqueda, ataque, dolor y caída. Los pulsos glotales varían con la exhalación, el aire pasa por un filtro y las resonancias cambian con la apertura de la mandíbula. El generador suaviza los extremos de cada toma y nivela la señal antes de codificarla en Vorbis.
- `python3 herramientas/variantes_movimiento.py` usa FFmpeg y las grabaciones CC0 del proyecto para crear 40 mezclas adicionales. Conserva las dos variantes iniciales de cada acción. Ropa, salto, cuerpo a tierra, agarres, mochila, recogida, montaje y levantamiento de moto cuentan con seis variantes por familia.
- Los OGG y sus archivos de importación se incluyen en el repositorio. Los generadores solo se necesitan para editar los sonidos. La prueba `tests/audio_superficies.gd` comprueba la carga, duración y rotación de cada banco.


### Mezcla de voces en grupos

Cada zombi mantiene su tono individual y deja terminar el clip, salvo que llegue un evento de mayor prioridad. De menor a mayor prioridad se ordenan reposo, búsqueda, alerta, dolor, ataque y caída. Al cambiar de voz, la anterior se desvanece en 55 ms mientras entra la siguiente.

El juego admite ocho voces activas además de las que estén terminando su fundido. Cuando ya hay cuatro voces, deja de añadir sonidos de reposo o búsqueda. Si las ocho plazas están ocupadas, los avisos y las acciones compiten por prioridad y cercanía. Cada 32 studs de distancia descuentan un punto de prioridad. La mezcla atenúa las nuevas incorporaciones hasta 7 dB adicionales, sin cambiar el nivel de los clips que siguen sonando. Estas reglas solo afectan a lo que escucha el jugador. La alerta que perciben los demás zombis se emite por separado.

Con pantalla, `godot --audio-driver Dummy -s tests/audio_superficies.gd` también comprueba la mezcla de doce zombis, la prioridad de los eventos y la liberación de voces. El modo sin ventana comprueba los bancos y las superficies.

## Grabaciones del vehículo y viento exterior

Las siguientes fuentes se publicaron bajo [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Se usaron las preescuchas MP3 de alta calidad de Freesound. Las marcas de tiempo indican tramos del original en segundos.

| Archivo OGG | Grabación y autor | Tramo |
|---|---|---|
| MotoRalenti | [Motorcycle, BMW, idle, underground, garage](https://freesound.org/people/golovlev.sound/sounds/632219/) · golovlev.sound | 11–22 |
| MotoEscape | [VtwinMotorcyclePullUp-Away](https://freesound.org/people/TheNashvilleJason/sounds/420464/) · TheNashvilleJason | 10–13,5 |
| MotoRodadura | [Tires on Gravel Road 2](https://freesound.org/people/OBXJohn/sounds/251662/) · OBXJohn | 5–13 |
| MotoArrastre | [Distant car tire screeching](https://freesound.org/people/LukaCafuka/sounds/752837/) · LukaCafuka y [Tires on Gravel Road 2](https://freesound.org/people/OBXJohn/sounds/251662/) · OBXJohn | 3,8–9,8 y 10–16 |
| VientoCanal y VientoCampo | [Wind in city 2](https://freesound.org/people/lartti/sounds/518460/) · lartti | 9–49 y 104–151 |

Todos los cortes están en mono a 32 kHz. Se filtraron y nivelaron por separado, con compresión suave y un fundido circular de potencia constante de 260 ms en la moto y 2 s en los exteriores. La rodadura descarta el grave que competiría con el motor. En el arrastre, la capa aguda de neumático entra 8 dB por debajo de la textura de grava.

Las revoluciones y el gas controlan el fundido entre ralentí y escape. La carga y velocidad regulan la rodadura. El roce de la rueda trasera sigue la intensidad de la huella de frenada, incluido el bloqueo recto, y se desvanece al perder contacto. El cambio de audio conserva el radio de ruido que perciben los zombis.
