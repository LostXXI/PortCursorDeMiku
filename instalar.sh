#!/bin/bash
# Miku Colgante: instala en tu carpeta personal, sin sudo.
# Uso: ./instalar.sh [kde|wayfire] [--config RUTA/wayfire.ini]
# Sin escritorio indicado, instala para los que encuentre.
set -euo pipefail
AQUI=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
DATOS=${XDG_DATA_HOME:-$HOME/.local/share}
CONF=${XDG_CONFIG_HOME:-$HOME/.config}
BIN=$HOME/.local/bin
TAM=64
di() { printf '\033[1;36m%s\033[0m\n' "$*"; }
error() { printf '\033[1;31m%s\033[0m\n' "$*" >&2; exit 1; }
[ "$(id -u)" -ne 0 ] || error "Ejecútalo con tu usuario, sin sudo."

USO="Uso: $0 [kde|wayfire] [--config RUTA/wayfire.ini]"
MODOS=""
WAYFIRE_INI=""
while [ $# -gt 0 ]; do
  case "$1" in
    kde|wayfire) MODOS="$MODOS $1"; shift ;;
    -c|--config)
      [ -n "${2:-}" ] || error "Falta la ruta después de $1. $USO"
      [ -f "$2" ] || error "No existe el archivo $2"
      WAYFIRE_INI=$(readlink -f "$2"); shift 2 ;;
    *) error "$USO" ;;
  esac
done
if [ -z "$MODOS" ]; then
  if command -v kwin_wayland >/dev/null; then MODOS="kde"; fi
  if command -v wayfire >/dev/null; then MODOS="$MODOS wayfire"; fi
  [ -n "$MODOS" ] || error "No encuentro ni KDE (kwin_wayland) ni Wayfire."
fi

DISTRO=$(. /etc/os-release; echo "${ID:-} ${ID_LIKE:-}")
paquetes() {
  case " $DISTRO " in
    *" void "*) echo "sudo xbps-install -S gcc pkg-config python3 qt6-base-devel qt6-declarative-devel qt6-wayland layer-shell-qt dbus procps-ng" ;;
    *" artix "*|*" arch "*) echo "sudo pacman -S --needed gcc pkgconf python qt6-base qt6-declarative qt6-wayland layer-shell-qt dbus procps-ng" ;;
    *) echo "(instala: g++, pkg-config, python3, Qt6 Declarative de desarrollo, Qt6 Wayland, layer-shell-qt, dbus y procps)" ;;
  esac
}

instalar_cursor() {
  di "Cursores de puerro y baguette → ~/.icons"
  mkdir -p "$HOME/.icons"
  for tema in Miku-Colgante Teto-Colgante; do
    rm -rf "$HOME/.icons/$tema"
    cp -a "$AQUI/cursor/$tema" "$HOME/.icons/"
  done
}

faltan() {
  local falta=""
  for c in g++ pkg-config; do command -v $c >/dev/null || falta="$falta $c"; done
  if [ -z "$falta" ]; then pkg-config --exists Qt6Widgets Qt6DBus Qt6Quick Qt6Qml || falta="$falta Qt6"; fi
  if [ "$1" = wayfire ]; then
    for c in python3 dbus-daemon dbus-send pgrep; do command -v $c >/dev/null || falta="$falta $c"; done
    ls /usr/lib*/qt6/qml/org/kde/layershell/qmldir >/dev/null 2>&1 || falta="$falta layer-shell-qt"
    ls /usr/lib*/qt6/plugins/platforms/libqwayland*.so >/dev/null 2>&1 || falta="$falta qt6-wayland"
  fi
  echo "$falta"
}

