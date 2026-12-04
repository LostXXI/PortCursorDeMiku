#!/bin/bash
# Quita la Miku colgante de KDE y Wayfire. El cursor de puerro (~/.icons/Miku-Colgante) se conserva.
set -uo pipefail
AQUI=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
DATOS=${XDG_DATA_HOME:-$HOME/.local/share}; CONF=${XDG_CONFIG_HOME:-$HOME/.config}
if command -v kwriteconfig6 >/dev/null; then
  kwriteconfig6 --file kwinrc --group Plugins --key miku-colganteEnabled --delete
  dbus-send --session --print-reply --dest=org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript string:miku-colgante >/dev/null 2>&1
fi
rm -rf "$DATOS/kwin/scripts/miku-colgante"
pkill -u "$(id -u)" -x miku-colgante
for ini in "${WAYFIRE_CONFIG_FILE:-}" "$CONF/wayfire/wayfire.ini" "$CONF/wayfire.ini"; do
  if [ -n "$ini" ] && [ -f "$ini" ]; then python3 "$AQUI/wayfire/configurar.py" quitar "$ini"; fi
done
rm -rf "$DATOS/miku-colgante" "$HOME/.local/bin/miku-colgante"
echo "Miku colgante desinstalada. Elige otro cursor en tu escritorio si quieres cambiarlo."
