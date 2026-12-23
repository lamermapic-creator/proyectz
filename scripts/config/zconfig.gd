class_name ZConfig
## Configuración central (copiada de ReplicatedStorage.ZConfig del juego de Roblox).
## Unidades en studs: el personaje mide ~5.8 studs (1.80 m) -> 1 stud ~ 0.31 m.

const STUD := 0.31 # metros por stud

const PLAYER := {
	# (más lentas que en Roblox, a pedido: 6.5 / 18.5 / 8.5 / 4.5 se veían demasiado rápidas)
	"WalkSpeed": 5.1,          # ~1.58 m/s de pie
	"StealthSpeed": 4.8,       # base antes de aplicar el factor de postura agachado o tumbado
	"SprintSpeed": 14.9,       # ~4.62 m/s de pie
	"SprintAccel": 7.0,        # arranque de la carrera (más explosivo que andar)
	"CrouchSprintSpeed": 6.8,  # correr agachado
	"CrouchSprintDrain": 1.6,  # gasta un 60 % más de estamina que correr de pie
	"ProneSprintSpeed": 3.2,   # reptar rápido tumbado (Shift), ~1 m/s
	"ProneSprintDrain": 1.4,   # reptar deprisa cansa bastante
	"ExhaustRecover": 0.25,    # agotado: no puedes volver a correr hasta recuperar este % de estamina
	"AimSpeed": 3.6,           # caminar apuntando
	"Accel": 3.45,             # inercia al arrancar/frenar (más bajo = más peso)
	"Frenada": 39.0,           # deceleración al soltar las teclas (studs/s²): andando ~0,13 s, corriendo ~0,4 s
	"ParkourTimeScale": 0.95,  # duración relativa de sortear y trepar
	"JumpHeight": 2.1,
	"JumpDistance": 8.0,       # distancia fija del salto en movimiento (~2.5 m), andando o corriendo
	"ProneTime": 1.35,         # segundos que tarda en tirarse al suelo / levantarse (por fases)
	"ProneRootHeight": 0.6,    # tumbado, la cápsula de colisión es baja
	"StaminaMax": 100.0,
	"InfiniteStamina": false,   # SOLO PARA PRUEBAS: poner en false para volver a la estamina normal
	"SprintDrain": 11.0,       # por segundo (~9 s de carrera con la estamina llena)
	"StaminaRegen": 15.0,
	"JumpCost": 12.0,
	"RegenDelay": 10.0,        # s sin daño antes de regenerar vida
	"RegenRate": 1.2,          # hp/s
}

## posturas: 0 = de pie, 1 = agachado, 2 = cuerpo a tierra
## Center = altura del centro del HumanoidRootPart sobre el suelo; Eye = altura de cámara sobre ese centro
const STANCE := [
	{"Speed": 1.0, "Center": 3.1, "Eye": 1.6, "Spread": 1.0, "Recoil": 1.0, "Sight": 1.0, "Near": 30},
	{"Speed": 0.55, "Center": 2.25, "Eye": 1.35, "Spread": 0.7, "Recoil": 0.75, "Sight": 0.6, "Near": 16},
	{"Speed": 0.26, "Center": 0.45, "Eye": 0.85, "Spread": 0.45, "Recoil": 0.5, "Sight": 0.35, "Near": 9},
]

## APOYAR EL ARMA (tecla X)
const REST := {
	"Spread": 0.3, "ProneSpread": 0.6, "Recoil": 0.35, "YawLimit": 50.0,
	"MaxGapStand": 0.4, "MaxGapCrouch": 0.5,   # cuánto puede quedar el apoyo por debajo del arma
}

## FÍSICA DEL MUNDO
const WORLD := {
	"Gravity": 35.0,     # casi real
	"AirControl": 5.0,   # studs/s² de control en el aire
	# FONDO DEL MUNDO (2026-11-10): quien cae por debajo de esta altura (studs) se ha salido del mapa. El zombi
	# desaparece (Zombi) y el jugador muere y el nivel se reinicia (red de seguridad del DirectorZombis).
	"FondoMundo": -200.0,
}

