#!/usr/bin/env bash
#
# Convierte cualquier sitio web en una "app" de Linux Mint: crea un
# lanzador que abre la web en modo aplicacion del navegador (ventana
# propia, sin barras), con su favicon en el menu de aplicaciones.
#
# Uso:
#   ./web-como-app.sh                              # interactivo
#   ./web-como-app.sh https://chatgpt.com          # con URL
#   ./web-como-app.sh https://chatgpt.com ChatGPT  # con URL y nombre
#
set -euo pipefail

echo "======================================="
echo "  Agregar una web como app"
echo "======================================="
echo

# --- 1. URL -------------------------------------------------------------------

url="${1:-}"
if [ -z "$url" ]; then
	read -rp "URL del sitio (ej: https://chatgpt.com): " url
fi

# agregar https:// si falta
case "$url" in
	http://* | https://*) ;;
	*) url="https://$url" ;;
esac

host="$(echo "$url" | sed -E 's|^https?://||; s|/.*$||; s|^www\.||')"
if [ -z "$host" ]; then
	echo "Error: URL invalida." >&2
	exit 1
fi

# --- 2. Nombre -----------------------------------------------------------------

# nombre por defecto: primera parte del dominio, capitalizada
guess="$(echo "$host" | cut -d. -f1 | sed 's/\b\(.\)/\u\1/')"
if [ -n "${2:-}" ]; then
	name="$2"
else
	read -rp "Nombre de la app [$guess]: " name
	name="${name:-$guess}"
fi

slug="$(echo "$name" | tr '[:upper:] ' '[:lower:]-' | tr -cd 'a-z0-9-')"
[ -z "$slug" ] && slug="$(echo "$host" | tr '.-' '-')"

# --- 3. Navegador (modo --app necesita Chromium-family) -------------------------

BROWSER=""
for b in brave-browser google-chrome google-chrome-stable chromium chromium-browser microsoft-edge; do
	if command -v "$b" >/dev/null 2>&1; then
		BROWSER="$(command -v "$b")"
		break
	fi
done

if [ -z "$BROWSER" ]; then
	echo "Aviso: no encontre Chrome/Chromium/Brave; se abrira como pestaña normal."
	BROWSER="xdg-open"
fi
echo "Navegador: $BROWSER"

# --- 4. Icono (favicon via servicio de Google) -----------------------------------

ICON_DIR="$HOME/.local/share/icons"
ICON_PATH="$ICON_DIR/$slug.png"
mkdir -p "$ICON_DIR"

if command -v curl >/dev/null 2>&1; then
	curl -fsSL "https://www.google.com/s2/favicons?domain=$host&sz=128" \
		-o "$ICON_PATH" 2>/dev/null || true
fi

if [ -s "$ICON_PATH" ]; then
	ICON_VALUE="$slug"
	echo "Icono descargado: $ICON_PATH"
else
	ICON_VALUE="web-browser"
	echo "Aviso: no se pudo descargar el favicon; se usa un icono generico."
fi

# --- 5. Crear el .desktop --------------------------------------------------------

if [ "$BROWSER" = "xdg-open" ]; then
	EXEC_LINE="Exec=xdg-open $url"
else
	EXEC_LINE="Exec=$BROWSER --app=$url"
fi

tmp="$(mktemp)"
cat > "$tmp" <<EOF
[Desktop Entry]
Type=Application
Name=$name
Comment=$url
$EXEC_LINE
Icon=$ICON_VALUE
Terminal=false
Categories=Network;
StartupWMClass=$host
EOF

# --- 6. Donde instalarlo ---------------------------------------------------------

echo
echo "Donde lo instalo?"
echo "  1) Menu de aplicaciones (tu usuario)"
echo "  2) Menu de aplicaciones (todos los usuarios, requiere sudo)"
read -rp "Opcion [1]: " scope
scope="${scope:-1}"

if [ "$scope" = "2" ]; then
	sudo cp "$tmp" "/usr/share/applications/$slug.desktop"
	sudo update-desktop-database /usr/share/applications 2>/dev/null || true
	echo "Instalada en /usr/share/applications/$slug.desktop"
else
	mkdir -p "$HOME/.local/share/applications"
	cp "$tmp" "$HOME/.local/share/applications/$slug.desktop"
	update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
	echo "Instalada en ~/.local/share/applications/$slug.desktop"
fi

# --- 7. Opcional: icono en el Escritorio ------------------------------------------

read -rp "Icono tambien en el Escritorio? [s/N]: " desk
if [ "${desk:-n}" = "s" ] || [ "${desk:-n}" = "S" ]; then
	DESKTOP_DIR="$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Escritorio")"
	mkdir -p "$DESKTOP_DIR"
	cp "$tmp" "$DESKTOP_DIR/$slug.desktop"
	chmod +x "$DESKTOP_DIR/$slug.desktop"
	gio set "$DESKTOP_DIR/$slug.desktop" metadata::trusted true 2>/dev/null || true
	echo "Icono creado en $DESKTOP_DIR"
fi

rm -f "$tmp"

echo
echo "Listo. Busca '$name' en el menu de aplicaciones."
echo "Para anclarla al panel: click derecho en el menu -> 'Añadir al panel'."
