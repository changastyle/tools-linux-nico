#!/usr/bin/env python3
"""
Gestos de touchpad + hotkeys de teclado configurables para Linux Mint (Cinnamon).

Un solo archivo, tres modos:

  quickactions.py daemon      # escucha gestos del touchpad (3 y 4 dedos)
  quickactions.py edit        # editor grafico para configurar acciones
  quickactions.py run <id>    # ejecuta una accion (lo invocan los hotkeys)

Cada accion tiene un disparador (gesto de touchpad o hotkey) y una accion
(escribir texto, ejecutar comando, cambiar de escritorio).

La config se guarda en ~/.config/linux-tools/quickactions.json
Los hotkeys se registran como custom keybindings nativos de Cinnamon.
Los gestos requieren: libinput-tools + usuario en grupo input.
Escribir texto requiere: xdotool.
"""
import json
import os
import re
import subprocess
import sys
import time
import uuid

CONFIG_DIR = os.path.expanduser("~/.config/linux-tools")
CONFIG_FILE = os.path.join(CONFIG_DIR, "quickactions.json")
SELF = os.path.realpath(__file__)

GESTURES = {
    "swipe-3-left": "3 dedos: izquierda",
    "swipe-3-right": "3 dedos: derecha",
    "swipe-3-up": "3 dedos: arriba",
    "swipe-3-down": "3 dedos: abajo",
    "swipe-4-left": "4 dedos: izquierda",
    "swipe-4-right": "4 dedos: derecha",
    "swipe-4-up": "4 dedos: arriba",
    "swipe-4-down": "4 dedos: abajo",
}

ACTION_TYPES = {
    "type-text": "Escribir texto",
    "run-command": "Ejecutar comando",
    "workspace": "Cambiar de escritorio",
}

# Umbral bajo: en touchpads chicos (~110mm) un swipe de 3 dedos recorre
# pocos mm, con 25mm se rechazaban la mayoria de los gestos validos.
THRESHOLD_MM = 12.0
COOLDOWN_S = 0.4


# ---------------------------------------------------------------- config

def load_config():
    try:
        with open(CONFIG_FILE) as f:
            cfg = json.load(f)
        return cfg if isinstance(cfg.get("actions"), list) else {"actions": []}
    except (FileNotFoundError, json.JSONDecodeError):
        return {"actions": []}


def save_config(cfg):
    os.makedirs(CONFIG_DIR, exist_ok=True)
    with open(CONFIG_FILE, "w") as f:
        json.dump(cfg, f, indent=2, ensure_ascii=False)


def trigger_label(tr):
    if tr.get("type") == "hotkey":
        return "⌨ " + pretty_accel(tr.get("binding", ""))
    return "👆 " + GESTURES.get(tr.get("gesture", ""), tr.get("gesture", ""))


def pretty_accel(accel):
    return accel.replace("<Control>", "Ctrl+").replace("<Alt>", "Alt+").replace("<Shift>", "Shift+").replace("<Super>", "Super+").strip("+")


def action_label(ac):
    t = ac.get("type")
    if t == "type-text":
        text = ac.get("text", "")
        return "Escribir: " + (text[:30] + "…" if len(text) > 30 else text)
    if t == "run-command":
        return "Ejecutar: " + ac.get("command", "")
    if t == "workspace":
        return "Escritorio " + ("siguiente" if ac.get("direction") == "next" else "anterior")
    return t or "?"


# ---------------------------------------------------------------- ejecucion

