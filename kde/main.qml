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
        visible: root.ajustes.visible && !(root.ajustes.ocultarEnPantallaCompleta && root.completa)

        Colgante {
            id: colgante
            anchors.fill: parent
            activo: capa.visible
            personaje: root.ajustes.personaje
            tamano: root.ajustes.tamanoMiku
            largo: root.ajustes.largoCuerda
            grosor: root.ajustes.grosorCuerda
            colorCuerda: root.ajustes.colorCuerda
        }
    }

    // "visible|tamaño|largo|color|engancheX|engancheY|grosor|personaje", escrito por la ventana de ajustes en kwinrc
    function leerAjustes() {
        const v = String(KWin.readConfig("ajustes", "")).split("|");
        if (v.length < 6)
            return;
        ajustes.visible = v[0] === "1";
        ajustes.tamanoMiku = Number(v[1]) || 96;
        ajustes.largoCuerda = Number(v[2]) || 150;
        ajustes.colorCuerda = v[3];
        ajustes.personaje = v[7] || "miku";
        ajustes.grosorCuerda = Number(v[6]) || 2;
        ajustes.enganche = Qt.point(Number(v[4]) || 0, Number(v[5]) || 0);
        seguir();
    }
    readonly property Connections opciones: Connections {
        target: Options
        function onConfigChanged() { root.leerAjustes(); }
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
    Component.onCompleted: { leerAjustes(); seguir(); colgante.reiniciar(); }
}
