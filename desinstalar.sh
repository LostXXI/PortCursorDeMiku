#!/bin/bash
# Quita la Miku colgante de KDE y Wayfire. Los cursores (~/.icons/Miku-Colgante y Teto-Colgante) se conservan.
set -uo pipefail
AQUI=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
WAYFIRE_INI=""
while [ $# -gt 0 ]; do
  case "$1" in
    -c|--config) if [ ! -f "${2:-}" ]; then echo "Falta la ruta de wayfire.ini o no existe: ${2:-}" >&2; exit 1; fi
      WAYFIRE_INI=$2; shift 2 ;;
    *) echo "Uso: $0 [--config RUTA/wayfire.ini]" >&2; exit 1 ;;
  esac
done
DATOS=${XDG_DATA_HOME:-$HOME/.local/share}; CONF=${XDG_CONFIG_HOME:-$HOME/.config}
if command -v kwriteconfig6 >/dev/null; then
  kwriteconfig6 --file kwinrc --group Plugins --key miku-colganteEnabled --delete
  dbus-send --session --print-reply --dest=org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript string:miku-colgante >/dev/null 2>&1
fi
rm -rf "$DATOS/kwin/scripts/miku-colgante"
pkill -u "$(id -u)" -x miku-colgante
for ini in "$WAYFIRE_INI" "${WAYFIRE_CONFIG_FILE:-}" "$CONF/wayfire/wayfire.ini" "$CONF/wayfire.ini"; do
  if [ -n "$ini" ] && [ -f "$ini" ]; then python3 "$AQUI/wayfire/configurar.py" quitar "$ini"; fi
done
rm -rf "$DATOS/miku-colgante" "$HOME/.local/bin/miku-colgante"
rm -f "$DATOS/applications/miku-colgante.desktop" "$CONF/autostart/miku-colgante.desktop"
echo "Miku colgante desinstalada. Tus ajustes siguen en $CONF/miku-colgante. Elige otro cursor en tu escritorio si quieres cambiarlo."
