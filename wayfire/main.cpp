// Miku Colgante
//   miku-colgante             Wayfire: Miku colgando del cursor + ícono en la bandeja
//   miku-colgante --bandeja   KDE: solo el ícono (a Miku la dibuja el script de KWin)
//   miku-colgante --ajustes   ventana de ajustes
#include "ajustes.h"
#include "bus.h"
#include "ipc.h"

#include <QAction>
#include <QApplication>
#include <QCheckBox>
#include <QColorDialog>
#include <QComboBox>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusServiceWatcher>
#include <QDialog>
#include <QDialogButtonBox>
#include <QElapsedTimer>
#include <QFileSystemWatcher>
#include <QFormLayout>
#include <QHBoxLayout>
#include <QIcon>
#include <QLockFile>
#include <QMenu>
#include <QProcess>
#include <QPushButton>
#include <QQmlApplicationEngine>
#include <QSignalBlocker>
#include <QSlider>
#include <QSpinBox>
#include <QSystemTrayIcon>
#include <QTimer>
#include <QVBoxLayout>
#include <algorithm>
#include <functional>
#include <memory>

static QString datos()
{
    return qEnvironmentVariable("MIKU_COLGANTE_DATOS", QStringLiteral(DATOS));
}

static bool esKde()
{
    return qEnvironmentVariable("XDG_CURRENT_DESKTOP").split(':').contains("KDE");
}

static QString candado(const char *nombre)
{
    return qEnvironmentVariable("XDG_RUNTIME_DIR", "/tmp") + "/miku-colgante-" + nombre + qEnvironmentVariable("WAYLAND_DISPLAY") + ".lock";
}

static void kwin(const char *ruta, const char *interfaz, const char *metodo, const QVariantList &args = {})
{
    QDBusMessage m = QDBusMessage::createMethodCall("org.kde.KWin", ruta, interfaz, metodo);
    m.setArguments(args);
    QDBusConnection::sessionBus().call(m, QDBus::Block, 2000);
}

// Pasa los ajustes al script de KWin, que los relee al reconfigurarse
static void aplicarEnKde(const Ajustes &a)
{
    if (!esKde())
        return;
    QProcess::execute("kwriteconfig6", {"--file", "kwinrc", "--group", "Script-miku-colgante", "--key", "ajustes", a.paraKwin()});
    kwin("/KWin", "org.kde.KWin", "reconfigure");
}

// Cursores con punto de enganche conocido, todos a 64 px
struct Cursor {
    const char *nombre;
    const char *tema;
    QPoint enganche;
};
static const Cursor cursores[] = {
    {"Puerro", "Miku-Colgante", {34, 44}},
    {"Baguette", "Teto-Colgante", {36, 46}},
    {"Miku N25 Grande", "Hatsune-Miku-N25-Grande", {32, 62}},
    {"Teto", "Teto-Animated", {32, 62}},
};

static bool cursorInstalado(const QString &tema)
{
    QStringList bases{QDir::homePath() + "/.icons"};
    for (const QString &d : QStandardPaths::standardLocations(QStandardPaths::GenericDataLocation))
        bases << d + "/icons";
    return std::any_of(bases.cbegin(), bases.cend(), [&](const QString &b) { return QFileInfo::exists(b + '/' + tema + "/cursors"); });
}

static QString wayfireIni()
{
    // Wayfire define esta variable para los programas que abre
    const QString ini = qEnvironmentVariable("WAYFIRE_CONFIG_FILE");
    if (!ini.isEmpty())
        return ini;
    const QString conf = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    const QString propia = conf + "/wayfire/wayfire.ini";
    return QFileInfo::exists(propia) ? propia : conf + "/wayfire.ini";
}

