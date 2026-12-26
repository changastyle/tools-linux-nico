#!/usr/bin/env bash
#
# Instala el daemon de gestos del touchpad (touchpad-gestures.py):
# swipe de 3 dedos izquierda/derecha para cambiar de escritorio virtual.
#
# Uso:
#   ./touchpad-gestures-install.sh            # instalar
#   ./touchpad-gestures-install.sh --remove   # desinstalar
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AUTOSTART_DIR="$HOME/.config/autostart"
AUTOSTART_FILE="$AUTOSTART_DIR/touchpad-gestures.desktop"

if [ "${1:-}" = "--remove" ]; then
	echo "Desinstalando..."
	rm -f "$AUTOSTART_FILE"
	pkill -f "touchpad-gesture[s].py" 2>/dev/null || true
	echo "Listo. El daemon ya no arrancara con la sesion."
	echo "(el paquete libinput-tools y el grupo input quedan, no molestan)"
	exit 0
fi

echo "============================================="
echo "  Gestos de touchpad: swipe 3 dedos"
echo "============================================="
echo

# 1. libinput-tools
if command -v libinput >/dev/null 2>&1; then
	echo "[ok] libinput ya esta instalado"
else
	echo "[..] Instalando libinput-tools..."
	sudo apt update && sudo apt install -y libinput-tools
fi

# 2. grupo input
if id -nG "$USER" | tr ' ' '\n' | grep -qx input; then
	echo "[ok] el usuario ya esta en el grupo input"
else
	echo "[..] Agregando $USER al grupo input..."
	sudo usermod -aG input "$USER"
	NEED_RELOGIN=1
fi

# 3. autostart
mkdir -p "$AUTOSTART_DIR"
cat > "$AUTOSTART_FILE" <<EOF
[Desktop Entry]
Type=Application
Name=Touchpad Gestures
Comment=Swipe de 3 dedos para cambiar de escritorio virtual
Exec=python3 $SCRIPT_DIR/touchpad-gestures.py
Icon=input-touchpad
X-GNOME-Autostart-enabled=true
NoDisplay=true
EOF
echo "[ok] autostart creado en $AUTOSTART_FILE"

# 4. probar ahora
echo
echo "Iniciando el daemon para probarlo..."
pkill -f "touchpad-gesture[s].py" 2>/dev/null || true
setsid python3 "$SCRIPT_DIR/touchpad-gestures.py" >/tmp/touchpad-gestures.log 2>&1 &
sleep 1

if grep -q "sin permiso" /tmp/touchpad-gestures.log 2>/dev/null; then
	echo
	echo "============================================="
	echo "  ATENCION: falta un paso"
	echo "============================================="
	echo "Te agregue al grupo input, pero los grupos se"
	echo "aplican al INICIAR SESION. Cerra sesion y entra"
	echo "de nuevo (no hace falta reiniciar) y el daemon"
	echo "va a arrancar solo."
elif grep -q "Escuchando gestos" /tmp/touchpad-gestures.log 2>/dev/null; then
	echo
	echo "============================================="
	echo "  Listo!"
	echo "============================================="
	echo "El daemon ya esta corriendo. Probalo: swipe de"
	echo "3 dedos a izquierda/derecha en el touchpad."
	echo
	echo "Si no responde, mira el log: /tmp/touchpad-gestures.log"
fi
