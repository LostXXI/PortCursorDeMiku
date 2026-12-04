import QtQuick

// Valores por defecto. Se cambian en vivo desde la ventana de ajustes
// (ícono de la bandeja o "miku-colgante --ajustes"), no hace falta editar esto.
QtObject {
    property bool visible: true
    property string personaje: "miku"           // miku o teto
    property int tamanoMiku: 96                 // px (96 = tamaño original)
    property int largoCuerda: 150               // px
    property int grosorCuerda: 2                // px
    property color colorCuerda: "#a8405a"
    property point enganche: Qt.point(34, 44)   // del punto de clic a donde nace la cuerda (puerro de 64 px)
    property bool ocultarEnPantallaCompleta: true   // solo KDE; en Wayfire ya queda debajo
}
