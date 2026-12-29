#!/usr/bin/env bash
#
# Crea un servicio de usuario de systemd para que una app (ej: un tray
# icon) arranque sola con la sesion y se reinicie automaticamente si
# se cae (Restart=always).
#
# Uso:
#   ./autostart-servicio-siempre-activo.sh                    # interactivo
#   ./autostart-servicio-siempre-activo.sh "comando" "nombre" # directo
#   ./autostart-servicio-siempre-activo.sh --remove nombre    # desinstalar
#
set -euo pipefail

UNIT_DIR="$HOME/.config/systemd/user"

# --- Desinstalar ---------------------------------------------------------------

if [ "${1:-}" = "--remove" ]; then
	name="${2:-}"
	[ -z "$name" ] && read -rp "Nombre del servicio a quitar: " name
	systemctl --user disable --now "$name.service" 2>/dev/null || true
	rm -f "$UNIT_DIR/$name.service"
	systemctl --user daemon-reload
	echo "Servicio '$name' eliminado."
	exit 0
fi

echo "======================================="
echo "  App siempre activa (autostart+restart)"
echo "======================================="
echo

if ! systemctl --user is-system-running >/dev/null 2>&1; then
	echo "Error: systemd --user no esta activo en esta sesion." >&2
	exit 1
fi

# --- 1. Comando -------------------------------------------------------------------

cmd="${1:-}"
if [ -z "$cmd" ]; then
	read -rp "Comando completo a ejecutar (ej: /ruta/.venv/bin/python /ruta/app.py): " cmd
fi
cmd="${cmd%\"}"; cmd="${cmd#\"}"; cmd="${cmd%\'}"; cmd="${cmd#\'}"

if [ -z "$cmd" ]; then
	echo "Error: comando vacio." >&2
	exit 1
fi

bin="$(echo "$cmd" | awk '{print $1}')"
if [ ! -x "$bin" ] && ! command -v "$bin" >/dev/null 2>&1; then
	echo "Error: '$bin' no existe o no es ejecutable." >&2
	exit 1
fi

# --- 2. Nombre del servicio ---------------------------------------------------------

guess="$(basename "$bin" | sed 's/\.[^.]*$//')"
guess="$(echo "$guess" | tr '[:upper:]_ ' '[:lower:]--' | tr -cd 'a-z0-9-')"
read -rp "Nombre del servicio [${2:-$guess}]: " name
name="${name:-${2:-$guess}}"
name="$(echo "$name" | tr '[:upper:]_ ' '[:lower:]--' | tr -cd 'a-z0-9-')"

if [ -f "$UNIT_DIR/$name.service" ]; then
	read -rp "Ya existe '$name.service'. Sobrescribir? [S/n]: " ow
	if [ "${ow:-s}" = "n" ] || [ "${ow:-s}" = "N" ]; then
		exit 0
	fi
fi

# --- 3. Crear el servicio -------------------------------------------------------------

mkdir -p "$UNIT_DIR"

cat > "$UNIT_DIR/$name.service" <<EOF
[Unit]
Description=$name (siempre activo)
After=graphical-session.target
PartOf=graphical-session.target

[Service]
ExecStart=$cmd
Restart=on-failure
RestartSec=5
Environment=DISPLAY=:0
Environment=XAUTHORITY=%h/.Xauthority

[Install]
WantedBy=graphical-session.target
EOF

systemctl --user daemon-reload
systemctl --user enable --now "$name.service"

echo
echo "Servicio instalado y corriendo: $name.service"
echo
echo "Comandos utiles:"
echo "  systemctl --user status $name      # ver estado"
echo "  systemctl --user restart $name     # reiniciar"
echo "  systemctl --user stop $name        # parar"
echo "  journalctl --user -u $name -f      # ver logs en vivo"
echo "  $0 --remove $name                  # desinstalar"
