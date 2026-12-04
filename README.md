# Miku Colgante

Hatsune Miku cuelga del cursor con una cuerda y se balancea al mover el mouse.
Funciona en **Void + KDE**, **Void + Wayfire** y **Artix + Wayfire**.

## Instalar

Copia esta carpeta al equipo y, con tu usuario (sin sudo):

    ./instalar.sh            # detecta KDE y/o Wayfire
    ./instalar.sh kde        # solo KDE
    ./instalar.sh wayfire    # solo Wayfire
    ./instalar.sh wayfire --config ~/otra/ruta/wayfire.ini

Se compila un programa pequeño (bandeja, ajustes y, en Wayfire, la propia Miku). Si falta
algún paquete, el instalador muestra el comando para tu distro. Wayfire debe estar instalado antes.

En Wayfire, el instalador modifica `wayfire.ini` (deja una copia `.bak-miku`):
activa los plugins `ipc`, `ipc-rules` y `autostart`, pone el cursor y el autoarranque. El cursor solo se cambia la primera vez.

## Ajustar

Miku tiene un ícono en la bandeja del sistema:

- **Clic izquierdo:** abre los ajustes (tamaño de Miku; largo, grosor y color de la cuerda; y cursor).
- **Clic derecho:** Ajustes, Mostrar a Miku y Salir.

Los cambios se ven al instante y se guardan en `~/.config/miku-colgante/ajustes.ini`.

En Wayfire la barra debe tener bandeja (en Waybar, el módulo `tray`). Si no la tiene, abre
«Miku Colgante» desde el menú de aplicaciones o ejecuta `~/.local/bin/miku-colgante --ajustes`.

## Quitar

    ./desinstalar.sh         # admite también --config RUTA

## Créditos

Dibujos y cursores: XianKuang (线框), «初音未来 3.7» — https://x.com/xiankuangxk
