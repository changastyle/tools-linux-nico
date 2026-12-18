#!/usr/bin/env bash
#
# Agrega un archivo .desktop al menu de aplicaciones (para tu usuario
# o para todo el sistema). No crea el lanzador: solo lo registra.
#
# Uso:
#   ./only-agregar-app-al-sistema.sh                        # interactivo
#   ./only-agregar-app-al-sistema.sh /ruta/al/app.desktop   # con argumento
#
set -euo pipefail

DESKTOP_DIR="$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Escritorio")"

echo "======================================="
echo "  Agregar app al menu de aplicaciones"
echo "======================================="
echo

# --- 1. Elegir el .desktop ----------------------------------------------------

file="${1:-}"

if [ -z "$file" ]; then
	mapfile -t found < <(find "$DESKTOP_DIR" -maxdepth 1 -name '*.desktop' -type f 2>/dev/null | sort)
	if [ "${#found[@]}" -gt 0 ]; then
		echo "Lanzadores encontrados en el Escritorio:"
		for i in "${!found[@]}"; do
			printf "  %d) %s\n" "$((i + 1))" "$(basename "${found[$i]}")"
		done
		echo "  0) ingresar otra ruta"
		read -rp "Elegi uno [1]: " sel
		sel="${sel:-1}"
		if [ "$sel" != "0" ] && [ "$sel" -ge 1 ] 2>/dev/null && [ "$sel" -le "${#found[@]}" ] 2>/dev/null; then
			file="${found[$((sel - 1))]}"
		fi
	fi
fi

if [ -z "$file" ]; then
	read -rp "Ruta del archivo .desktop (podes arrastrarlo a la terminal): " file
fi
file="${file%\"}"; file="${file#\"}"; file="${file%\'}"; file="${file#\'}"

if [ -z "$file" ] || [ ! -f "$file" ]; then
	echo "Error: '$file' no existe." >&2
	exit 1
fi

if ! grep -q '^\[Desktop Entry\]' "$file"; then
	echo "Error: '$file' no parece un archivo .desktop valido (falta [Desktop Entry])." >&2
	exit 1
fi

file="$(realpath "$file")"
slug="$(basename "$file")"
app_name="$(grep -m1 '^Name=' "$file" | cut -d= -f2-)"
echo "App: ${app_name:-$slug}"
echo

# --- 2. Donde instalarla ------------------------------------------------------

echo "Para quien la queres?"
echo "  1) Solo tu usuario  (~/.local/share/applications)"
echo "  2) Todos los usuarios del sistema (/usr/share/applications, requiere sudo)"
read -rp "Opcion [1]: " scope
scope="${scope:-1}"

if [ "$scope" = "2" ]; then
	sudo cp "$file" "/usr/share/applications/$slug"
	sudo update-desktop-database /usr/share/applications 2>/dev/null || true
	echo "Instalada en /usr/share/applications/$slug"
else
	mkdir -p "$HOME/.local/share/applications"
	cp "$file" "$HOME/.local/share/applications/$slug"
	update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
	echo "Instalada en ~/.local/share/applications/$slug"
fi

echo
echo "Listo. Busca '${app_name:-$slug}' en el menu de aplicaciones."
