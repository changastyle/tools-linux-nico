#!/usr/bin/env bash
#
# Cambia el panel de Cinnamon (Linux Mint) para mostrar cada ventana
# como un boton separado con su titulo ("Window list" clasico),
# en lugar de iconos agrupados por aplicacion ("Grouped window list").
#
# Uso:
#   ./panel-ventanas-separadas.sh            # ventanas separadas con titulo
#   ./panel-ventanas-separadas.sh --revert   # volver a iconos agrupados
#
set -euo pipefail

GROUPED="grouped-window-list@cinnamon.org"
CLASSIC="window-list@cinnamon.org"

if [ "${1:-}" = "--revert" ]; then
	FROM="$CLASSIC"
	TO="$GROUPED"
	echo "Volviendo a iconos agrupados (Grouped window list)..."
else
	FROM="$GROUPED"
	TO="$CLASSIC"
	echo "Cambiando a ventanas separadas con titulo (Window list)..."
fi

python3 - "$FROM" "$TO" <<'PYEOF'
import ast
import subprocess
import sys

FROM, TO = sys.argv[1], sys.argv[2]

raw = subprocess.check_output(
    ["gsettings", "get", "org.cinnamon", "enabled-applets"], text=True
).strip()

# La salida de gsettings es una lista con sintaxis compatible con Python
applets = ast.literal_eval(raw)

new_applets = []
replaced = False
max_id = 0
has_target = False

for entry in applets:
    parts = entry.split(":")
    # formato: panelN:zona:orden:uuid:id
    uuid = parts[3]
    max_id = max(max_id, int(parts[4]))
    if uuid == FROM:
        parts[3] = TO
        entry = ":".join(parts)
        replaced = True
    if uuid == TO:
        has_target = True
    new_applets.append(entry)

if not replaced:
    if has_target:
        print("Nada que hacer: el applet deseado ya esta activo.")
        sys.exit(0)
    # No habia ninguna lista de ventanas: la añadimos al final de la zona
    # izquierda del panel 1, que es donde suele ir.
    order = 0
    for entry in applets:
        parts = entry.split(":")
        if parts[0] == "panel1" and parts[1] == "left":
            order = max(order, int(parts[2]) + 1)
    new_applets.insert(
        len(new_applets),
        f"panel1:left:{order}:{TO}:{max_id + 1}",
    )
    print("No se encontro lista de ventanas; se añadio una nueva al panel.")

variant = "[" + ", ".join(repr(a) for a in new_applets) + "]"
subprocess.run(
    ["gsettings", "set", "org.cinnamon", "enabled-applets", variant],
    check=True,
)
print("Panel actualizado (el cambio se aplica al instante).")
PYEOF
