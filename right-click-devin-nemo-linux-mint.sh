#!/usr/bin/env bash
#
# Añade "Abrir en Devin" al menú de click derecho de Nemo (Linux Mint / Cinnamon).
#
# Uso:
#   ./install-devin-nemo.sh                          # autodetecta Devin
#   ./install-devin-nemo.sh /ruta/a/Devin/bin/devin-desktop
#
# Crea:
#   ~/.local/share/nemo/actions/devin-folder.nemo_action  -> click derecho sobre una carpeta
#   ~/.local/share/nemo/actions/devin-aqui.nemo_action    -> click derecho en espacio vacio
#   ~/.local/share/icons/hicolor/scalable/apps/devin.svg  -> icono del menu
#   ~/.local/bin/devin                                    -> comando de terminal (devin .)
#
set -euo pipefail

# --- 1. Localizar el ejecutable de Devin -------------------------------------

DEVIN_LAUNCHER="${1:-}"

if [ -z "$DEVIN_LAUNCHER" ]; then
	for candidate in \
		"$HOME/Escritorio/Devin/bin/devin-desktop" \
		"$HOME/Desktop/Devin/bin/devin-desktop" \
		"$HOME/Devin/bin/devin-desktop" \
		"/opt/Devin/bin/devin-desktop" \
		"/opt/devin-desktop/bin/devin-desktop"; do
		if [ -x "$candidate" ]; then
			DEVIN_LAUNCHER="$candidate"
			break
		fi
	done
fi

if [ -z "$DEVIN_LAUNCHER" ] || [ ! -x "$DEVIN_LAUNCHER" ]; then
	echo "Error: no se encontro el ejecutable devin-desktop." >&2
	echo "Pasalo como argumento: $0 /ruta/a/Devin/bin/devin-desktop" >&2
	exit 1
fi

DEVIN_ROOT="$(cd "$(dirname "$DEVIN_LAUNCHER")/.." && pwd)"
DEVIN_ICON="$DEVIN_ROOT/resources/app/out/media/code-icon.svg"

echo "Devin encontrado en: $DEVIN_LAUNCHER"

# --- 2. Icono ----------------------------------------------------------------

if [ -f "$DEVIN_ICON" ]; then
	mkdir -p "$HOME/.local/share/icons/hicolor/scalable/apps"
	cp "$DEVIN_ICON" "$HOME/.local/share/icons/hicolor/scalable/apps/devin.svg"
	gtk-update-icon-cache -f -t "$HOME/.local/share/icons/hicolor" 2>/dev/null || true
	ICON_NAME="devin"
	echo "Icono instalado."
else
	ICON_NAME="applications-development"
	echo "Aviso: no se encontro el icono, se usara uno generico."
fi

# --- 3. Acciones de Nemo ------------------------------------------------------

if ! command -v nemo >/dev/null 2>&1; then
	echo "Aviso: Nemo no esta instalado; se crean las acciones igualmente."
fi

ACTIONS_DIR="$HOME/.local/share/nemo/actions"
mkdir -p "$ACTIONS_DIR"

cat > "$ACTIONS_DIR/devin-folder.nemo_action" <<EOF
[Nemo Action]
Name=Abrir en Devin
Comment=Abre esta carpeta en Devin
Exec=$DEVIN_LAUNCHER %F
Icon-Name=$ICON_NAME
Selection=any
Extensions=dir;
EOF

cat > "$ACTIONS_DIR/devin-aqui.nemo_action" <<EOF
[Nemo Action]
Name=Abrir Devin aquí
Comment=Abre la carpeta actual en Devin
Exec=$DEVIN_LAUNCHER %P
Icon-Name=$ICON_NAME
Selection=none
Extensions=dir;
EOF

echo "Acciones creadas en $ACTIONS_DIR"

# --- 4. Comando 'devin' en el PATH -------------------------------------------

mkdir -p "$HOME/.local/bin"
ln -sf "$DEVIN_LAUNCHER" "$HOME/.local/bin/devin"

if ! echo "$PATH" | tr ':' '\n' | grep -qx "$HOME/.local/bin"; then
	echo "Aviso: ~/.local/bin no esta en tu PATH (añadelo en ~/.profile si quieres usar 'devin')."
else
	echo "Comando 'devin' disponible en ~/.local/bin/devin"
fi

# --- 5. Reiniciar Nemo --------------------------------------------------------

if pgrep -x nemo >/dev/null 2>&1; then
	nemo -q 2>/dev/null || true
	echo "Nemo reiniciado. Abre el explorador y haz click derecho en una carpeta."
else
	echo "Abre el explorador de archivos y haz click derecho en una carpeta."
fi

echo "Listo."
