#!/bin/sh
# D-Bus de sesión para cuando Wayfire se inició sin él. Usa la ruta estándar, donde los
# programas lo buscan si no hay DBUS_SESSION_BUS_ADDRESS, y se cierra con Wayfire.
dbus-daemon --session --nofork --nopidfile --address="unix:path=$XDG_RUNTIME_DIR/bus" &
bus=$!
while sleep 5 && kill -0 $bus 2>/dev/null && pgrep -u "$(id -u)" -x wayfire >/dev/null; do :; done
kill $bus 2>/dev/null