static QString cursorActual()
{
    QProcess p;
    if (esKde())
        p.start("kreadconfig6", {"--file", "kcminputrc", "--group", "Mouse", "--key", "cursorTheme"});
    else
        p.start("python3", {datos() + "/configurar.py", "leer", wayfireIni()});
    p.waitForFinished(3000);
    return QString::fromUtf8(p.readAllStandardOutput()).trimmed();
}

static void ponerCursor(const QString &tema)
{
    if (esKde()) {
        QProcess::execute("kwriteconfig6", {"--file", "kcminputrc", "--group", "Mouse", "--key", "cursorSize", "--notify", "64"});
        QProcess::startDetached("plasma-apply-cursortheme", {tema, "--size", "64"});
    } else {
        QProcess::execute("python3", {datos() + "/configurar.py", "cursor", wayfireIni(), tema, "64"});
    }
}

// Avisa cuando cambia ajustes.ini. Al guardar se reemplaza el archivo, por eso se vigila también su carpeta.
class Vigia : public QObject
{
public:
    Vigia(QObject *padre, std::function<void()> alCambiar)
        : QObject(padre)
    {
        const QString ini = Ajustes::archivo(), carpeta = QFileInfo(ini).path();
        QDir().mkpath(carpeta);
        archivos.addPath(carpeta);
        espera.setSingleShot(true);
        espera.setInterval(20);
        connect(&espera, &QTimer::timeout, this, [this, ini, alCambiar] {
            if (QFileInfo::exists(ini) && !archivos.files().contains(ini))
                archivos.addPath(ini);
            alCambiar();
        });
        connect(&archivos, &QFileSystemWatcher::directoryChanged, &espera, qOverload<>(&QTimer::start));
        connect(&archivos, &QFileSystemWatcher::fileChanged, &espera, qOverload<>(&QTimer::start));
        espera.start();
    }

private:
    QFileSystemWatcher archivos;
    QTimer espera;
};

// ---------------------------------------------------------------- ventana de ajustes

