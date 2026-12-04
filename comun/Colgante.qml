import QtQuick

// Cuerda (integración de Verlet) con Miku o Teto en la punta. No depende de KWin.
Item {
    id: c
    property bool activo: true
    property string personaje: "miku"   // miku o teto
    property real tamano: 96
    property real largo: 150
    property real grosor: 2
    property color colorCuerda: "#a8405a"

    readonly property bool teto: personaje === "teto"
    readonly property int tramos: 8
    readonly property real esc: tamano / 96
    readonly property real gravedad: 2600
    readonly property real paso: 1 / 240

    property real ax: 0
    property real ay: 0
    property var xs: []
    property var ys: []
    property var px: []
    property var py: []
    property real resto: 0
    property int quieta: 0
    property bool despierta: false

    property string estado: "normal"    // normal, destellos, dormida, golpe, mareada
    property real angulo: 0
    property real puntaX: 0
    property real puntaY: 0

    property int sentido: 0
    property var giros: []

    function reiniciar() {
        const a = [], b = [];
        for (let i = 0; i <= tramos; ++i) { a.push(ax); b.push(ay + largo * i / tramos); }
        xs = a; ys = b; px = a.slice(); py = b.slice();
        sentido = 0; giros = [];
        despertar(); dibujar();
    }

    function mover(x, y) {
        ax = x; ay = y;
        if (estado === "dormida") cambiar("normal", 0);
        dormir.restart();
        despertar();
    }

    function despertar() { quieta = 0; despierta = true; }
    onPersonajeChanged: despertar()
    onTamanoChanged: despertar()
    onLargoChanged: despertar()
    onGrosorChanged: dibujar()

    function cambiar(e, ms) {
        estado = e;
        if (ms > 0) { fin.interval = ms; fin.restart(); } else fin.stop();
    }

    function simular(dt) {
        const n = tramos, L = largo / n, h = paso;
        const X = xs, Y = ys, PX = px, PY = py;
        if (X.length !== n + 1) return;
        // límites de la pantalla para la punta, según el contorno del personaje
        const b = teto ? [26, 30, 12, 40] : [34, 36, 6, 54];
        const izq = b[0] * esc, der = width - b[1] * esc, arr = b[2] * esc, aba = height - b[3] * esc;
        resto = Math.min(resto + dt, 0.05);
        const total = Math.floor(resto / h);
        if (total < 1) return;
        resto -= total * h;
        const x0 = X[0], y0 = Y[0];
        const antesX = X[n], antesY = Y[n];
        let choque = 0;
        for (let s = 1; s <= total; ++s) {
            X[0] = x0 + (ax - x0) * s / total;
            Y[0] = y0 + (ay - y0) * s / total;
            for (let i = 1; i <= n; ++i) {
                const roce = i === n ? 0.9965 : 0.990;
                const vx = (X[i] - PX[i]) * roce, vy = (Y[i] - PY[i]) * roce;
                PX[i] = X[i]; PY[i] = Y[i];
                X[i] += vx; Y[i] += vy + gravedad * h * h;
            }
            for (let k = 0; k < 12; ++k) {
                for (let j = 0; j < n; ++j) {
                    const dx = X[j + 1] - X[j], dy = Y[j + 1] - Y[j];
                    const d = Math.sqrt(dx * dx + dy * dy) || 0.001;
                    if (d <= L) continue;               // la cuerda puede aflojarse
                    const wa = j === 0 ? 0 : 1, wb = j + 1 === n ? 0.12 : 1;
                    const f = (d - L) / d / (wa + wb);
                    X[j] += dx * f * wa; Y[j] += dy * f * wa;
                    X[j + 1] -= dx * f * wb; Y[j + 1] -= dy * f * wb;
                }
            }
            // rebote en los bordes
            let v = (X[n] - PX[n]) / h;
            if (X[n] < izq)      { choque = Math.max(choque, -v); X[n] = izq; PX[n] = izq + v * h * 0.5; }
            else if (X[n] > der) { choque = Math.max(choque, v);  X[n] = der; PX[n] = der + v * h * 0.5; }
            v = (Y[n] - PY[n]) / h;
            if (Y[n] > aba)      { choque = Math.max(choque, v);  Y[n] = aba; PY[n] = aba + v * h * 0.35; PX[n] += (X[n] - PX[n]) * 0.05; }
            else if (Y[n] < arr) { choque = Math.max(choque, -v); Y[n] = arr; PY[n] = arr + v * h * 0.35; }
        }
        const t = total * h, velX = (X[n] - antesX) / t, velY = (Y[n] - antesY) / t;

        if (choque > 900 && estado !== "mareada") cambiar("golpe", 1000);

        // agitarla: varios cambios de sentido rápidos seguidos
        const s2 = velX > 700 ? 1 : velX < -700 ? -1 : 0;
        if (s2 !== 0 && s2 !== sentido) {
            const ahora = Date.now();
            if (sentido !== 0) giros = giros.filter(g => ahora - g < 1800).concat([ahora]);
            sentido = s2;
            if (giros.length >= 6) { giros = []; cambiar("mareada", 3000); }
        }

        // al quedar quieta se detiene la física
        const mov = Math.abs(velX) + Math.abs(velY) + Math.abs(X[0] - x0) + Math.abs(Y[0] - y0);
        quieta = mov < 4 ? quieta + 1 : 0;
        if (quieta > 30) despierta = false;
        dibujar();
    }

    function dibujar() {
        const n = tramos;
        if (xs.length !== n + 1) return;
        for (let i = 0; i < n; ++i) {
            const r = cuerda.itemAt(i);
            if (!r) continue;
            const dx = xs[i + 1] - xs[i], dy = ys[i + 1] - ys[i];
            // cada tramo sobresale medio grosor por lado: los extremos redondos tapan las uniones
            r.x = xs[i] - grosor / 2; r.y = ys[i] - grosor / 2;
            r.width = Math.sqrt(dx * dx + dy * dy) + grosor;
            r.giro = Math.atan2(dy, dx) * 180 / Math.PI;
        }
        puntaX = xs[n]; puntaY = ys[n];
        const ex = xs[n] - xs[0], ey = ys[n] - ys[0];
        const tensa = Math.min(1, Math.sqrt(ex * ex + ey * ey) / largo);
        const a = Math.atan2(-ex, Math.max(ey, 1)) * 180 / Math.PI;
        angulo += (Math.max(-60, Math.min(60, a * 0.7 * tensa * tensa)) - angulo) * 0.35;
    }

    FrameAnimation {
        running: c.activo && c.despierta
        onTriggered: c.simular(Math.min(frameTime, 0.05))
    }

    Timer { id: fin; onTriggered: c.estado = "normal" }
    Timer { id: dormir; interval: 30000; running: c.activo; onTriggered: c.cambiar("dormida", 0) }
    Timer {
        interval: 12000; repeat: true; running: c.activo && c.estado === "normal"
        onTriggered: c.cambiar("destellos", 2000)
    }

    Repeater {
        id: cuerda
        model: c.tramos
        Rectangle {
            property real giro: 0
            height: c.grosor; radius: c.grosor / 2
            color: c.colorCuerda
            antialiasing: true
            transform: Rotation { origin.x: c.grosor / 2; origin.y: c.grosor / 2; angle: giro }
        }
    }

    Item {
        // punto de enganche en la imagen: lo alto de la cabeza (50, 22 de 96)
        x: c.puntaX - 50 * c.esc
        y: c.puntaY - 22 * c.esc
        width: c.tamano; height: c.tamano
        transform: Rotation { origin.x: 50 * c.esc; origin.y: 22 * c.esc; angle: c.angulo }
        Repeater {
            model: ["normal", "destellos", "dormida", "golpe", "mareada"]
            AnimatedImage {
                required property string modelData
                anchors.fill: parent
                source: "img/" + (c.teto ? "teto/" : "") + modelData + ".gif"
                visible: c.estado === modelData
                playing: visible && c.activo
                speed: modelData === "dormida" ? 0.5 : 1
                smooth: c.esc !== Math.round(c.esc) || Math.abs(c.angulo) > 0.5
                onVisibleChanged: if (visible) currentFrame = 0
            }
        }
    }
}
