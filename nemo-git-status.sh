#!/usr/bin/env bash
#
# Agrega indicadores de estado git (emblems) a los iconos de Nemo:
#
#   circulo verde con tilde    -> archivo/carpeta trackeado y sin cambios (subido)
#   circulo naranja con flecha -> cualquier cosa no subida: cambios, untracked o commits sin push
#   circulo gris oscuro con -  -> ignorado por .gitignore
#
# Uso:
#   ./nemo-git-emblems-linux-mint.sh           # instalar
#   ./nemo-git-emblems-linux-mint.sh --remove  # desinstalar
#
set -euo pipefail

EXT_DIR="$HOME/.local/share/nemo-python/extensions"
EXT_FILE="$EXT_DIR/git-status-emblems.py"
EMB_DIR="$HOME/.local/share/icons/hicolor/scalable/emblems"
EMBLEMS=(emblem-git-clean.svg emblem-git-dirty.svg emblem-git-ignored.svg)

# --- Desinstalar ---------------------------------------------------------------

if [ "${1:-}" = "--remove" ]; then
	rm -f "$EXT_FILE" "${EMB_DIR}"/emblem-git-*.svg
	gtk-update-icon-cache -f -t "$HOME/.local/share/icons/hicolor" 2>/dev/null || true
	nemo -q 2>/dev/null || true
	echo "Extension desinstalada. Abri Nemo de nuevo."
	exit 0
fi

echo "======================================="
echo "  Emblems de git para Nemo"
echo "======================================="
echo

# --- 1. Dependencias -------------------------------------------------------------

if ! dpkg -s python-nemo >/dev/null 2>&1; then
	echo "Instalando python-nemo..."
	sudo apt update && sudo apt install -y python-nemo
fi

if ! command -v git >/dev/null 2>&1; then
	echo "Instalando git..."
	sudo apt install -y git
fi

# --- 2. Emblemas SVG ----------------------------------------------------------------

mkdir -p "$EMB_DIR"

cat > "$EMB_DIR/emblem-git-clean.svg" <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48">
  <circle cx="24" cy="24" r="20" fill="#2ea043" stroke="#ffffff" stroke-width="2.5"/>
  <path d="M15 24 l6.5 6.5 L33 18" stroke="#ffffff" stroke-width="4.5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
</svg>
EOF

cat > "$EMB_DIR/emblem-git-dirty.svg" <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48">
  <circle cx="24" cy="24" r="20" fill="#e8720c" stroke="#ffffff" stroke-width="2.5"/>
  <path d="M24 12 L33 24 L28 24 L28 36 L20 36 L20 24 L15 24 Z" fill="#ffffff"/>
</svg>
EOF

cat > "$EMB_DIR/emblem-git-ignored.svg" <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48">
  <circle cx="24" cy="24" r="20" fill="#3b4048" stroke="#ffffff" stroke-width="2.5"/>
  <path d="M14 24 h20" stroke="#ffffff" stroke-width="5" stroke-linecap="round"/>
</svg>
EOF

gtk-update-icon-cache -f -t "$HOME/.local/share/icons/hicolor" 2>/dev/null || true
echo "Emblemas instalados en $EMB_DIR"

# --- 3. Extension de Nemo ----------------------------------------------------------

mkdir -p "$EXT_DIR"

cat > "$EXT_FILE" <<'PYEOF'
"""Emblems de estado git para Nemo.

git-clean    verde/tilde      : trackeado y limpio (subido)
git-dirty    naranja/flecha   : no subido (cambios, untracked o commits sin push)
git-ignored  gris oscuro/-    : ignorado por .gitignore
"""

import os
import subprocess
import time

from gi.repository import GObject, Nemo

TTL = 4.0          # segundos de cache de `git status`
ROOT_TTL = 60.0    # cache de rev-parse (el toplevel casi no cambia)
GIT_ENV = {"GIT_OPTIONAL_LOCKS": "0"}  # no tocar el index

_root_cache = {}    # dir -> (timestamp, toplevel | None)
_status_cache = {}  # dir -> (timestamp, {relpath: codigo}, ahead)


def _run_git(args, cwd, timeout=4):
	try:
		env = dict(os.environ)
		env.update(GIT_ENV)
		return subprocess.run(
			["git", "-C", cwd] + args, stdout=subprocess.PIPE,
			stderr=subprocess.DEVNULL, timeout=timeout, env=env,
			text=True,
		).stdout
	except Exception:
		return ""


def _repo_root(d):
	cached = _root_cache.get(d)
	if cached and time.time() - cached[0] < ROOT_TTL:
		return cached[1]
	out = _run_git(["rev-parse", "--show-toplevel"], d).strip()
	root = out or None
	_root_cache[d] = (time.time(), root)
	return root


def _dir_status(d):
	cached = _status_cache.get(d)
	if cached and time.time() - cached[0] < TTL:
		return cached[1], cached[2]

	out = _run_git(
		["-c", "core.quotepath=false",
		 "status", "--porcelain=v1", "-b", "--ignored", "-z"],
		d,
	)
	entries = {}
	ahead = False
	for rec in out.split("\0"):
		if not rec:
			continue
		if rec.startswith("##"):
			ahead = "[ahead" in rec
			continue
		if len(rec) > 3 and rec[2] == " ":
			entries[rec[3:].rstrip("/")] = rec[:2]

	_status_cache[d] = (time.time(), entries, ahead)
	return entries, ahead


def _emblem_for(path):
	if not path or "/.git/" in path or path.endswith("/.git"):
		return None

	if os.path.isdir(path):
		cwd = path
	else:
		cwd = os.path.dirname(path)
		if not cwd:
			return None

	top = _repo_root(cwd)
	if not top:
		return None

	entries, ahead = _dir_status(cwd)
	rel = os.path.relpath(path, top)

	code = entries.get(rel)
	if code == "!!":          # ignorado por .gitignore
		return "git-ignored"
	if code is not None:      # ?? untracked o cualquier cambio -> naranja
		return "git-dirty"

	# heredar estado del directorio padre (ej: archivos dentro de
	# node_modules no tienen entrada propia en git status)
	parent = os.path.dirname(rel)
	while parent and parent != ".":
		pc = entries.get(parent)
		if pc == "!!":
			return "git-ignored"
		if pc is not None:
			return "git-dirty"
		parent = os.path.dirname(parent)

	if os.path.isdir(path):
		prefix = "" if rel == "." else rel + "/"
		if (rel == "." and (ahead or entries)) or any(
			p.startswith(prefix) for p in entries
		):
			return "git-dirty"
		return "git-clean"

	# archivo sin entrada en git status -> trackeado y limpio
	return "git-clean"


class GitStatusEmblems(GObject.GObject, Nemo.InfoProvider):

	def update_file_info(self, file):
		try:
			if file.get_uri_scheme() != "file":
				return Nemo.OperationResult.COMPLETE
			location = file.get_location()
			path = location.get_path() if location else None
			emblem = _emblem_for(path)
			if emblem:
				file.add_emblem(emblem)
		except Exception:
			pass
		return Nemo.OperationResult.COMPLETE
PYEOF

python3 -m py_compile "$EXT_FILE" && echo "Extension instalada en $EXT_FILE"

# --- 4. Reiniciar Nemo -------------------------------------------------------------

nemo -q 2>/dev/null || true

echo
echo "Listo. Abri Nemo dentro de un repositorio git para ver los emblemas."
echo "Los cambios de estado se ven al refrescar la vista (F5)."
