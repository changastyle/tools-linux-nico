#!/usr/bin/env bash
#
# Instala Google Gemini como "app" en Linux Mint: crea un lanzador
# que abre gemini.google.com en modo aplicacion (ventana propia, sin
# barras del navegador), con su icono en el menu de aplicaciones.
# Despues podes anclarla al panel con click derecho -> Anclar.
#
# Uso:
#   ./gemini-app-linux-mint.sh
#
set -euo pipefail

URL="https://gemini.google.com/"
APP_ID="gemini"
APP_NAME="Gemini"

echo "======================================="
echo "  Instalar Gemini como app"
echo "======================================="
echo

# --- 1. Elegir navegador (modo --app necesita Chromium-family) -----------------

BROWSER=""
for b in brave-browser google-chrome google-chrome-stable chromium chromium-browser microsoft-edge; do
	if command -v "$b" >/dev/null 2>&1; then
		BROWSER="$(command -v "$b")"
		break
	fi
done

if [ -z "$BROWSER" ]; then
	echo "Aviso: no encontre Chrome/Chromium/Brave; uso el navegador por defecto"
	echo "sin modo aplicacion (se abre como pestaña normal)."
	BROWSER="xdg-open"
fi

echo "Navegador: $BROWSER"

# --- 2. Descargar el icono -----------------------------------------------------

ICON_DIR="$HOME/.local/share/icons"
ICON_PATH="$ICON_DIR/$APP_ID.png"
mkdir -p "$ICON_DIR"

if command -v curl >/dev/null 2>&1; then
	curl -fsSL "https://www.google.com/s2/favicons?domain=gemini.google.com&sz=128" \
		-o "$ICON_PATH" 2>/dev/null || true
fi

if [ -s "$ICON_PATH" ]; then
	ICON_VALUE="$APP_ID"
	echo "Icono descargado en $ICON_PATH"
else
	ICON_VALUE="web-browser"
	echo "Aviso: no se pudo descargar el icono; se usa uno generico."
fi

# --- 3. Crear el lanzador -------------------------------------------------------

APPS_DIR="$HOME/.local/share/applications"
mkdir -p "$APPS_DIR"
FILE="$APPS_DIR/$APP_ID.desktop"

if [ "$BROWSER" = "xdg-open" ]; then
	EXEC_LINE="Exec=xdg-open $URL"
else
	EXEC_LINE="Exec=$BROWSER --app=$URL"
fi

cat > "$FILE" <<EOF
[Desktop Entry]
Type=Application
Name=$APP_NAME
Comment=Google Gemini
$EXEC_LINE
Icon=$ICON_VALUE
Terminal=false
Categories=Network;
StartupWMClass=gemini.google.com
EOF

update-desktop-database "$APPS_DIR" 2>/dev/null || true
echo "Lanzador creado: $FILE"

# --- 4. Opcional: icono en el Escritorio ---------------------------------------

echo
read -rp "Queres tambien un icono en el Escritorio? [s/N]: " desk
if [ "${desk:-n}" = "s" ] || [ "${desk:-n}" = "S" ]; then
	DESKTOP_DIR="$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Escritorio")"
	cp "$FILE" "$DESKTOP_DIR/$APP_ID.desktop"
	chmod +x "$DESKTOP_DIR/$APP_ID.desktop"
	gio set "$DESKTOP_DIR/$APP_ID.desktop" metadata::trusted true 2>/dev/null || true
	echo "Icono creado en $DESKTOP_DIR"
fi

echo
echo "Listo. Busca 'Gemini' en el menu de aplicaciones."
echo "Para anclarla al panel: abrila, click derecho en su boton del panel -> Anclar,"
echo "o en el menu: click derecho sobre Gemini -> 'Añadir al panel'."
