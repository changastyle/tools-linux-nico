# linux-basic-tools

Colección de scripts para configurar y mejorar Linux Mint (Cinnamon) rápidamente en instalaciones nuevas.

## Requisitos

- Linux Mint con Cinnamon (probado con Nemo 6.x)
- `bash`, `python3`, `gsettings` (ya vienen instalados)

## Uso

Clona el repo y dale permisos de ejecución a los scripts:

```bash
git clone https://github.com/changastyle/linux-basic-tools.git
cd linux-basic-tools
chmod +x *.sh
```

## Scripts

### `right-click-devin-nemo-linux-mint.sh`

Agrega **"Abrir en Devin"** al menú de click derecho de Nemo (el explorador de archivos de Mint).

```bash
./right-click-devin-nemo-linux-mint.sh                          # autodetecta Devin
./right-click-devin-nemo-linux-mint.sh /ruta/a/Devin/bin/devin-desktop
```

Qué hace:

- Autodetecta `devin-desktop` en rutas comunes (`~/Escritorio`, `~/Desktop`, `~/Devin`, `/opt`) o acepta la ruta como argumento
- Instala el icono `devin.svg` en el tema hicolor
- Crea la acción de Nemo **Abrir en Devin** → click derecho sobre una carpeta
- Crea el comando `devin` en `~/.local/bin` (ej: `devin .` abre la carpeta actual)
- Reinicia Nemo para aplicar los cambios

> Solo aplica para Nemo. Para Nautilus (Ubuntu/GNOME) el formato es diferente.

### `panel-ventanas-separadas.sh`

Cambia el panel inferior de Cinnamon para mostrar **cada ventana como un botón separado con su título** (Window list clásico) en lugar de íconos agrupados por aplicación.

```bash
./panel-ventanas-separadas.sh            # ventanas separadas con título
./panel-ventanas-separadas.sh --revert   # volver a íconos agrupados
```

El cambio se aplica al instante, sin reiniciar Cinnamon.

### `crear-icono-escritorio.sh`

Crea un **icono lanzador en el Escritorio** de forma interactiva a partir de la ruta de un ejecutable, buscando automáticamente un icono apropiado.

```bash
./crear-icono-escritorio.sh                              # interactivo
./crear-icono-escritorio.sh /ruta/al/ejecutable          # con argumento
```

Qué hace:

- Pide la ruta del ejecutable (o la toma como argumento)
- Propone un nombre para el lanzador
- Busca iconos candidatos: primero los que coinciden con el nombre del programa (en el paquete y en los temas de iconos), luego iconos genéricos del paquete. Elegís de una lista, ingresás una ruta manual o usás el genérico
- Crea el `.desktop` en el Escritorio con permisos y flag de confianza para que sea lanzable
- Pregunta dónde instalarlo: solo Escritorio, menú de aplicaciones (tu usuario, `~/.local/share/applications`) o todo el sistema (`/usr/share/applications`, requiere sudo)

### `only-agregar-app-al-sistema.sh`

Agrega un archivo `.desktop` existente al **menú de aplicaciones** — no crea el lanzador, solo lo registra.

```bash
./only-agregar-app-al-sistema.sh                        # interactivo (lista los .desktop del Escritorio)
./only-agregar-app-al-sistema.sh /ruta/al/app.desktop   # con argumento
```

- Sin argumentos, lista los `.desktop` que haya en el Escritorio para elegir
- Pregunta el alcance: solo tu usuario (`~/.local/share/applications`) o todos los usuarios (`/usr/share/applications`, requiere sudo)
- Valida que el archivo tenga `[Desktop Entry]` antes de instalarlo

### `snap-tienda-apps-ubuntu-en-mint.sh`

Instala **GNOME Software** (la tienda de aplicaciones de Ubuntu) en Linux Mint, que no la trae por defecto — Mint usa su propio gestor (`mintinstall`).

```bash
./snap-tienda-apps-ubuntu-en-mint.sh
```

Pregunta si quieres agregar soporte **Flatpak** (por defecto sí) e instala todo con apt.

> Requiere sudo — te pedirá la contraseña.

### `web-como-app.sh`

Convierte **cualquier sitio web en una app**: lanzador que abre la web en modo aplicación del navegador (ventana propia, sin barras), con su favicon en el menú.

```bash
./web-como-app.sh                              # interactivo
./web-como-app.sh https://chatgpt.com          # con URL
./web-como-app.sh https://chatgpt.com ChatGPT  # con URL y nombre
```

- Agrega `https://` si falta; propone un nombre a partir del dominio
- Detecta un navegador compatible con modo `--app` (Brave, Chrome, Chromium, Edge); fallback a `xdg-open`
- Descarga el favicon del sitio a `~/.local/share/icons/`
- Pregunta si instalarla para tu usuario o todo el sistema, y si querés icono en el Escritorio

### `gemini-app-linux-mint.sh`

Instala **Google Gemini como app** — un lanzador que abre `gemini.google.com` en modo aplicación del navegador (ventana propia, sin barras), con icono en el menú.

```bash
./gemini-app-linux-mint.sh
```