static int ventanaAjustes(QApplication &app)
{
    QLockFile unico(candado("ajustes-"));
    unico.setStaleLockTime(0);
    if (!unico.tryLock(100))
        return 0;

    Ajustes a = Ajustes::leer();
    QDialog d;
    d.setWindowTitle("Miku Colgante");

    auto *mostrar = new QCheckBox("Mostrar personaje");
    auto *personaje = new QComboBox;
    personaje->addItem("Miku", "miku");
    personaje->addItem("Teto", "teto");
    const auto deslizador = [](int min, int max, int pagina) {
        auto *fila = new QWidget;
        auto *h = new QHBoxLayout(fila);
        h->setContentsMargins(0, 0, 0, 0);
        auto *s = new QSlider(Qt::Horizontal);
        auto *n = new QSpinBox;
        s->setRange(min, max);
        s->setPageStep(pagina);
        s->setMinimumWidth(220);
        n->setRange(min, max);
        n->setSuffix(" px");
        h->addWidget(s, 1);
        h->addWidget(n);
        QObject::connect(s, &QSlider::valueChanged, n, &QSpinBox::setValue);
        QObject::connect(n, &QSpinBox::valueChanged, s, &QSlider::setValue);
        return std::pair<QWidget *, QSpinBox *>(fila, n);
    };
    const auto [filaTam, tam] = deslizador(Ajustes::TamMin, Ajustes::TamMax, 48);
    const auto [filaLargo, largo] = deslizador(Ajustes::LargoMin, Ajustes::LargoMax, 50);
    const auto [filaGrosor, grosor] = deslizador(Ajustes::GrosorMin, Ajustes::GrosorMax, 2);
    auto *color = new QPushButton;

    auto *cursor = new QComboBox;
    const QString actual = cursorActual();
    for (const Cursor &c : cursores) {
        if (cursorInstalado(c.tema))
            cursor->addItem(c.nombre, QString(c.tema));
    }
    if (cursor->findData(actual) < 0)
        cursor->addItem(actual.isEmpty() ? QString("Otro") : "Otro: " + actual, actual);
    cursor->setCurrentIndex(cursor->findData(actual));
    // enganche que corresponde al cursor elegido
    const auto engancheDe = [cursor](QPoint defecto) {
        for (const Cursor &c : cursores) {
            if (cursor->currentData().toString() == c.tema)
                return c.enganche;
        }
        return defecto;
    };
    auto *ex = new QSpinBox, *ey = new QSpinBox;
    for (auto [n, p] : {std::pair(ex, "X: "), std::pair(ey, "Y: ")}) {
        n->setRange(Ajustes::EngMin, Ajustes::EngMax);
        n->setPrefix(p);
        n->setSuffix(" px");
    }
    auto *filaEng = new QWidget;
    auto *h = new QHBoxLayout(filaEng);
    h->setContentsMargins(0, 0, 0, 0);
    h->addWidget(ex);
    h->addWidget(ey);

    auto *f = new QFormLayout;
    f->addRow(mostrar);
    f->addRow("Personaje:", personaje);
    f->addRow("Tamaño:", filaTam);
    f->addRow("Largo de la cuerda:", filaLargo);
    f->addRow("Grosor de la cuerda:", filaGrosor);
    f->addRow("Color de la cuerda:", color);
    f->addRow("Cursor:", cursor);
    f->addRow("Punto de enganche:", filaEng);
    auto *botones = new QDialogButtonBox(QDialogButtonBox::RestoreDefaults | QDialogButtonBox::Close);
    botones->button(QDialogButtonBox::RestoreDefaults)->setText("Restaurar");
    botones->button(QDialogButtonBox::Close)->setText("Cerrar");
    auto *v = new QVBoxLayout(&d);
    v->addLayout(f);
    v->addWidget(botones);

    const auto pintar = [&] {
        const QSignalBlocker b1(mostrar), b2(tam), b3(largo), b4(ex), b5(ey), b6(grosor);
        mostrar->setChecked(a.visible);
        personaje->setCurrentIndex(personaje->findData(a.personaje));
        // los deslizadores siguen a los números aunque sus señales estén bloqueadas
        tam->setValue(a.tamano);
        filaTam->findChild<QSlider *>()->setValue(a.tamano);
        largo->setValue(a.largo);
        filaLargo->findChild<QSlider *>()->setValue(a.largo);
        grosor->setValue(a.grosor);
        filaGrosor->findChild<QSlider *>()->setValue(a.grosor);
        QPixmap p(32, 16);
        p.fill(a.color);
        color->setIcon(p);
        color->setIconSize(p.size());
        color->setText(a.color.name());
        ex->setValue(a.enganche.x());
        ey->setValue(a.enganche.y());
    };

    // al disco enseguida; a KWin cuando se deja de mover el control
    QTimer disco, kde;
    disco.setSingleShot(true);
    disco.setInterval(40);
    kde.setSingleShot(true);
    kde.setInterval(300);
    QObject::connect(&disco, &QTimer::timeout, &d, [&] { a.guardar(); });
    QObject::connect(&kde, &QTimer::timeout, &d, [&] { aplicarEnKde(a); });
    const auto cambio = [&] {
        pintar();
        if (!disco.isActive())
            disco.start();
        if (esKde())
            kde.start();
    };

    QObject::connect(mostrar, &QCheckBox::toggled, &d, [&](bool x) { a.visible = x; cambio(); });
    QObject::connect(personaje, &QComboBox::activated, &d, [&] { a.personaje = personaje->currentData().toString(); cambio(); });
    QObject::connect(tam, &QSpinBox::valueChanged, &d, [&](int x) { a.tamano = x; cambio(); });
    QObject::connect(largo, &QSpinBox::valueChanged, &d, [&](int x) { a.largo = x; cambio(); });
    QObject::connect(grosor, &QSpinBox::valueChanged, &d, [&](int x) { a.grosor = x; cambio(); });
    QObject::connect(ex, &QSpinBox::valueChanged, &d, [&](int x) { a.enganche.setX(x); cambio(); });
    QObject::connect(ey, &QSpinBox::valueChanged, &d, [&](int y) { a.enganche.setY(y); cambio(); });
    QObject::connect(cursor, &QComboBox::activated, &d, [&] {
        const QString tema = cursor->currentData().toString();
        if (!tema.isEmpty())
            ponerCursor(tema);
        a.enganche = engancheDe(a.enganche);
        cambio();
    });
    QObject::connect(color, &QPushButton::clicked, &d, [&] {
        const QColor c = QColorDialog::getColor(a.color, &d, "Color de la cuerda");
        if (c.isValid()) {
            a.color = c;
            cambio();
        }
    });
    QObject::connect(botones, &QDialogButtonBox::rejected, &d, &QDialog::close);
    QObject::connect(botones->button(QDialogButtonBox::RestoreDefaults), &QPushButton::clicked, &d, [&] {
        a = Ajustes();
        a.enganche = engancheDe(a.enganche);
        cambio();
    });

    // cambios hechos desde la bandeja con esta ventana abierta
    Vigia vigia(&d, [&] {
        if (disco.isActive())
            return;
        const Ajustes nuevos = Ajustes::leer();
        if (nuevos != a) {
            a = nuevos;
            pintar();
        }
    });

    pintar();
    d.show();
    const int r = app.exec();
    if (disco.isActive())
        a.guardar();
    if (kde.isActive())
        aplicarEnKde(a);
    return r;
}

