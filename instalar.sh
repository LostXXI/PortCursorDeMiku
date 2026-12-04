#!/bin/bash
# Miku Colgante: instala en tu carpeta personal, sin sudo.
# Uso: ./instalar.sh [kde|wayfire]   (sin argumento: lo que encuentre instalado)
set -euo pipefail
AQUI=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
DATOS=${XDG_DATA_HOME:-$HOME/.local/share}
CONF=${XDG_CONFIG_HOME:-$HOME/.config}
BIN=$HOME/.local/bin
TAM=64
di() { printf '\033[1;36m%s\033[0m\n' "$*"; }
error() { printf '\033[1;31m%s\033[0m\n' "$*" >&2; exit 1; }
[ "$(id -u)" -ne 0 ] || error "Ejecútalo con tu usuario, sin sudo."

case "${1:-auto}" in
  kde|wayfire) MODOS=$1 ;;
  auto) MODOS=""
    if command -v kwin_wayland >/dev/null; then MODOS="kde"; fi
    if command -v wayfire >/dev/null; then MODOS="$MODOS wayfire"; fi
    [ -n "$MODOS" ] || error "No encuentro ni KDE (kwin_wayland) ni Wayfire." ;;
  *) error "Uso: $0 [kde|wayfire]" ;;
esac

DISTRO=$(. /etc/os-release; echo "${ID:-} ${ID_LIKE:-}")
paquetes() {
  case " $DISTRO " in
    *" void "*) echo "sudo xbps-install -S gcc pkg-config python3 qt6-base-devel qt6-declarative-devel qt6-wayland layer-shell-qt" ;;
    *" artix "*|*" arch "*) echo "sudo pacman -S --needed gcc pkgconf python qt6-base qt6-declarative qt6-wayland layer-shell-qt" ;;
    *) echo "(instala: g++, pkg-config, python3, Qt6 Declarative de desarrollo, Qt6 Wayland y layer-shell-qt)" ;;
  esac
}

instalar_cursor() {
  di "Cursor de puerro → ~/.icons/Miku-Colgante"
  mkdir -p "$HOME/.icons"
  rm -rf "$HOME/.icons/Miku-Colgante"
  cp -a "$AQUI/cursor/Miku-Colgante" "$HOME/.icons/"
}

instalar_kde() {
  di "KDE: script de KWin"
  local tmp; tmp=$(mktemp -d)
  mkdir -p "$tmp/miku-colgante/contents/ui"
  cp "$AQUI/kde/metadata.json" "$tmp/miku-colgante/"
  cp -r "$AQUI"/comun/* "$AQUI/kde/main.qml" "$tmp/miku-colgante/contents/ui/"
  mkdir -p "$DATOS/kwin/scripts"
  rm -rf "$DATOS/kwin/scripts/miku-colgante"
  cp -r "$tmp/miku-colgante" "$DATOS/kwin/scripts/"
  rm -rf "$tmp"
  kwriteconfig6 --file kcminputrc --group Mouse --key cursorSize --notify "$TAM"
  plasma-apply-cursortheme Miku-Colgante --size "$TAM" >/dev/null 2>&1 || true
  kwriteconfig6 --file kwinrc --group Plugins --key miku-colganteEnabled true
  if [[ ${XDG_CURRENT_DESKTOP:-} == *KDE* ]]; then
    dbus-send --session --print-reply --dest=org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript string:miku-colgante >/dev/null 2>&1 || true
    dbus-send --session --type=method_call --dest=org.kde.KWin /KWin org.kde.KWin.reconfigure || true
  fi
  di "KDE listo. Se apaga en Preferencias del sistema → Scripts de KWin."
}

instalar_wayfire() {
  di "Wayfire: compilando el programa"
  local falta=""
  for c in g++ pkg-config python3; do command -v $c >/dev/null || falta="$falta $c"; done
  if [ -z "$falta" ]; then pkg-config --exists Qt6Quick Qt6Qml Qt6Gui || falta="$falta Qt6"; fi
  ls /usr/lib*/qt6/qml/org/kde/layershell/qmldir >/dev/null 2>&1 || falta="$falta layer-shell-qt"
  ls /usr/lib*/qt6/plugins/platforms/libqwayland*.so >/dev/null 2>&1 || falta="$falta qt6-wayland"
  [ -z "$falta" ] || error "Faltan:$falta
Instálalos y vuelve a ejecutar este script:
  $(paquetes)"
  mkdir -p "$BIN" "$DATOS/miku-colgante"
  # shellcheck disable=SC2046
  g++ -std=c++17 -O2 -fPIC -DDATOS="\"$DATOS/miku-colgante\"" "$AQUI/wayfire/main.cpp" \
      -o "$BIN/miku-colgante.nuevo" $(pkg-config --cflags --libs Qt6Quick Qt6Qml Qt6Gui Qt6Core)
  mv -f "$BIN/miku-colgante.nuevo" "$BIN/miku-colgante"
  cp -r "$AQUI"/comun/* "$AQUI/wayfire/Ventana.qml" "$DATOS/miku-colgante/"

  # misma búsqueda que hace Wayfire
  local ini="${WAYFIRE_CONFIG_FILE:-}"
  if [ -z "$ini" ]; then
    if [ -f "$CONF/wayfire/wayfire.ini" ]; then ini="$CONF/wayfire/wayfire.ini"; else ini="$CONF/wayfire.ini"; fi
  fi
  if [ ! -f "$ini" ]; then
    local ej=""
    for e in /usr/share/examples/wayfire/wayfire.ini /usr/share/doc/wayfire/examples/wayfire.ini /usr/share/wayfire/wayfire.ini; do
      if [ -f "$e" ]; then ej=$e; break; fi
    done
    [ -n "$ej" ] || error "No existe $ini ni encuentro el ejemplo oficial. Crea tu wayfire.ini y repite."
    di "No tenías wayfire.ini: parto del ejemplo oficial ($ej)"
    mkdir -p "$(dirname "$ini")"
    cp "$ej" "$ini"
  fi
  python3 "$AQUI/wayfire/configurar.py" poner "$ini" "$BIN/miku-colgante" "$TAM"
  di "Wayfire listo. Cierra sesión y vuelve a entrar en Wayfire."
}

instalar_cursor
for m in $MODOS; do "instalar_$m"; done
