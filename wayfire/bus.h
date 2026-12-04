// En Wayfire, pone a Miku y a Waybar en el mismo D-Bus de sesión: sin eso no hay ícono en la bandeja.
// Sin systemd es fácil que Wayfire arranque sin D-Bus, o que cada programa acabe con uno propio.
#pragma once
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QThread>
#include <QTimer>
#include <csignal>
#include <cstring>
#include <functional>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

inline bool busVivo(const QByteArray &ruta)
{
    sockaddr_un d{};
    d.sun_family = AF_UNIX;
    if (ruta.size() >= int(sizeof d.sun_path))
        return false;
    memcpy(d.sun_path, ruta.constData(), ruta.size());
    const int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    const bool ok = fd >= 0 && ::connect(fd, reinterpret_cast<sockaddr *>(&d), sizeof d) == 0;
    if (fd >= 0)
        close(fd);
    return ok;
}

// Si la sesión no tiene D-Bus, lo inicia. Debe llamarse antes de usar D-Bus.
inline void asegurarBus(const QString &guion)
{
    const QByteArray carpeta = qgetenv("XDG_RUNTIME_DIR"), ruta = carpeta + "/bus";
    if (carpeta.isEmpty() || !qEnvironmentVariableIsEmpty("DBUS_SESSION_BUS_ADDRESS"))
        return;
    if (!busVivo(ruta)) {
        QProcess p;
        p.setProgram("sh");
        p.setArguments({guion});
        p.setStandardOutputFile(QProcess::nullDevice());
        p.setStandardErrorFile(QProcess::nullDevice());
        p.startDetached();
        for (int i = 0; i < 100 && !busVivo(ruta); ++i)
            QThread::msleep(20);
    }
    if (busVivo(ruta))
        qputenv("DBUS_SESSION_BUS_ADDRESS", "unix:path=" + ruta);
}

// Mientras no haya bandeja, comprueba si Waybar está en otro D-Bus
class BusDeWaybar : public QObject
{
public:
    explicit BusDeWaybar(std::function<void()> antesDeReiniciar)
        : soltar(std::move(antesDeReiniciar))
    {
        connect(&reloj, &QTimer::timeout, this, &BusDeWaybar::revisar);
        reloj.start(3000);
    }

private:
    struct Waybar {
        int pid = 0;
        QList<QByteArray> entorno;
        QByteArray bus;
    };
    std::function<void()> soltar;
    QTimer reloj;
    int anterior = 0;
    bool relanzada = false;

    static QByteArray leer(const QString &ruta)
    {
        QFile f(ruta);
        return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
    }

    static Waybar buscar()
    {
        const QByteArray pantalla = "WAYLAND_DISPLAY=" + qgetenv("WAYLAND_DISPLAY"), clave = "DBUS_SESSION_BUS_ADDRESS=";
        for (const QString &n : QDir("/proc").entryList({"[0-9]*"}, QDir::Dirs)) {
            const QString p = "/proc/" + n;
            if (leer(p + "/comm").trimmed() != "waybar" || QFileInfo(p).ownerId() != getuid())
                continue;
            Waybar w{n.toInt(), leer(p + "/environ").split('\0'), {}};
            if (!w.entorno.contains(pantalla))
                continue;
            for (const QByteArray &v : std::as_const(w.entorno)) {
                if (v.startsWith(clave))
                    w.bus = v.mid(clave.size());
            }
            return w;
        }
        return {};
    }

    static bool estaEnMiBus(int pid)
    {
        auto *i = QDBusConnection::sessionBus().interface();
        for (const QString &n : i->registeredServiceNames().value()) {
            if (n.startsWith(':') && int(i->servicePid(n).value()) == pid)
                return true;
        }
        return false;
    }

    void revisar()
    {
        const QDBusConnection bus = QDBusConnection::sessionBus();
        if (bus.isConnected() && bus.interface()->isServiceRegistered("org.kde.StatusNotifierWatcher"))
            return;
        const Waybar w = buscar();
        const bool estable = w.pid && w.pid == anterior; // que termine de arrancar
        anterior = w.pid;
        if (!estable)
            return;
        const auto sinGuid = [](const QByteArray &b) { return b.split(',').constFirst(); };
        if (!w.bus.isEmpty()) {
            if (sinGuid(w.bus) == sinGuid(qgetenv("DBUS_SESSION_BUS_ADDRESS")))
                return;
            // Waybar tiene su propio D-Bus: me reinicio en el suyo
            qputenv("DBUS_SESSION_BUS_ADDRESS", w.bus);
            soltar();
            const QByteArray yo = QFile::encodeName(QFileInfo("/proc/self/exe").symLinkTarget());
            execl(yo.constData(), yo.constData(), static_cast<char *>(nullptr));
            _exit(1);
        }
        if (!relanzada && bus.isConnected() && !estaEnMiBus(w.pid)) {
            relanzada = true;
            relanzar(w);
        }
    }

    // Waybar arrancó antes de que hubiera D-Bus: la reinicio igual que estaba, una sola vez
    void relanzar(const Waybar &w)
    {
        const QString p = "/proc/" + QString::number(w.pid);
        QList<QByteArray> args = leer(p + "/cmdline").split('\0');
        args.removeLast();
        if (args.isEmpty())
            return;
        QProcessEnvironment entorno;
        for (const QByteArray &v : w.entorno) {
            if (const int i = v.indexOf('='); i > 0)
                entorno.insert(QString::fromLocal8Bit(v.left(i)), QString::fromLocal8Bit(v.mid(i + 1)));
        }
        entorno.insert("DBUS_SESSION_BUS_ADDRESS", qEnvironmentVariable("DBUS_SESSION_BUS_ADDRESS"));
        QStringList lista;
        for (const QByteArray &a : std::as_const(args))
            lista << QString::fromLocal8Bit(a);
        const QString programa = lista.takeFirst(), carpeta = QFileInfo(p + "/cwd").symLinkTarget();
        kill(w.pid, SIGTERM);
        QTimer::singleShot(2000, this, [=] {
            if (buscar().pid) // la volvió a abrir otro programa, o no se cerró
                return;
            QProcess q;
            q.setProgram(programa);
            q.setArguments(lista);
            q.setWorkingDirectory(carpeta);
            q.setProcessEnvironment(entorno);
            q.setStandardOutputFile(QProcess::nullDevice());
            q.setStandardErrorFile(QProcess::nullDevice());
            q.startDetached();
        });
    }
};