// ---------------------------------------------------------------- bandeja

class Bandeja : public QObject
{
public:
    explicit Bandeja(std::function<void()> alSalir)
        : salir(std::move(alSalir))
    {
        menu.addAction("Ajustes…", this, &Bandeja::abrirAjustes);
        ver = menu.addAction("Mostrar personaje");
        ver->setCheckable(true);
        connect(ver, &QAction::triggered, this, [](bool x) {
            Ajustes a = Ajustes::leer();
            a.visible = x;
            a.guardar();
            aplicarEnKde(a);
        });
        menu.addSeparator();
        menu.addAction("Salir", this, [this] { salir(); });

        // Qt decide una sola vez si hay bandeja: el ícono se crea cuando la barra ya está lista
        // y se rehace si la barra se reinicia.
        QDBusConnection bus = QDBusConnection::sessionBus();
        if (!bus.isConnected()) {
            qWarning("Sin D-Bus de sesión no hay bandeja. Ajustes: miku-colgante --ajustes");
            return;
        }
        auto *vigia = new QDBusServiceWatcher(servicio, bus, QDBusServiceWatcher::WatchForOwnerChange, this);
        connect(vigia, &QDBusServiceWatcher::serviceOwnerChanged, this, [this](const QString &, const QString &, const QString &nuevo) {
            icono.reset();
            if (!nuevo.isEmpty())
                QTimer::singleShot(500, this, [this] { crear(); });
        });
        if (bus.interface()->isServiceRegistered(servicio))
            crear();
    }

    void actualizar(const Ajustes &a) { ver->setChecked(a.visible); }

private:
    const QString servicio = "org.kde.StatusNotifierWatcher";
    std::function<void()> salir;
    QMenu menu;
    QAction *ver = nullptr;
    std::unique_ptr<QSystemTrayIcon> icono;

    void abrirAjustes() { QProcess::startDetached(QCoreApplication::applicationFilePath(), {"--ajustes"}); }

    void crear()
    {
        icono = std::make_unique<QSystemTrayIcon>(QIcon(datos() + "/icono.png"));
        icono->setToolTip("Miku Colgante");
        icono->setContextMenu(&menu);
        connect(icono.get(), &QSystemTrayIcon::activated, this, [this](QSystemTrayIcon::ActivationReason r) {
            if (r == QSystemTrayIcon::Trigger)
                abrirAjustes();
        });
        icono->show();
    }
};