## CAÍDAS (velocidades de impacto en studs/s)
const FALL := {
	"SafeSpeed": 24.0, "KnockSpeed": 29.0, "LethalSpeed": 58.0,
	"RagdollSpeed": 20.0, "RagdollMinAir": 0.35, "RagdollGround": 4.5,
}

const HOLSTER_TIME := 0.42

## RUIDO (ver docs/RUIDO_Y_ZOMBIS.md). Cada valor es un RADIO en studs: hasta dónde se oye ese ruido
## en campo abierto. Una pared entre el ruido y quien escucha lo reduce (Oclusion).
## Los disparos usan el "Alert" de cada arma (Armas.WEAPONS).
const RUIDO := {
	"PasoMin": 3.0,          # pisada más suave (agachado, muy despacio)
	"PasoMax": 32.0,         # pisada corriendo (~10 m). Andar ~13 (~4 m), agachado ~5 (~1.5 m)
	"PasoAjuste": 0.4,       # pasitos de recolocar los pies (parado): multiplicador
	"Reptar": 3.0,           # tumbado, cada brazada
	"ReptarRapido": 7.0,     # tumbado con Shift
	"AterrizajeMin": 8.0,    # caer de un salto normal
	"AterrizajeMax": 45.0,   # caída fuerte (velocidad de impacto >= 40 studs/s)
	"Sortear": 12.0,         # saltar una valla (manos y pies golpean el obstáculo)
	"Encaramarse": 10.0,
	"Colgarse": 8.0,
	"Impacto": 25.0,         # bala contra una superficie (sirve para distraer)
	"Distraccion": 34.0,     # señuelo arrojable al chocar (fuente = null, no delata al jugador)
	"GolpeAire": 5.0,        # blandir un arma blanca
	"GolpeCarne": 16.0,      # cuchillo o machete que acierta
	"GolpeContundente": 28.0, # bate que acierta
	"Recarga": 10.0,
	"Vacio": 5.0,            # clic del arma sin balas
	"Grunido": 45.0,         # un zombi que empieza a perseguir avisa a los de alrededor
	"Oclusion": 0.45,        # pared en medio: el radio se multiplica por esto
}

