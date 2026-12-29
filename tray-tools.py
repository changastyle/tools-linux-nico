#!/usr/bin/env python3
"""
Tray icon para ejecutar los scripts de tools-linux-nico graficamente.

Usa XApp.StatusIcon (la libreria de Linux Mint), que funciona tanto
en X11 como en Wayland. Cada item del menu abre el script en una
ventana de terminal, ya que varios scripts son interactivos.

Uso:
    ./tray-tools.py
"""
import os
import subprocess
import sys

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("XApp", "1.0")
from gi.repository import Gtk, XApp, GLib

SCRIPT_DIR = os.path.dirname(os.path.realpath(__file__))

# Nombres amigables y descripciones para los scripts conocidos.
# Cualquier otro .sh de la carpeta se lista igual, con su nombre de archivo.
INFO = {
    "right-click-devin-nemo-linux-mint.sh": (
        "Abrir en Devin (click derecho Nemo)",
        "Agrega 'Abrir en Devin' al menu de click derecho de Nemo",
    ),
    "panel-ventanas-separadas.sh": (
        "Panel: ventanas separadas",
        "Cada ventana como boton separado con titulo en el panel",
    ),
    "crear-icono-escritorio.sh": (
        "Crear icono en el Escritorio",
        "Crea un lanzador de escritorio a partir de un ejecutable",
    ),
    "only-agregar-app-al-sistema.sh": (
        "Agregar app al menu",
        "Registra un .desktop existente en el menu de aplicaciones",
    ),
    "snap-tienda-apps-ubuntu-en-mint.sh": (
        "Instalar tienda GNOME Software",
        "Instala la tienda de apps de Ubuntu (con opcion Flatpak)",
    ),
    "web-como-app.sh": (
        "Convertir web en app",
        "Crea un lanzador que abre un sitio web en modo aplicacion",
    ),
    "gemini-app-linux-mint.sh": (
        "Instalar Gemini como app",
        "Lanzador de gemini.google.com en modo aplicacion",
    ),
    "git-interactive-setup.sh": (
        "Configurar Git interactivamente",
        "Asistente paso a paso para git config",
    ),
}

TERMINAL = "x-terminal-emulator"


def run_script(path):
    """Abre el script en una ventana de terminal."""
    subprocess.Popen(
        [TERMINAL, "--", "bash", "-c", f'"{path}"; echo; echo "---"; read -p "Presiona Enter para cerrar..."'],
        cwd=SCRIPT_DIR,
    )


def build_menu():
    menu = Gtk.Menu()

    header = Gtk.MenuItem(label="Linux Tools")
    header.set_sensitive(False)
    menu.append(header)
    menu.append(Gtk.SeparatorMenuItem())

    scripts = sorted(f for f in os.listdir(SCRIPT_DIR) if f.endswith(".sh"))
    for filename in scripts:
        label, tooltip = INFO.get(filename, (filename, ""))
        item = Gtk.MenuItem(label=label)
        if tooltip:
            item.set_tooltip_text(tooltip)
        item.connect("activate", lambda _i, f=filename: run_script(os.path.join(SCRIPT_DIR, f)))
        menu.append(item)

    # Caso especial: revertir el panel tambien es util tenerlo a mano
    if "panel-ventanas-separadas.sh" in scripts:
        item = Gtk.MenuItem(label="Panel: revertir a iconos agrupados")
        item.set_tooltip_text("Vuelve el panel a iconos agrupados por aplicacion")
        path = os.path.join(SCRIPT_DIR, "panel-ventanas-separadas.sh")
        item.connect(
            "activate",
            lambda _i, p=path: subprocess.Popen(
                [TERMINAL, "--", "bash", "-c", f'"{p}" --revert; echo; read -p "Presiona Enter para cerrar..."'],
                cwd=SCRIPT_DIR,
            ),
        )
        menu.append(item)

    menu.append(Gtk.SeparatorMenuItem())

    qa = os.path.join(SCRIPT_DIR, "quickactions.py")
    if os.path.exists(qa):
        item = Gtk.MenuItem(label="Gestos y hotkeys…")
        item.set_tooltip_text("Editor de acciones rapidas: gestos de touchpad y hotkeys de teclado")
        item.connect(
            "activate",
            lambda _i, p=qa: subprocess.Popen(["python3", p, "edit"], cwd=SCRIPT_DIR),
        )
        menu.append(item)
        menu.append(Gtk.SeparatorMenuItem())

    quit_item = Gtk.MenuItem(label="Salir")
    quit_item.connect("activate", lambda _i: Gtk.main_quit())
    menu.append(quit_item)

    menu.show_all()
    return menu


def main():
    icon = XApp.StatusIcon()
    screwdriver = os.path.expanduser("~/.local/share/icons/screwdriver.png")
    icon.set_icon_name(screwdriver if os.path.exists(screwdriver) else "utilities-terminal")
    icon.set_tooltip_text("Linux Tools - scripts")
    icon.set_primary_menu(build_menu())
    # Click izquierdo tambien abre el menu (comportamiento habitual en tray)
    icon.set_secondary_menu(build_menu())

    GLib.set_application_name("linux-tools-tray")
    print("Tray icon iniciado. Cerrar desde el menu del icono -> Salir.")
    Gtk.main()


if __name__ == "__main__":
    main()