// ---------------------------------------------------------------- principal

int main(int argc, char **argv)
{
    const QByteArray modo = argc > 1 ? argv[1] : "";
    if (!modo.isEmpty() && modo != "--ajustes" && modo != "--bandeja") {
        fprintf(stderr, "Uso: miku-colgante [--ajustes | --bandeja]\n");
        return 2;
    }
    const bool colgar = modo.isEmpty();
    if (colgar) {
        asegurarBus(datos() + "/bus.sh"); // antes de cambiar el entorno, que el D-Bus hereda
        qputenv("QT_QPA_PLATFORM", "wayland");
        qputenv("QT_WAYLAND_SHELL_INTEGRATION", "layer-shell");
    } else {
        // heredado al abrirse desde la bandeja: convertiría la ventana en una capa
        qunsetenv("QT_WAYLAND_SHELL_INTEGRATION");
    }
    QApplication app(argc, argv);
    app.setApplicationName("miku-colgante");
    app.setDesktopFileName("miku-colgante");
    app.setWindowIcon(QIcon(datos() + "/icono.png"));

    if (modo == "--ajustes")
        return ventanaAjustes(app);

    app.setQuitOnLastWindowClosed(false);
    QLockFile unico(candado(""));
    unico.setStaleLockTime(0);
    if (!unico.tryLock(100)) {
        qWarning("Miku Colgante ya está en marcha. Ajustes: miku-colgante --ajustes");
        return 0;
    }

    Bandeja bandeja([&] {
        if (!colgar) // en KDE, Miku vuelve al iniciar la próxima sesión
            kwin("/Scripting", "org.kde.kwin.Scripting", "unloadScript", {"miku-colgante"});
        app.quit();
    });

    std::unique_ptr<BusDeWaybar> busDeWaybar;
    if (colgar)
        busDeWaybar = std::make_unique<BusDeWaybar>([&] { unico.unlock(); });

    QQmlApplicationEngine motor;
    QObject *raiz = nullptr, *props = nullptr;
    if (colgar) {
        motor.load(QUrl::fromLocalFile(datos() + "/Ventana.qml"));
        if (motor.rootObjects().isEmpty())
            return 1;
        raiz = motor.rootObjects().constFirst();
        props = raiz->property("ajustes").value<QObject *>();
    }

    const auto aplicar = [&] {
        const Ajustes a = Ajustes::leer();
        bandeja.actualizar(a);
        if (!props)
            return;
        props->setProperty("visible", a.visible);
        props->setProperty("personaje", a.personaje);
        props->setProperty("tamanoMiku", a.tamano);
        props->setProperty("largoCuerda", a.largo);
        props->setProperty("grosorCuerda", a.grosor);
        props->setProperty("colorCuerda", a.color);
        props->setProperty("enganche", QPointF(a.enganche));
    };
    Vigia vigia(&app, aplicar);
    aplicar();

    Ipc ipc;
    QPointF ultima(-1, -1);
    QElapsedTimer quieto;
    quieto.start();
    QTimer reloj;
    reloj.setTimerType(Qt::PreciseTimer);
    QObject::connect(&reloj, &QTimer::timeout, &app, [&] {
        if (!props->property("visible").toBool()) {
            reloj.setInterval(250);
            return;
        }
        QPointF p;
        if (!ipc.posicion(p)) {
            reloj.setInterval(1000);
            return;
        }
        if (p != ultima) {
            ultima = p;
            quieto.restart();
            raiz->setProperty("cursor", p);
        }
        // consulta rápida solo mientras el mouse se mueve
        const int ms = quieto.elapsed() < 1000 ? 8 : 50;
        if (reloj.interval() != ms)
            reloj.setInterval(ms);
    });
    if (colgar)
        reloj.start(50);
    return app.exec();
}
