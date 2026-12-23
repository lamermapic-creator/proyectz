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
| Step_1.ogg, Step_2.ogg, Step_3.ogg, Step_4.ogg, Step_5.ogg, Step_6.ogg | [Hiking Boot Footsteps on Stone](https://freesound.org/s/521590/) | Fission9 |
| Step_7.ogg, Step_8.ogg, Step_9.ogg, Step_10.ogg, Step_11.ogg, Step_12.ogg | [Footsteps on concrete](https://freesound.org/s/459964/) | florianreichelt |
## Grabaciones de impactos y ambiente urbano

Los impactos se recortan de grabaciones CC0. Las variantes se hacen con distintos ataques de una toma y, cuando hace falta, con pequeños cambios de tono. Las superficies leves y fuertes usan niveles, recortes y filtros distintos. El vidrio fuerte incorpora rotura. El asfalto, ladrillo y tierra usan tomas cercanas de piedra, grava y pasos duros como foley.

| Uso | Grabaciones de Freesound |
|---|---|
| Puños, golpes sordos y caídas | [Punch2, sound_and_fury](https://freesound.org/s/652658/), [Punch Foley, Clahva](https://freesound.org/s/178581/), [Body Fall Drop, Breezy2000uk](https://freesound.org/s/608368/) |
| Cortes y tejido | [Chopping Lettuce, Colonnades](https://freesound.org/s/760374/), [Crispy Spring Onion 3, PureAudioNinja](https://freesound.org/s/339052/) |
| Chasis, golpes metálicos y rebote | [CartImpact2, FFeller](https://freesound.org/s/532873/), [MetalShedDoor, EpicWizard](https://freesound.org/s/267284/), [Rubber Metal Wood Impact, qubodup](https://freesound.org/s/54850/), [Ricochet 2, morganpurkis](https://freesound.org/s/392975/), [Light Metal Impacts](https://freesound.org/s/492020/), [MetalImpactAgainstRock07, falcospizaetus](https://freesound.org/s/489924/), [Metal Impact, BennettFilmTeacher](https://freesound.org/s/523788/) |
| Pavimento y tierra | [Stone Glass Tiles, Profispiesser](https://freesound.org/s/583068/), [Heavy Impact Stone Glass Tiles, Profispiesser](https://freesound.org/s/583064/), [Pebble impacts, kevinklang](https://freesound.org/s/843547/), [Shells and Stones, Sonicquinn](https://freesound.org/s/435841/) |
| Madera, plástico y goma | [Knocked on my wood, Jacobocho](https://freesound.org/s/319709/), [Branch Impact 2, shatterstars](https://freesound.org/s/651320/), [PlasticImpactA9, jomse](https://freesound.org/s/525099/), [Hit ball rubber, cupido-1](https://freesound.org/s/456318/), [Rubber mallet, This_Is_A_Hoax](https://freesound.org/s/354111/) |
| Vidrio | [Tapping glass window, WilliamJMeyer](https://freesound.org/s/439594/), [Nails on glass bottle, ValentinPetiteau](https://freesound.org/s/610392/), [Hard Glass Break 3, ElevatorFan2020](https://freesound.org/s/861044/) |
| BarrioExterior | [Urban road at dawn during lockdown, richwise](https://freesound.org/s/516533/). Calle exterior al amanecer grabada sin tráfico en ese tramo. El tramo editado empieza en el segundo 4. Se conserva el estéreo y una transición de 2 s une el final con el inicio. |

Para regenerarlos, descargar las preescuchas de alta calidad de las grabaciones de la tabla como `<id>.mp3` y ejecutar `python3 herramientas/editar_grabaciones_impactos.py CARPETA`. Las salidas de impactos son OGG mono y el ambiente usa OGG estéreo.

## Propagación en el nivel

Godot atenúa los emisores 3D según su distancia a la cámara, incluida la diferencia de altura. Los efectos, voces y sonidos de moto comprueban si hay una superficie estática entre el emisor y la cámara. Una pared resta hasta 11 dB y baja el corte a 1450 Hz. Un piso o techo resta hasta 16 dB y baja el corte a 850 Hz. El roce del neumático aumenta según el deslizamiento y la velocidad. Los impactos conservan la intensidad de la colisión que los produce.


## Acciones y superficies

El script `herramientas/generar_audio_acciones.py` exporta dos variantes de cada acción a partir de las grabaciones CC0 ya incluidas. Los pasos cambian en madera, tierra o metal según el suelo. Las acciones de movimiento, parkour, equipo, moto, interfaz y cortes tienen eventos independientes. El Barrio del Canal usa la grabación estéreo de la sección de impactos y ambiente urbano. La Zona de pruebas usa VientoCampo.


## Selección por material y fuerza

`herramientas/generar_audio_superficies.py` mezcla grabaciones CC0 ya incluidas con resonancias y ruido granular. Exporta 100 pisadas para hormigón, asfalto, ladrillo, baldosa, madera, tierra, metal, plástico, vidrio y goma.

La propiedad `metadata/superficie_audio` se puede añadir a un cuerpo o a una forma de colisión. La forma tiene prioridad. Los materiales del escenario también se reconocen por su acabado de shader, transparencia o brillo metálico. Los impactos por material se producen con la herramienta de grabaciones. El tono y el volumen acompañan la fuerza e incidencia, y cada familia agota sus clips en orden aleatorio antes de iniciar otra ronda. La escopeta reproduce hasta tres impactos audibles por disparo.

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
| VientoCampo | [Wind in city 2](https://freesound.org/people/lartti/sounds/518460/) · lartti | 104–151 |

Todos los cortes están en mono a 32 kHz. Se filtraron y nivelaron por separado, con compresión suave y un fundido circular de potencia constante de 260 ms en la moto y 2 s en los exteriores. La rodadura descarta el grave que competiría con el motor. En el arrastre, la capa aguda de neumático entra 8 dB por debajo de la textura de grava.

Las revoluciones y el gas controlan el fundido entre ralentí y escape. La carga y velocidad regulan la rodadura. El roce de la rueda trasera sigue la intensidad de la huella de frenada, incluido el bloqueo recto, y se desvanece al perder contacto. El cambio de audio conserva el radio de ruido que perciben los zombis.