- Detecta automáticamente un navegador compatible con modo `--app` (Brave, Chrome, Chromium, Edge); si no hay, usa el navegador por defecto como fallback
- Descarga el icono de Gemini a `~/.local/share/icons/gemini.png`
- Crea el `.desktop` en `~/.local/share/applications` → aparece en el menú como "Gemini"
- Opcionalmente crea un icono en el Escritorio

> Para anclarla al panel: abrila y click derecho en su botón del panel → *Anclar*, o desde el menú click derecho → *Añadir al panel*.

### `nemo-git-status.sh`

Muestra el **estado git de cada archivo/carpeta en Nemo** con emblems (íconos superpuestos), estilo TortoiseGit:

| Emblem | Significa |
| --- | --- |
| Círculo verde con tilde | Trackeado y sin cambios (todo subido) |
| Círculo naranja con flecha | Cualquier cosa no subida: cambios, archivos sin agregar (untracked) o commits sin push |
| Círculo gris oscuro con `−` | Ignorado por `.gitignore` |

```bash
./nemo-git-status.sh           # instalar
./nemo-git-status.sh --remove  # desinstalar
```

- Instala una extensión de `python-nemo` en `~/.local/share/nemo-python/extensions/` y los SVG de los emblems en el tema hicolor
- Los emblems se actualizan al refrescar la vista (F5) o re-entrar a la carpeta
- Requiere `python-nemo` y `git` (los instala si faltan)

### `autostart-servicio-siempre-activo.sh`

Hace que cualquier app (un tray icon, un demonio, un script) **arranque sola con la sesión y se reinicie si crashea**, vía servicio de usuario de systemd.

```bash
./autostart-servicio-siempre-activo.sh                    # interactivo
./autostart-servicio-siempre-activo.sh "comando" "nombre" # directo
./autostart-servicio-siempre-activo.sh --remove nombre    # desinstalar
```

- Crea `~/.config/systemd/user/<nombre>.service` con `Restart=on-failure` y `RestartSec=5`
- `WantedBy=graphical-session.target` → arranca al loguearte, se detiene al cerrar sesión
- `on-failure` en vez de `always`: solo relanza ante crash — si la cerrás a propósito (o detecta instancia duplicada y sale limpia), no vuelve a abrirse en loop
- Exporta `DISPLAY`/`XAUTHORITY` para apps con GUI/tray

Gestión:

```bash
systemctl --user status nombre    # estado
systemctl --user restart nombre   # reiniciar
journalctl --user -u nombre -f    # logs en vivo
```

### `git-interactive-setup.sh`

Configura Git de forma **interactiva** — ideal si nunca te acuerdas de los comandos `git config`.

```bash
./git-interactive-setup.sh
```

Pregunta paso a paso:

- Nombre y email para commits (`user.name` / `user.email`)
- Rama inicial por defecto (`master`)
- Editor de git (`core.editor`)
- Comportamiento de `git pull`: merge o rebase
- Guardado de credenciales HTTPS: no guardar / cache 15 min / guardar en disco

Muestra la configuración actual al inicio, conserva los valores existentes con Enter, e imprime el resumen final.

### `quickactions.py` (+ editor grafico y daemon)

Sistema de **acciones rapidas**: gestos de touchpad y hotkeys de teclado configurables, con editor grafico.

```bash
./quickactions.py edit      # editor grafico (tambien desde el tray: "Gestos y hotkeys...")
./quickactions.py daemon    # daemon de gestos (arranca solo con la sesion)
./quickactions.py run <id>  # ejecuta una accion (lo invocan los hotkeys)
```

Cada accion combina:

- **Disparador**: hotkey de teclado (ej: Ctrl+Alt+M) o gesto de touchpad (swipe de 3 o 4 dedos en cualquier direccion)
- **Accion**: escribir texto (ej: tu email), ejecutar un comando, o cambiar de escritorio

Requisitos:

- Gestos: `libinput-tools` + usuario en grupo `input` (lo instala `touchpad-gestures-install.sh`)
- Escribir texto: `xdotool`
- Hotkeys: ninguno — se registran como custom keybindings nativos de Cinnamon (visibles en *Teclado → Atajos → Custom Shortcuts*)

La config se guarda en `~/.config/linux-tools/quickactions.json`. Si no hay gestos configurados, el daemon usa el comportamiento por defecto: swipe de 3 dedos horizontal = cambiar de escritorio.

### `tray-tools.py`

Icono en el system tray (un destornillador) con menu para ejecutar todos los scripts graficamente y abrir el editor de acciones rapidas. Usa `XApp.StatusIcon`, funciona en X11 y Wayland. Arranca solo con la sesion (autostart en `~/.config/autostart/linux-tools-tray.desktop`).

### `touchpad-gestures.py` / `touchpad-gestures-install.sh`

El instalador de gestos del touchpad. `touchpad-gestures.py` ahora es un wrapper del daemon de `quickactions.py`, se mantiene por compatibilidad.

```bash
./touchpad-gestures-install.sh            # instalar (requiere sudo)
./touchpad-gestures-install.sh --remove   # desinstalar
```