COMPILADO=""
instalar_programa() {
  [ -z "$COMPILADO" ] || return 0
  di "Compilando el programa (bandeja y ajustes)"
  mkdir -p "$BIN" "$DATOS/miku-colgante" "$DATOS/applications"
  # shellcheck disable=SC2046
  g++ -std=c++17 -O2 -fPIC -DDATOS="\"$DATOS/miku-colgante\"" "$AQUI/wayfire/main.cpp" \
      -o "$BIN/miku-colgante.nuevo" $(pkg-config --cflags --libs Qt6Widgets Qt6DBus Qt6Quick Qt6Qml)
  mv -f "$BIN/miku-colgante.nuevo" "$BIN/miku-colgante"
  cp -r "$AQUI"/comun/* "$AQUI/wayfire/Ventana.qml" "$AQUI/wayfire/configurar.py" "$AQUI/wayfire/bus.sh" "$DATOS/miku-colgante/"
  cat > "$DATOS/applications/miku-colgante.desktop" <<FIN
[Desktop Entry]
Type=Application
Name=Miku Colgante
Comment=Ajustes de la Miku o la Teto que cuelga del cursor
Exec="$BIN/miku-colgante" --ajustes
Icon=$DATOS/miku-colgante/icono.png
Categories=Settings;
FIN
  COMPILADO=si
}

# (re)inicia el programa si estamos dentro de ese escritorio
reiniciar() {
  pkill -u "$(id -u)" -x miku-colgante || true
  sleep 0.5
  setsid "$BIN/miku-colgante" "$@" >/dev/null 2>&1 </dev/null &
}

scripting() {
  local metodo=$1; shift
  dbus-send --session --print-reply --dest=org.kde.KWin /Scripting "org.kde.kwin.Scripting.$metodo" "$@" >/dev/null 2>&1 || true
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
  # el cursor solo se cambia la primera vez; al actualizar se respeta el que uses
  if [ "$(kreadconfig6 --file kwinrc --group Plugins --key miku-colganteEnabled)" != true ]; then
    kwriteconfig6 --file kcminputrc --group Mouse --key cursorSize --notify "$TAM"
    plasma-apply-cursortheme Miku-Colgante --size "$TAM" >/dev/null 2>&1 || true
  fi
  kwriteconfig6 --file kwinrc --group Plugins --key miku-colganteEnabled true
  local falta; falta=$(faltan kde)
  if [ -z "$falta" ]; then
    instalar_programa
    mkdir -p "$CONF/autostart"
    cat > "$CONF/autostart/miku-colgante.desktop" <<FIN
[Desktop Entry]
Type=Application
Name=Miku Colgante (bandeja)
Exec="$BIN/miku-colgante" --bandeja
Icon=$DATOS/miku-colgante/icono.png
OnlyShowIn=KDE;
FIN
  else
    di "Miku funcionará, pero sin ícono en la bandeja ni ajustes. Faltan:$falta
Para tenerlos, instala esto y repite:
  $(paquetes)"
  fi
  if [[ ${XDG_CURRENT_DESKTOP:-} == *KDE* ]]; then
    # KWin no relee un script que ya cargó desde la misma ruta: en esta sesión se usa una copia
    # en una ruta nueva. En la próxima cargará la instalada.
    local copia; copia=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/miku-colgante-kwin.XXXXXX")
    cp -r "$DATOS/kwin/scripts/miku-colgante/." "$copia/"
    scripting unloadScript string:miku-colgante
    scripting loadDeclarativeScript "string:$copia/contents/ui/main.qml" string:miku-colgante
    dbus-send --session --print-reply --dest=org.kde.KWin /KWin org.kde.KWin.reconfigure >/dev/null || true
    sleep 1
    scripting start
    if ! dbus-send --session --print-reply --dest=org.kde.KWin /Scripting org.kde.kwin.Scripting.isScriptLoaded string:miku-colgante 2>/dev/null | grep -q "boolean true"; then
      di "Miku aparecerá cuando vuelvas a iniciar sesión."
    fi
    if [ -z "$falta" ]; then reiniciar --bandeja; fi
  fi
  di "KDE listo. Se apaga en Preferencias del sistema → Scripts de KWin."
}

# ¿hay bandeja en el D-Bus que usa Miku? Ella misma lo inicia o se pasa al de Waybar: puede tardar unos segundos
hay_bandeja() {
  local pid bus
  for _ in $(seq 20); do
    sleep 1
    pid=$(pgrep -u "$(id -u)" -x miku-colgante | head -1) || true
    [ -n "$pid" ] || continue
    bus=$(tr '\0' '\n' < "/proc/$pid/environ" 2>/dev/null | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p') || true
    if DBUS_SESSION_BUS_ADDRESS=${bus:-unix:path=$XDG_RUNTIME_DIR/bus} dbus-send --session --print-reply --dest=org.freedesktop.DBus / \
        org.freedesktop.DBus.NameHasOwner string:org.kde.StatusNotifierWatcher 2>/dev/null | grep -q "boolean true"; then return 0; fi
  done
  return 1
}

instalar_wayfire() {
  di "Wayfire"
  local falta; falta=$(faltan wayfire)
  [ -z "$falta" ] || error "Faltan:$falta
Instálalos y vuelve a ejecutar este script:
  $(paquetes)"
  instalar_programa

  # --config manda; si no, la misma búsqueda que hace Wayfire
  local ini="${WAYFIRE_INI:-${WAYFIRE_CONFIG_FILE:-}}"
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
  if command -v waybar >/dev/null; then python3 "$AQUI/wayfire/waybar.py" || true; fi
  if [ -n "${WAYLAND_DISPLAY:-}" ] && [[ ${XDG_CURRENT_DESKTOP:-} != *KDE* ]] && pgrep -u "$(id -u)" -x wayfire >/dev/null; then
    reiniciar
    di "Comprobando la bandeja…"
    if hay_bandeja; then
      di "Wayfire listo, con el ícono de Miku en la bandeja."
    else
      di "Wayfire listo, pero tu barra no muestra bandeja. Cierra sesión y vuelve a entrar; si sigue igual,
abre los ajustes desde «Miku Colgante» en el menú o con: $BIN/miku-colgante --ajustes"
    fi
  else
    di "Wayfire listo. Cierra sesión y vuelve a entrar en Wayfire."
  fi
}

instalar_cursor
for m in $MODOS; do "instalar_$m"; done
