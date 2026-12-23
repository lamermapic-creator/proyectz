# Proyecto Z

Proyecto Z está en **V0.8.0 · Pre Pre Pre Alpha**.

Juego de zombis en tercera persona, realista y de sigilo, hecho en **Godot 4.7.2** (empezó en Roblox).
Desde **Jugar** puedes entrar en la Zona de pruebas o en el **Barrio del Canal**. En el barrio eliges **Mapa libre** (el mapa de pruebas de siempre) o **Sobrevivir**: recoges tres suministros en casas distintas y sales por el norte. Hay una moto cerca del inicio y otra al norte. Al avanzar desde la entrada sur encontrarás barreras a la izquierda, una caja y un contenedor a la derecha. Las cuatro casas contienen equipo recogible.
Todo lo que haces suena y se ve: agachado y quieto cuesta descubrirte; corriendo o disparando, te descubren enseguida.
Ver `docs/RUIDO_Y_ZOMBIS.md`.

## Abrir el proyecto
1. Instala **Godot 4.7.2** (versión estándar, no .NET): https://godotengine.org/download/archive/
2. Clona este repositorio con **GitHub Desktop** (File → Clone repository).
3. Abre Godot → **Importar** → elige el archivo `project.godot` de la carpeta clonada.
4. La primera vez tarda un poco (Godot crea su caché `.godot/`). Pulsa **F5** para jugar.

## Controles
WASD moverse · Shift correr (tumbado: reptar rápido) · Espacio saltar/sortear/trepar · C o Ctrl agacharse ·
Z cuerpo a tierra · Q/E asomarse · Rueda acercar/alejar cámara · Tab rueda de armas · I inventario · Clic der. apuntar (arma de fuego) o guardia (arma blanca o
sin arma) · Clic izq. disparar/golpear (sin arma: puñetazos) · Clic der. + Espacio bloquear (justo a tiempo: parada) · Clic der. + doble Espacio empujón · G patada (al que está en el suelo: pisotón; con otros de pie cerca, mirando hacia abajo) · R recargar ·
X apoyar el arma · F recoger · V cambiar de hombro · Colgado: A/D moverse, Espacio subir, S soltarse · Esc pausa.
Solo en el editor: F1 menú de trucos, F4 estamina infinita, F5 balas infinitas, F6 ver el ruido y el estado de los zombis,
F7 zombis sordos, F8 zombis ciegos.

### Mando Xbox / PlayStation

| Acción | Xbox | PlayStation |
|---|---|---|
| Movimiento / cámara | Palancas izquierda / derecha | Palancas izquierda / derecha |
| Alternar carrera | Clic en palanca izquierda | L3 |
| Saltar, trepar o bloquear en guardia | A | Cruz |
| Agacharse o soltar cornisa | B | Círculo |
| Recargar / interactuar | X / Y | Cuadrado / Triángulo |
| Apuntar o guardia / disparar o golpear | LT / RT | L2 / R2 |
| Rueda de armas / inventario | LB / Vista | L1 / Crear o Compartir |
| Hombro de cámara / patada | RB / clic en palanca derecha | R1 / R3 |
| Tumbarse / apoyar arma / asomarse | Cruceta arriba / abajo / lados | Cruceta arriba / abajo / lados |
| Pausa | Menú | Options |

En la [rueda de armas](docs/capturas/rueda-armas.png), selecciona con la palanca izquierda o la cruceta y confirma con A/Cruz. X/Cuadrado guarda y B/Círculo cancela. Con ratón, pulsa un sector o el centro para guardar. Con teclado, usa las flechas e Intro, Espacio para guardar y Esc para cancelar.

En la moto, RT/R2 acelera, LT/L2 frena o retrocede, A/Cruz activa el freno de mano y Y/Triángulo baja. Pulsa L3 para apuntar, R1/RB para atacar, R3 para las luces y usa la cruceta arriba o abajo para inclinarte en el aire.

## Pruebas automáticas
`tests/ejecutar_pruebas.sh <ruta a Godot 4.7.2>` importa el proyecto, compila todos los scripts, pasa las
29 pruebas de ruido, vista y zombis, las de moto, combate, ragdoll, balística y manejo (121 comprobaciones en total) y arranca
el menú y el nivel buscando errores (~6-7 minutos, sin ventana). En Windows se ejecuta con Git Bash. Detalle
en `docs/RUIDO_Y_ZOMBIS.md`, sección "Pruebas".

## Trabajar con Claude en Godot (opcional)
El proyecto incluye el plugin **Godot AI** (`addons/godot_ai`), que deja a Claude Desktop controlar el editor.
1. Instala **uv**: https://docs.astral.sh/uv/getting-started/installation/
2. Abre el proyecto en Godot; en el panel **Godot AI** debe poner "Server connected".
3. En Claude Desktop → Configuración → Desarrollador → Editar configuración, añade dentro de `"mcpServers"`
   (cambia `TU_USUARIO` por tu usuario de Windows):
```json
"godot-ai": {
  "command": "C:\\Users\\TU_USUARIO\\.local\\bin\\uvx.exe",
  "args": ["--system-certs", "--from", "godot-ai==4.3.0", "godot-ai", "attach", "--port", "8001", "--ws-port", "8002"],
  "env": {
    "UV_CACHE_DIR": "C:\\Users\\TU_USUARIO\\AppData\\Local\\uv\\cache",
    "UV_PYTHON_INSTALL_DIR": "C:\\Users\\TU_USUARIO\\AppData\\Roaming\\uv\\python"
  }
}
```
4. Reinicia Claude Desktop con Godot abierto.
5. Pide a Claude que lea **CLAUDE.md** antes de empezar: ahí están el diseño, el estado y las normas de trabajo.

## Exportar un ejecutable
Proyecto → Exportar → Windows Desktop → Exportar proyecto (sin "Exportar con depuración").
Hace falta instalar las plantillas de exportación de 4.7.2 la primera vez (Editor → Gestionar plantillas).
