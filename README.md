# Miku Colgante

Hatsune Miku cuelga del cursor con una cuerda y se balancea al mover el mouse.
Funciona en **Void + KDE**, **Void + Wayfire** y **Artix + Wayfire**.

## Instalar

Copia esta carpeta al equipo y, con tu usuario (sin sudo):

    ./instalar.sh            # detecta KDE y/o Wayfire
    ./instalar.sh kde        # solo KDE
    ./instalar.sh wayfire    # solo Wayfire

Para Wayfire se compila un programa pequeño. Si falta algún paquete, el instalador
muestra el comando exacto para tu distro. Wayfire debe estar instalado antes.

En Wayfire, el instalador modifica `wayfire.ini` (deja una copia `.bak-miku`):
activa los plugins `ipc`, `ipc-rules` y `autostart`, pone el cursor y el autoarranque.

## Ajustar

Edita `comun/Ajustes.qml` (tamaño, largo y color de la cuerda) y repite `./instalar.sh`.

## Quitar

    ./desinstalar.sh

## Créditos

Dibujos y cursores: XianKuang (线框), «初音未来 3.7» — https://x.com/xiankuangxk
