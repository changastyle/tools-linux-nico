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
- Crea dos acciones de Nemo:
  - **Abrir en Devin** → click derecho sobre una carpeta
  - **Abrir Devin aquí** → click derecho en espacio vacío dentro de una carpeta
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
- Opcionalmente lo agrega también al menú de aplicaciones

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
