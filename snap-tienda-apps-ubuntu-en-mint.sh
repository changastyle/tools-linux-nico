#!/usr/bin/env bash
#
# Instala GNOME Software (la "tienda de aplicaciones" de Ubuntu) en
# Linux Mint, que no la trae por defecto. Opcionalmente agrega
# soporte para Flatpak.
#
# Uso:
#   ./tienda-ubuntu-linux-mint.sh
#
set -euo pipefail

echo "======================================="
echo "  Tienda de aplicaciones en Linux Mint"
echo "======================================="
echo

if ! grep -qi 'ID=linuxmint' /etc/os-release 2>/dev/null; then
	echo "Aviso: no parece ser Linux Mint; el script continua igualmente."
	echo
fi

if ! command -v apt >/dev/null 2>&1; then
	echo "Error: este script necesita apt (Debian/Ubuntu/Mint)." >&2
	exit 1
fi

PKGS=(gnome-software)

read -rp "Agregar soporte Flatpak en la tienda? [S/n]: " flatpak
if [ "${flatpak:-s}" != "n" ] && [ "${flatpak:-s}" != "N" ]; then
	PKGS+=(gnome-software-plugin-flatpak flatpak)
fi

read -rp "Agregar soporte Snap? [S/n]: " snap
if [ "${snap:-s}" != "n" ] && [ "${snap:-s}" != "N" ]; then
	# Linux Mint bloquea snapd con un pin negativo de apt; hay que
	# quitar ese archivo antes de poder instalarlo.
	NOSNAP=/etc/apt/preferences.d/nosnap.pref
	if [ -f "$NOSNAP" ]; then
		echo
		echo "Quitando el bloqueo de snap de Linux Mint ($NOSNAP)..."
		sudo mv "$NOSNAP" "$NOSNAP.bak"
		echo "(backup en $NOSNAP.bak — restaurarlo revierte el bloqueo)"
	fi
	PKGS+=(snapd gnome-software-plugin-snap)
fi

echo
echo "Instalando: ${PKGS[*]}"
sudo apt update
sudo apt install -y "${PKGS[@]}"

echo
echo "======================================="
echo "  Instalacion completa"
echo "======================================="
echo
echo "Busca 'Software' en el menu de aplicaciones (icono de bolsa)."
if command -v snap >/dev/null 2>&1; then
	echo
	echo "Snap instalado. Nota: para que /snap/bin quede en el PATH"
	echo "hay que cerrar y reabrir la sesion (una sola vez)."
	echo "Probalo con: snap install hello-world"
fi