## ZOMBIS v0 (ver docs/RUIDO_Y_ZOMBIS.md). Velocidades en studs/s: el jugador anda a 4.8 y corre a 14.
const ZOMBI := {
	"Vida": 100.0,
	"Andar": 2.4,            # deambular (~0.75 m/s)
	"Trotar": 4.2,           # investigar un ruido con prisa
	"Correr": 7.5,           # perseguir (más que andar, menos que correr: corriendo se escapa)
	"Giro": 5.0,             # rapidez al girarse
	"Oido": 1.0,             # multiplicador del radio de los ruidos (cada zombi varía ±15 %)
	"AlertaDecae": 0.06,     # por segundo (de 1 a 0 en ~16 s)
	"PerseguirAlerta": 0.55, # alerta necesaria para perseguir al jugador
	"PerseguirMemoria": 2.5, # s que sigue persiguiendo sin oír nada nuevo del jugador
	"Contacto": 4.0,         # a esta distancia nota al jugador aunque no haga ruido (~1.2 m)
	"Alcance": 3.4,          # distancia de ataque
	"Danio": 20.0,
	"PreparaGolpe": 0.45,    # s desde que levanta los brazos hasta que golpea
	"Cadencia": 1.4,         # s entre ataques
	"Buscar": 6.0,           # s mirando alrededor al llegar a donde oyó el ruido
	"Deambular": 18.0,       # radio alrededor de su sitio por el que deambula
	"GrunidoCada": 8.0,      # s mínimos entre gruñidos de alerta
	"Cadaver": 30.0,         # s que se queda el cuerpo antes de desaparecer
	# VISTA (v1). Verte no es instantáneo: la "sospecha" sube (0..1) mientras te ve y al llegar a 1 te ha visto.
	# El alcance y la visión periférica dependen de tu postura (STANCE[].Sight y .Near).
	"VistaAlcance": 50.0,    # studs de pie (~15 m); agachado x0.6 (~9 m), tumbado x0.35 (~5 m)
	"VistaAngulo": 60.0,     # semiángulo del cono de visión (grados): 120° en total
	"VistaPeriferica": 0.35, # x STANCE.Near: te nota alrededor aunque no mire (de pie ~3 m, agachado ~1.7 m)
	"VistaRapidez": 0.7,     # rapidez de la sospecha: de pie y quieto, de frente a 6 m tarda ~1.6 s (tabla en la guía)
	"VistaOlvido": 0.3,      # cuánto baja la sospecha por segundo cuando no te ve
	"VistaSospecha": 0.45,   # a partir de aquí "le parece ver algo" y se acerca a mirar (sin perseguir)
	"VistaIntervalo": 0.1,   # s entre comprobaciones de vista (rendimiento)
	# INGENIO (v1)
	"Anticipar": 1.2,        # al perderte de vista, va a donde estarías en este tiempo (máx. 12 studs)
	"Reaccion": 0.5,         # s que tarda en reaccionar (girarse) a un ruido estando tranquilo
	"BuscarPuntos": 3,       # sitios que registra al buscarte (además de mirar alrededor)
	"BuscarRadio": 12.0,     # studs alrededor de donde te perdió
	"BuscarMirar": 1.6,      # s mirando alrededor en cada sitio
	"BuscarTiempo": 20.0,    # s máximos buscándote antes de rendirse
	# HERIDAS (2026-11-10). Un golpe o una bala le dicen DE QUÉ LADO vino, no dónde está quien lo hizo.
	"HeridaCerca": 12.0,     # studs (~3,7 m): a esta distancia sí sabe quién le ha dado (cuerpo a cuerpo, a quemarropa)
	"HeridaRastro": 30.0,    # studs (~9 m) que avanza hacia donde vino el golpe para ver qué ha sido
	# LUZ Y SOMBRA (vista). Sin CicloDiaNoche el factor es 1. El piso evita que la noche deje ciegos.
	# El factor crudo (0..1) lo calcula ExposicionLuz; la vista lo aplica al alcance y a la sospecha.
	"LuzDiaPlena": 1.0,          # mediodía soleado, jugador al descubierto
	"LuzCrepusculo": 0.70,       # amanecer / atardecer a cielo abierto
	"LuzLunaLlena": 0.56,        # noche de luna llena a cielo abierto
	"LuzLunaNueva": 0.32,        # noche de luna nueva: ambiente mínimo, sin disco
	"LuzSombra": 0.54,           # multiplicador si el astro dominante no llega (sombra o techo)
	"LuzSombraEnergia": 0.08,    # energía mínima del astro para comprobar sombra geométrica
	"LuzSombraHorizonte": 0.04,  # altura mínima del astro sobre el horizonte (componente Y)
	"LuzSombraAlcance": 96.0,    # studs del rayo hacia el sol o la luna
	"LuzTechoAlcance": 28.0,     # studs del rayo hacia arriba si no hay astro con fuerza
	"LuzSombraMuestras": 3,      # fotogramas de física iguales para aceptar un cambio de sombra
	"LuzSombraSuavizado": 7.0,   # rapidez del fundido de sombra (sin parpadeos)
	"VistaLuzPisoAlcance": 0.42, # fracción mínima de VistaAlcance aunque la noche sea oscura
	"VistaLuzPisoRapidez": 0.48, # fracción mínima de VistaRapidez en la oscuridad
	# JAURÍA. Memoria compartida local: última observación, nunca la posición en vivo si nadie ve.
	"JauriaRadio": 38.0,         # studs a los que llega el aviso (la pared lo reduce como el ruido)
	"JauriaConfianza": 0.62,     # confianza del aviso; menor que ver al jugador (1.0)
	"JauriaDecae": 0.10,         # pérdida de confianza por segundo
	"JauriaMemoria": 8.0,        # s que dura el rastro compartido
	"JauriaEnfriamiento": 2.2,   # s mínimos entre avisos del mismo zombi
	"JauriaSaltos": 1,           # relevos máximos; 0 = solo quien vio, 1 = un vecino puede repetir
	"JauriaRelevo": 0.70,        # la confianza se multiplica por esto en cada relevo
	"JauriaFlancoCada": 0.40,    # s entre reasignaciones de roles del grupo que persigue
	"JauriaCorte": 9.0,          # studs por delante de la huida para el rol de corte
	"JauriaBusquedaSep": 4.5,    # studs mínimos entre puntos de búsqueda reclamados
	# BÚSQUEDA TÁCTICA (2026-12-23). Sin leer al jugador: última vista, rayos y malla.
	"BusquedaSondeoPaso": 1.8,    # studs entre muestras al sondear la huida y los flancos
	"BusquedaSondeoAlcance": 14.0, # studs que se recorre la línea de huida al perder de vista
	"BusquedaFlanco": 5.5,       # studs a cada lado de la huida para buscar pasos y esquinas
	"BusquedaRutaFactor": 2.35,  # ruta / distancia directa: por encima se penaliza o descarta
	"BusquedaRutaHolgura": 7.0,  # studs extra admitidos además del factor (rodear una esquina)
	"BusquedaSnapMax": 3.4,      # si el punto navegable se aleja más, el candidato caía en un muro
	"BuscarMirarAlcance": 10.0,  # studs del rayo al barrer ángulos abiertos en cada sitio
	"BuscarBarrido": 12,         # direcciones que se prueban al registrar un punto
	# HERIDA LEJANA. El golpe sigue sin revelar al jugador; sí orienta el avance y la búsqueda.
	"HeridaBuscarPuntos": 3,     # sitios cortos en el sector del impacto al llegar a investigar
	"HeridaBuscarTiempo": 11.0,  # s máximos de esa búsqueda dirigida (menos que BuscarTiempo)
	"HeridaRepetida": 1.40,      # un segundo impacto lejano alarga el avance y el sector
	"HeridaMargenMuro": 1.8,     # studs antes de un muro cerrado al avanzar hacia el disparo
	"HeridaAlertaRadio": 14.0,   # studs: compañeros muy cercanos oyen la herida
	"HeridaAlertaConfianza": 0.40, # confianza moderada; no equivale a ver al jugador
	"HeridaAlertaCada": 1.8,     # s mínimos entre alertas de herida del mismo zombi
	# DISTRACCIONES Y PRESIÓN COORDINADA (2026-12-23). Sin leer al jugador.
	"DistraccionFuerzaMin": 0.20, # por debajo, como mucho una mirada breve
	"DistraccionIgnorar": 0.08,  # habituado del todo: ni se gira
	"DistraccionZona": 7.5,      # studs: misma zona de habituación
	"DistraccionVentana": 2.8,   # s: impactos seguidos en esa zona
	"DistraccionDecae": 0.50,    # el peso se multiplica por esto en cada repetición
	"DistraccionCalma": 5.5,     # s sin nuevas distracciones para reiniciar
	"DistraccionCupo": 2,        # cuántos van al punto exacto; el resto, al perímetro
	"DistraccionPerimetro": 8.5, # studs alrededor del foco para flancos navegables
	"SenueloVida": 4.0,          # s que permanece el señuelo tras aparecer
	"ContencionGrupoMin": 3,     # a partir de aquí hay vigías al perder de vista
	"ContencionVigias": 2,       # máximo de vigías de perímetro / salida
	"ContencionSalida": 11.0,    # studs por el eje de huida para el puesto de vigía
	"ContencionTiempo": 8.0,     # s máximos de vigilancia antes de rendirse
}
