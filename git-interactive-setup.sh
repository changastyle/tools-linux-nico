#!/usr/bin/env bash
#
# Configura Git de forma interactiva (Linux Mint / cualquier Linux).
# Pregunta nombre, email y opciones comunes sin tener que acordarte
# de los comandos.
#
# Uso:
#   ./git-interactive-setup.sh
#
set -euo pipefail

if ! command -v git >/dev/null 2>&1; then
	echo "Error: git no esta instalado. Instalalo con: sudo apt install git" >&2
	exit 1
fi

echo "======================================="
echo "  Configuracion interactiva de Git"
echo "======================================="
echo
echo "Configuracion actual:"
git config --global --list 2>/dev/null | grep -E 'user\.|init\.|pull\.|credential\.|core\.editor' || echo "  (vacia)"
echo

get() { git config --global "$1" 2>/dev/null || true; }

# --- user.name ---------------------------------------------------------------

cur_name="$(get user.name)"
read -rp "Tu nombre para los commits${cur_name:+ [$cur_name]}: " name
name="${name:-$cur_name}"
if [ -z "$name" ]; then
	echo "Error: el nombre no puede quedar vacio." >&2
	exit 1
fi
git config --global user.name "$name"

# --- user.email --------------------------------------------------------------

cur_email="$(get user.email)"
read -rp "Tu email para los commits${cur_email:+ [$cur_email]}: " email
email="${email:-$cur_email}"
if [ -z "$email" ]; then
	echo "Error: el email no puede quedar vacio." >&2
	exit 1
fi
git config --global user.email "$email"

# --- Rama inicial por defecto -------------------------------------------------

cur_branch="$(get init.defaultBranch)"
read -rp "Rama inicial para repos nuevos [${cur_branch:-master}]: " branch
branch="${branch:-${cur_branch:-master}}"
git config --global init.defaultBranch "$branch"

# --- Editor por defecto -------------------------------------------------------

cur_editor="$(get core.editor)"
read -rp "Editor de git (nano, vim, devin-desktop --wait...)${cur_editor:+ [$cur_editor]} [nano]: " editor
editor="${editor:-${cur_editor:-nano}}"
git config --global core.editor "$editor"

# --- pull.rebase --------------------------------------------------------------

cur_pull="$(get pull.rebase)"
echo
echo "Cuando haces 'git pull' con commits locales, que prefieres?"
echo "  1) merge   (clasico, crea commit de merge)"
echo "  2) rebase  (reaplica tus commits encima, historial lineal)"
read -rp "Opcion${cur_pull:+ [actual: $cur_pull]} [1]: " pull_opt
case "${pull_opt:-1}" in
	2 | rebase) git config --global pull.rebase true ;;
	*)          git config --global pull.rebase false ;;
esac

# --- Credenciales HTTPS -------------------------------------------------------

cur_cred="$(get credential.helper)"
echo
echo "Guardar credenciales HTTPS (token de GitHub, etc.)?"
echo "  1) no guardar"
echo "  2) cache en memoria (15 min)"
echo "  3) guardar en disco (comodo pero en texto plano)"
read -rp "Opcion${cur_cred:+ [actual: $cur_cred]} [2]: " cred_opt
case "${cred_opt:-2}" in
	1 | no | none) git config --global --unset-all credential.helper 2>/dev/null || true ;;
	3 | store)     git config --global credential.helper store ;;
	*)             git config --global credential.helper cache ;;
esac

# --- Resumen ------------------------------------------------------------------

echo
echo "======================================="
echo "  Configuracion aplicada:"
echo "======================================="
git config --global --list | grep -E 'user\.|init\.|pull\.|credential\.|core\.editor'
echo
echo "Listo. Ya puedes hacer commits."
