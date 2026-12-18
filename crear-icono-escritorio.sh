#!/usr/bin/env bash
#
# Crea un icono lanzador en el Escritorio de forma interactiva.
# Busca automaticamente un icono para el programa (junto al ejecutable
# y en los temas de iconos) y arma el archivo .desktop.
#
# Uso:
#   ./crear-icono-escritorio.sh                              # interactivo
#   ./crear-icono-escritorio.sh /ruta/al/ejecutable          # con argumento
#
set -euo pipefail

DESKTOP_DIR="$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Escritorio")"
mkdir -p "$DESKTOP_DIR"

echo "======================================="
echo "  Crear icono en el Escritorio"
echo "======================================="
echo

# --- 1. Ejecutable ------------------------------------------------------------

exe="${1:-}"
if [ -z "$exe" ]; then
	read -rp "Ruta del ejecutable (podes arrastrarlo a la terminal): " exe
fi
exe="${exe%\"}"; exe="${exe#\"}"; exe="${exe%\'}"; exe="${exe#\'}"

if [ -z "$exe" ] || [ ! -f "$exe" ]; then
	echo "Error: '$exe' no existe." >&2
	exit 1
fi

if [ ! -x "$exe" ]; then
	read -rp "El archivo no tiene permiso de ejecucion. Le doy chmod +x? [S/n]: " fix
	if [ "${fix:-s}" != "n" ] && [ "${fix:-s}" != "N" ]; then
		chmod +x "$exe"
	else
		echo "Abortando: el lanzador necesita un archivo ejecutable." >&2
		exit 1
	fi
fi

# --- 2. Nombre del lanzador ---------------------------------------------------

base="$(basename "$exe")"
guess="${base%%.*}"
guess_pretty="$(echo "$guess" | tr '_-' ' ' | sed 's/\b\(.\)/\u\1/g')"

read -rp "Nombre para el icono [$guess_pretty]: " name
name="${name:-$guess_pretty}"

# --- 3. Buscar iconos candidatos ----------------------------------------------

echo
echo "Buscando iconos..."
exe_root="$(dirname "$exe")/.."
short="${guess%%[-_]*}"  # primera palabra del nombre: devin-desktop -> devin
mapfile -t candidates < <(
	{
		# 1. Iconos que coinciden con el nombre del programa (mas probables)
		find "$exe_root" -maxdepth 6 -type f \
			\( -iname "${guess}*.svg" -o -iname "${guess}*.png" -o \
			   -iname "${short}*.svg" -o -iname "${short}*.png" \) 2>/dev/null
		find "$HOME/.local/share/icons" /usr/share/icons /usr/share/pixmaps -type f \
			\( -iname "${guess}*.svg" -o -iname "${guess}*.png" -o \
			   -iname "${short}*.svg" -o -iname "${short}*.png" \) 2>/dev/null
		# 2. Iconos genericos del paquete (sin archivos de extensiones)
		find "$exe_root" -maxdepth 6 -type f \
			\( -iname "*icon*.svg" -o -iname "*icon*.png" \) 2>/dev/null \
			| grep -v '/extensions/'
		# 3. Iconos del sistema con nombre parecido
		find "$HOME/.local/share/icons" /usr/share/icons /usr/share/pixmaps -type f \
			\( -iname "*${guess}*.svg" -o -iname "*${guess}*.png" -o \
			   -iname "*${short}*.svg" -o -iname "*${short}*.png" \) 2>/dev/null | head -10
	} | awk '!seen[$0]++' | head -10
)

# normalizar rutas (sacar ../) para que Icon= quede limpio
for i in "${!candidates[@]}"; do
	candidates[$i]="$(realpath -m "${candidates[$i]}")"
done

icon=""
if [ "${#candidates[@]}" -gt 0 ]; then
	for i in "${!candidates[@]}"; do
		printf "  %d) %s\n" "$((i + 1))" "${candidates[$i]}"
	done
	echo "  0) otra ruta / icono generico"
	read -rp "Elegi un icono [1]: " sel
	sel="${sel:-1}"
	if [ "$sel" != "0" ] && [ "$sel" -ge 1 ] 2>/dev/null && [ "$sel" -le "${#candidates[@]}" ] 2>/dev/null; then
		icon="${candidates[$((sel - 1))]}"
	fi
fi

if [ -z "$icon" ]; then
	read -rp "Ruta de un icono (.png/.svg) o Enter para usar uno generico: " icon
	icon="${icon%\"}"; icon="${icon#\"}"; icon="${icon%\'}"; icon="${icon#\'}"
fi

if [ -n "$icon" ] && [ ! -f "$icon" ]; then
	echo "Aviso: '$icon' no existe; se usa el icono generico."
	icon=""
fi
icon_value="${icon:-application-x-executable}"

# --- 4. Comentario ------------------------------------------------------------

read -rp "Descripcion (opcional): " comment

# --- 5. Crear el .desktop -----------------------------------------------------

slug="$(echo "$name" | tr '[:upper:] ' '[:lower:]-' | tr -cd 'a-z0-9-')"
file="$DESKTOP_DIR/$slug.desktop"

# La spec de .desktop permite comillas en Exec si la ruta tiene espacios
if [[ "$exe" == *" "* ]]; then
	exec_line="Exec=\"$exe\""
else
	exec_line="Exec=$exe"
fi

cat > "$file" <<EOF
[Desktop Entry]
Type=Application
Name=$name
Comment=$comment
$exec_line
Icon=$icon_value
Terminal=false
Categories=Utility;
EOF

chmod +x "$file"
gio set "$file" metadata::trusted true 2>/dev/null || true

echo
echo "Icono creado: $file"

# --- 6. Opcional: tambien al menu de aplicaciones ------------------------------

echo
echo "Donde queres que aparezca?"
echo "  1) Solo el Escritorio"
echo "  2) Escritorio + menu de aplicaciones (tu usuario)"
echo "  3) Escritorio + menu de aplicaciones (todos los usuarios, requiere sudo)"
read -rp "Opcion [2]: " where
where="${where:-2}"

case "$where" in
	3)
		sudo cp "$file" "/usr/share/applications/$slug.desktop"
		sudo update-desktop-database /usr/share/applications 2>/dev/null || true
		echo "Agregado al menu para todos los usuarios."
		;;
	1 | n | N | no) ;;
	*)
		mkdir -p "$HOME/.local/share/applications"
		cp "$file" "$HOME/.local/share/applications/$slug.desktop"
		update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
		echo "Agregado al menu (buscalo como '$name')."
		;;
esac

echo "Listo. El icono ya esta en tu Escritorio."
