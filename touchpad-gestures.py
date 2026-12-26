#!/usr/bin/env python3
"""
Daemon de gestos del touchpad.

NOTA: este script ahora es un wrapper de quickactions.py, que ademas
de los gestos soporta hotkeys y acciones configurables con editor
grafico (quickactions.py edit). Se mantiene por compatibilidad con
el autostart y el instalador originales.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.realpath(__file__)))
import quickactions

if __name__ == "__main__":
    quickactions.run_daemon()
