import QtQuick

// Ajustes compartidos por KDE y Wayfire. Tras cambiarlos, vuelve a ejecutar instalar.sh
QtObject {
    property int tamanoMiku: 96                 // px (96 = tamaño original, 192 = doble)
    property int largoCuerda: 150               // px
    property color colorCuerda: "#464646"
    property point enganche: Qt.point(34, 44)   // del punto de clic a la base del puerro (cursor de 64 px)
    property bool ocultarEnPantallaCompleta: true   // solo KDE; en Wayfire ya queda debajo
}