def execute_action(ac):
    t = ac.get("type")
    if t == "type-text":
        # pequena espera para que el usuario suelte las teclas del hotkey
        time.sleep(0.15)
        subprocess.Popen(["xdotool", "type", "--delay", "25", "--", ac.get("text", "")])
    elif t == "run-command":
        subprocess.Popen(ac.get("command", ""), shell=True,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    elif t == "workspace":
        direction = +1 if ac.get("direction") == "next" else -1
        js = (
            "(()=>{let wm=global.workspace_manager;"
            "let i=wm.get_active_workspace_index();"
            "let n=wm.get_n_workspaces();"
            f"let t=i+({direction});"
            "if(t>=0&&t<n){wm.get_workspace_by_index(t).activate(global.get_current_time())}"
            "return ''})()"
        )
        r = subprocess.run(
            ["gdbus", "call", "--session", "--dest", "org.Cinnamon",
             "--object-path", "/org/Cinnamon", "--method", "org.Cinnamon.Eval", js],
            capture_output=True, text=True, timeout=5,
        )
        print(f"workspace switch result: {r.stdout.strip()} {r.stderr.strip()}", flush=True)


def run_action(action_id):
    for a in load_config()["actions"]:
        if a.get("id") == action_id:
            execute_action(a.get("action", {}))
            return
    print(f"accion desconocida: {action_id}", file=sys.stderr)
    sys.exit(1)


# ---------------------------------------------------------------- hotkeys de cinnamon

def _gsettings_get(schema_key):
    out = subprocess.run(
        ["gsettings", "get"] + schema_key,
        capture_output=True, text=True,
    ).stdout.strip()
    return out


def _gsettings_set(*args):
    subprocess.run(["gsettings", "set"] + list(args), check=True,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def _parse_strv(out):
    try:
        val = eval(out)  # formato gvariant simple, ej: ['a', 'b']
        return val if isinstance(val, list) else []
    except Exception:
        return []


def apply_hotkeys(cfg):
    """Registra los hotkeys como custom keybindings de Cinnamon.

    Cinnamon exige entradas con nombre 'custom<N>' (sin ese formato el
    panel de keyboard settings crashea y los bindings quedan huerfanos).
    Las entradas nuestras se identifican porque su command contiene
    'quickactions.py run'; las del usuario se preservan intactas.
    """
    parent = "org.cinnamon.desktop.keybindings"
    schema = "org.cinnamon.desktop.keybindings.custom-keybinding"
    base = "/org/cinnamon/desktop/keybindings/custom-keybindings"

    current = _parse_strv(_gsettings_get([parent, "custom-list"]))

    # separar entradas nuestras de las del usuario
    others, used_nums = [], set()
    for entry in current:
        if entry == "__dummy__":
            others.append(entry)
            continue
        path = f"{base}/{entry}/"
        command = _gsettings_get([schema + ":" + path, "command"]).strip("'\"")
        if "quickactions.py" in command:
            # entrada nuestra: borrar el schema (queda huerfano si no)
            for key in ("name", "command", "binding"):
                subprocess.run(["gsettings", "reset", schema + ":" + path, key],
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        else:
            others.append(entry)
        m = re.fullmatch(r"custom(\d+)", entry)
        if m:
            used_nums.add(int(m.group(1)))

    # asignar numeros libres y escribir los schemas ANTES de actualizar la lista
    ours = []
    for a in cfg["actions"]:
        tr = a.get("trigger", {})
        if tr.get("type") != "hotkey" or not tr.get("binding"):
            continue
        n = 0
        while n in used_nums:
            n += 1
        used_nums.add(n)
        entry = f"custom{n}"
        ours.append(entry)
        path = f"{base}/{entry}/"
        _gsettings_set(schema + ":" + path, "name", a.get("name", "quickaction"))
        _gsettings_set(schema + ":" + path, "command", f"{sys.executable} {SELF} run {a['id']}")
        _gsettings_set(schema + ":" + path, "binding", f"['{tr['binding']}']")

    newlist = others + ours
    if newlist:
        glib_list = "[" + ", ".join(f"'{c}'" for c in newlist) + "]"
        _gsettings_set(parent, "custom-list", glib_list)
    else:
        _gsettings_set(parent, "custom-list", "@as []")


# ---------------------------------------------------------------- daemon de gestos

# las versiones nuevas de libinput agregan una columna de numero de evento
# antes del timestamp; el (?:\s+\d+)? la tolera en ambos formatos.
RE_UPDATE = re.compile(r"GESTURE_SWIPE_UPDATE(?:\s+\d+)?\s+\+\S+s\s+(\d+)\s+(-?[\d.]+)/\s*(-?[\d.]+)")
RE_BEGIN = re.compile(r"GESTURE_SWIPE_BEGIN(?:\s+\d+)?\s+\+\S+s\s+(\d+)")
RE_END = re.compile(r"GESTURE_SWIPE_END")


def gesture_actions():
    """Mapa gesto -> lista de acciones. Si no hay ninguna configurada,
    usa el comportamiento por defecto: swipe 3 dedos horizontal = escritorio."""
    cfg = load_config()
    out = {}
    for a in cfg["actions"]:
        tr = a.get("trigger", {})
        if tr.get("type") == "gesture" and tr.get("gesture"):
            out.setdefault(tr["gesture"], []).append(a.get("action", {}))
    if not out:
        out = {
            "swipe-3-left": [{"type": "workspace", "direction": "next"}],
            "swipe-3-right": [{"type": "workspace", "direction": "prev"}],
        }
    return out


def run_daemon():
    import shutil
    # singleton: si ya hay un daemon corriendo, salir (evita disparos dobles)
    import fcntl
    lockf = open("/tmp/quickactions-daemon.lock", "w")
    try:
        fcntl.flock(lockf, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        print("ya hay un daemon corriendo, saliendo", flush=True)
        return
    if not shutil.which("libinput"):
        print("ERROR: falta 'libinput'. Instala con: sudo apt install libinput-tools", file=sys.stderr)
        sys.exit(1)
    print("Escuchando gestos del touchpad (3 y 4 dedos)... Ctrl+C para salir.", flush=True)
    while True:
        try:
            daemon_loop()
        except Exception as e:
            print(f"libinput termino ({e}), reintentando en 2s...", flush=True)
        time.sleep(2)


def daemon_loop():
    # stdbuf -oL fuerza line-buffering: sin esto, libinput bufferiza su
    # stdout en bloques de ~4-8KB al escribir a un pipe y los eventos
    # de los gestos no llegan al daemon hasta que se llena el buffer.
    # start_new_session + killpg: si el daemon muere, libinput no queda huerfano.
    proc = subprocess.Popen(
        ["stdbuf", "-oL", "-eL", "libinput", "debug-events"],
        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, bufsize=1,
        start_new_session=True,
    )

    def _cleanup(*_args):
        try:
            os.killpg(proc.pid, 15)
        except (ProcessLookupError, PermissionError):
            pass
        sys.exit(0)

    import signal
    signal.signal(signal.SIGTERM, _cleanup)
    import atexit
    atexit.register(lambda: _cleanup() if proc.poll() is None else None)
    # detectar error de permisos al arrancar
    time.sleep(0.3)
    if proc.poll() is not None:
        err = proc.stderr.read() if proc.stderr else ""
        if "ermission" in err or proc.returncode != 0:
            print("ERROR: sin permiso para leer el touchpad.", file=sys.stderr)
            print("  sudo usermod -aG input $USER   (y cerrar/reabrir sesion)", file=sys.stderr)
            sys.exit(1)

    actions = gesture_actions()
    config_mtime = os.path.getmtime(CONFIG_FILE) if os.path.exists(CONFIG_FILE) else 0

    fingers = 0
    dx = dy = 0.0
    last_fire = 0.0

    for line in proc.stdout:
        # recargar config si cambio
        try:
            mtime = os.path.getmtime(CONFIG_FILE) if os.path.exists(CONFIG_FILE) else 0
            if mtime != config_mtime:
                config_mtime = mtime
                actions = gesture_actions()
                print("config recargada", flush=True)
        except OSError:
            pass

        m = RE_BEGIN.search(line)
        if m:
            fingers = int(m.group(1))
            dx = dy = 0.0
            continue

        m = RE_UPDATE.search(line)
        if m and fingers in (3, 4):
            dx += float(m.group(2))
            dy += float(m.group(3))
            continue

        if RE_END.search(line):
            if fingers in (3, 4):
                horizontal = abs(dx) > abs(dy) * 1.2
                vertical = abs(dy) > abs(dx) * 1.2
                gesture = None
                if horizontal and abs(dx) >= THRESHOLD_MM:
                    gesture = f"swipe-{fingers}-" + ("left" if dx < 0 else "right")
                elif vertical and abs(dy) >= THRESHOLD_MM:
                    gesture = f"swipe-{fingers}-" + ("up" if dy < 0 else "down")
                if gesture and gesture in actions:
                    now = time.monotonic()
                    if now - last_fire >= COOLDOWN_S:
                        last_fire = now
                        print(f"gesto {GESTURES.get(gesture, gesture)}", flush=True)
                        for ac in actions[gesture]:
                            execute_action(ac)
            fingers = 0
            dx = dy = 0.0


# ---------------------------------------------------------------- editor grafico

def run_editor():
    import gi
    gi.require_version("Gtk", "3.0")
    from gi.repository import Gtk, Gdk

    class ActionDialog(Gtk.Dialog):
        """Dialogo para crear/editar una accion."""
        def __init__(self, parent, action=None):
            super().__init__(title="Acción rápida", transient_for=parent, modal=True)
            self.add_buttons("Cancelar", Gtk.ResponseType.CANCEL, "Guardar", Gtk.ResponseType.OK)
            self.set_default_size(420, -1)
            box = self.get_content_area()
            box.set_spacing(8)
            box.set_margin_top(12)
            box.set_margin_bottom(12)
            box.set_margin_start(12)
            box.set_margin_end(12)

            a = action or {}
            tr = a.get("trigger", {})
            ac = a.get("action", {})

            # nombre
            box.pack_start(Gtk.Label(label="Nombre:", xalign=0), False, False, 0)
            self.name_entry = Gtk.Entry()
            self.name_entry.set_text(a.get("name", ""))
            box.pack_start(self.name_entry, False, False, 0)

            # disparador
            box.pack_start(Gtk.Label(label="Disparador:", xalign=0), False, False, 0)
            self.trigger_combo = Gtk.ComboBoxText()
            self.trigger_combo.append("hotkey", "Hotkey de teclado")
            self.trigger_combo.append("gesture", "Gesto de touchpad")
            self.trigger_combo.set_active_id(tr.get("type", "hotkey"))
            self.trigger_combo.connect("changed", self._on_trigger_type)
            box.pack_start(self.trigger_combo, False, False, 0)

            self.trigger_stack = Gtk.Stack()
            # -- hotkey: boton de captura
            hk_box = Gtk.Box(spacing=6)
            self.binding = tr.get("binding", "")
            self.capture_btn = Gtk.Button(label=self._capture_label())
            self.capture_btn.connect("clicked", self._start_capture)
            hk_box.pack_start(self.capture_btn, True, True, 0)
            self.trigger_stack.add_named(hk_box, "hotkey")
            # -- gesture: combo
            self.gesture_combo = Gtk.ComboBoxText()
            for gid, glabel in GESTURES.items():
                self.gesture_combo.append(gid, glabel)
            self.gesture_combo.set_active_id(tr.get("gesture", "swipe-3-left"))
            self.trigger_stack.add_named(self.gesture_combo, "gesture")
            self.trigger_stack.set_visible_child_name(tr.get("type", "hotkey"))
            box.pack_start(self.trigger_stack, False, False, 0)

            # accion
            box.pack_start(Gtk.Label(label="Acción:", xalign=0), False, False, 0)
            self.action_combo = Gtk.ComboBoxText()
            for aid, alabel in ACTION_TYPES.items():
                self.action_combo.append(aid, alabel)
            self.action_combo.set_active_id(ac.get("type", "type-text"))
            self.action_combo.connect("changed", self._on_action_type)
            box.pack_start(self.action_combo, False, False, 0)

            self.action_stack = Gtk.Stack()
            # -- escribir texto
            self.text_entry = Gtk.Entry()
            self.text_entry.set_text(ac.get("text", ""))
            self.text_entry.set_placeholder_text("texto a escribir, ej: nico@mail.com")
            self.action_stack.add_named(self.text_entry, "type-text")
            # -- comando
            self.cmd_entry = Gtk.Entry()
            self.cmd_entry.set_text(ac.get("command", ""))
            self.cmd_entry.set_placeholder_text("comando, ej: firefox o /ruta/script.sh")
            self.action_stack.add_named(self.cmd_entry, "run-command")
            # -- escritorio
            self.ws_combo = Gtk.ComboBoxText()
            self.ws_combo.append("next", "Escritorio siguiente")
            self.ws_combo.append("prev", "Escritorio anterior")
            self.ws_combo.set_active_id(ac.get("direction", "next"))
            self.action_stack.add_named(self.ws_combo, "workspace")
            self.action_stack.set_visible_child_name(ac.get("type", "type-text"))
            box.pack_start(self.action_stack, False, False, 0)

            self.capturing = False
            self.connect("key-press-event", self._on_key)
            self.show_all()

        def _capture_label(self):
            return pretty_accel(self.binding) if self.binding else "Click y presiona la combinación…"

        def _on_trigger_type(self, combo):
            self.trigger_stack.set_visible_child_name(combo.get_active_id())

        def _on_action_type(self, combo):
            self.action_stack.set_visible_child_name(combo.get_active_id())

        def _start_capture(self, _btn):
            self.capturing = True
            self.capture_btn.set_label("Presiona la combinación…")

        def _on_key(self, _w, event):
            if not self.capturing:
                return False
            keyval = event.keyval
            name = Gdk.keyval_name(keyval)
            # ignorar modificadores solos
            if name in ("Control_L", "Control_R", "Alt_L", "Alt_R", "Shift_L", "Shift_R",
                        "Super_L", "Super_R", "Meta_L", "Meta_R", "ISO_Level3_Shift"):
                return True
            import gi as _gi
            accel = Gtk.accelerator_name(keyval, event.state & Gtk.accelerator_get_default_mod_mask())
            self.binding = accel
            self.capturing = False
            self.capture_btn.set_label(self._capture_label())
            return True

        def get_action(self, existing_id=None):
            ttype = self.trigger_combo.get_active_id()
            trigger = {"type": ttype}
            if ttype == "hotkey":
                trigger["binding"] = self.binding
            else:
                trigger["gesture"] = self.gesture_combo.get_active_id()
            atype = self.action_combo.get_active_id()
            action = {"type": atype}
            if atype == "type-text":
                action["text"] = self.text_entry.get_text()
            elif atype == "run-command":
                action["command"] = self.cmd_entry.get_text()
            else:
                action["direction"] = self.ws_combo.get_active_id()
            return {
                "id": existing_id or uuid.uuid4().hex[:8],
                "name": self.name_entry.get_text() or "sin nombre",
                "trigger": trigger,
                "action": action,
            }

    class Editor(Gtk.Window):
        def __init__(self):
            super().__init__(title="Acciones rápidas — gestos y hotkeys")
            self.set_default_size(560, 340)
            self.set_border_width(10)
            self.cfg = load_config()

            vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
            self.add(vbox)

            # lista
            self.store = Gtk.ListStore(str, str, str, str)  # id, nombre, disparador, accion
            self.tree = Gtk.TreeView(model=self.store)
            for i, title in enumerate(("Nombre", "Disparador", "Acción")):
                col = Gtk.TreeViewColumn(title, Gtk.CellRendererText(), text=i + 1)
                col.set_resizable(True)
                self.tree.append_column(col)
            self.tree.get_selection().connect("changed", self._on_select)
            scroll = Gtk.ScrolledWindow()
            scroll.add(self.tree)
            vbox.pack_start(scroll, True, True, 0)

            # botones
            hbox = Gtk.Box(spacing=6)
            for label, cb in (
                ("Agregar", self._add),
                ("Editar", self._edit),
                ("Eliminar", self._delete),
            ):
                b = Gtk.Button(label=label)
                b.connect("clicked", cb)
                hbox.pack_start(b, False, False, 0)
            close = Gtk.Button(label="Cerrar")
            close.connect("clicked", lambda *_: Gtk.main_quit())
            hbox.pack_end(close, False, False, 0)
            vbox.pack_start(hbox, False, False, 0)

            hint = Gtk.Label(
                label="Los gestos requieren el daemon corriendo (arranca solo con la sesión). "
                      "Los hotkeys quedan registrados en Cinnamon y funcionan siempre.",
                xalign=0,
            )
            hint.set_line_wrap(True)
            vbox.pack_start(hint, False, False, 0)

            self._refresh()
            self.connect("destroy", lambda *_: Gtk.main_quit())
            self.show_all()

        def _refresh(self):
            self.store.clear()
            for a in self.cfg["actions"]:
                self.store.append([a["id"], a.get("name", ""), trigger_label(a.get("trigger", {})),
                                   action_label(a.get("action", {}))])

        def _selected(self):
            model, it = self.tree.get_selection().get_selected()
            return model[it][0] if it else None

        def _on_select(self, sel):
            pass

        def _save_and_apply(self):
            save_config(self.cfg)
            try:
                apply_hotkeys(self.cfg)
            except Exception as e:
                print(f"error registrando hotkeys: {e}", file=sys.stderr)
            self._refresh()

        def _add(self, _b):
            dlg = ActionDialog(self)
            if dlg.run() == Gtk.ResponseType.OK:
                self.cfg["actions"].append(dlg.get_action())
                self._save_and_apply()
            dlg.destroy()

        def _edit(self, _b):
            aid = self._selected()
            if not aid:
                return
            action = next((a for a in self.cfg["actions"] if a["id"] == aid), None)
            if not action:
                return
            dlg = ActionDialog(self, action)
            if dlg.run() == Gtk.ResponseType.OK:
                idx = self.cfg["actions"].index(action)
                self.cfg["actions"][idx] = dlg.get_action(existing_id=aid)
                self._save_and_apply()
            dlg.destroy()

        def _delete(self, _b):
            aid = self._selected()
            if not aid:
                return
            self.cfg["actions"] = [a for a in self.cfg["actions"] if a["id"] != aid]
            self._save_and_apply()

    Editor()
    Gtk.main()


# ---------------------------------------------------------------- main

def main():
    if len(sys.argv) < 2 or sys.argv[1] == "edit":
        run_editor()
    elif sys.argv[1] == "daemon":
        run_daemon()
    elif sys.argv[1] == "run" and len(sys.argv) >= 3:
        run_action(sys.argv[2])
    elif sys.argv[1] == "apply-hotkeys":
        apply_hotkeys(load_config())
        print("hotkeys registrados en Cinnamon")
    else:
        print(__doc__)
        sys.exit(1)


if __name__ == "__main__":
    main()
