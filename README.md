# Miku Colgante

Hatsune Miku (o Kasane Teto, si la prefieres) cuelga del cursor con una cuerda y se balancea al mover el mouse.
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

- **Clic izquierdo:** abre los ajustes (personaje: Miku o Teto; tamaño; largo, grosor y color de la cuerda; y cursor: puerro o baguette).
- **Clic derecho:** Ajustes, Mostrar personaje y Salir.

Los cambios se ven al instante y se guardan en `~/.config/miku-colgante/ajustes.ini`.

En Wayfire, si usas Waybar, el instalador activa su módulo `tray` (deja una copia `.bak-miku`). Si la
sesión no tiene D-Bus, Miku lo inicia, y si hace falta reinicia Waybar una vez para que muestre el ícono.
Con otra barra, activa su bandeja a mano. Si no tiene, abre
«Miku Colgante» desde el menú de aplicaciones o ejecuta `~/.local/bin/miku-colgante --ajustes`.

## Quitar

    ./desinstalar.sh         # admite también --config RUTA

## Créditos

- Miku y cursor de puerro: XianKuang (线框), «初音未来 3.7» — https://x.com/xiankuangxk
- Teto: dibujos de BLZ, adaptados para colgar de la cuerda.

Proyecto de fans sin fines de lucro. Los derechos de los dibujos son de sus autores.
