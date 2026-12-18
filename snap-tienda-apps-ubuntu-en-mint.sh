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
