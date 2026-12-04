import QtQuick
import QtQuick.Window as QW
import org.kde.kwin

// QtObject y no Item: una ventana dentro de un Item sin ventana nunca se muestra
QtObject {
    id: root

    readonly property Ajustes ajustes: Ajustes {}
    readonly property var activa: Workspace.activeWindow
    readonly property bool completa: activa ? activa.fullScreen : false
    readonly property rect zona: Workspace.virtualScreenGeometry

    readonly property QW.Window ventana: QW.Window {
        id: capa
        // IMPRESCINDIBLE: sin outputOnly ni WindowTransparentForInput, la capa se traga todos los clics
        property bool outputOnly: true
        flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
        color: "transparent"
        x: root.zona.x
        y: root.zona.y
        width: root.zona.width
        height: root.zona.height
        visible: !(root.ajustes.ocultarEnPantallaCompleta && root.completa)

        Colgante {
            id: colgante
            anchors.fill: parent
            activo: capa.visible
            tamano: root.ajustes.tamanoMiku
            largo: root.ajustes.largoCuerda
            colorCuerda: root.ajustes.colorCuerda
        }
    }

    function seguir() {
        const p = Workspace.cursorPos;
        colgante.mover(p.x - zona.x + ajustes.enganche.x, p.y - zona.y + ajustes.enganche.y);
    }
    readonly property Connections raton: Connections {
        target: Workspace
        function onCursorPosChanged() { root.seguir(); }
    }
    onZonaChanged: seguir()
    Component.onCompleted: { seguir(); colgante.reiniciar(); }
}
