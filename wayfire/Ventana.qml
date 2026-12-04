import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell

// Una capa transparente por pantalla; Miku aparece en la que tiene el cursor.
QtObject {
    id: root
    property point cursor: Qt.point(-1, -1)     // lo actualiza main.cpp
    readonly property Ajustes ajustes: Ajustes {}

    readonly property Instantiator capas: Instantiator {
        model: Qt.application.screens
        delegate: Window {
            id: capa
            required property var modelData
            readonly property point local: Qt.point(root.cursor.x - modelData.virtualX, root.cursor.y - modelData.virtualY)
            readonly property point ancla: Qt.point(local.x + root.ajustes.enganche.x, local.y + root.ajustes.enganche.y)
            readonly property bool dentro: root.cursor.x >= 0 && local.x >= 0 && local.y >= 0 && local.x < modelData.width && local.y < modelData.height

            screen: modelData
            width: modelData.width
            height: modelData.height
            color: "transparent"
            flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
            visible: root.ajustes.visible

            LayerShell.Window.scope: "miku-colgante"
            LayerShell.Window.layer: LayerShell.Window.LayerTop
            LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
            LayerShell.Window.exclusionZone: -1
            LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
            LayerShell.Window.activateOnShow: false

            onAnclaChanged: if (dentro) colgante.mover(ancla.x, ancla.y)
            onDentroChanged: if (dentro) {
                colgante.mover(ancla.x, ancla.y);
                colgante.reiniciar();
            }

            Colgante {
                id: colgante
                anchors.fill: parent
                visible: capa.dentro
                activo: capa.dentro && capa.visible
                personaje: root.ajustes.personaje
                tamano: root.ajustes.tamanoMiku
                largo: root.ajustes.largoCuerda
                grosor: root.ajustes.grosorCuerda
                colorCuerda: root.ajustes.colorCuerda
            }
        }
    }
}
