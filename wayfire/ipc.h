// Posición del cursor por el IPC de Wayfire (plugins "ipc" e "ipc-rules")
#pragma once
#include <QByteArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPointF>
#include <cstdint>
#include <cstring>
#include <sys/socket.h>
#include <sys/time.h>
#include <sys/un.h>
#include <unistd.h>

class Ipc {
public:
    ~Ipc() { cerrar(); }

    bool posicion(QPointF &p)
    {
        if (fd < 0 && !conectar())
            return false;
        static const QByteArray msg = R"({"method":"window-rules/get_cursor_position","data":{}})";
        uint32_t n = msg.size();
        QByteArray envio(reinterpret_cast<const char *>(&n), 4);
        envio += msg;
        QByteArray resp;
        if (!escribir(envio) || !leer(reinterpret_cast<char *>(&n), 4) || n > (1u << 20)) {
            cerrar();
            return false;
        }
        resp.resize(n);
        if (!leer(resp.data(), n)) {
            cerrar();
            return false;
        }
        const QJsonObject o = QJsonDocument::fromJson(resp).object();
        if (!o.contains("pos")) {
            if (!avisado)
                qWarning("Wayfire respondió: %s\n¿Está activado el plugin ipc-rules?", resp.constData());
            avisado = true;
            return false;
        }
        const QJsonObject pos = o["pos"].toObject();
        p = QPointF(pos["x"].toDouble(), pos["y"].toDouble());
        return true;
    }

private:
    int fd = -1;
    bool avisado = false;

    void cerrar()
    {
        if (fd >= 0)
            close(fd);
        fd = -1;
    }

    bool conectar()
    {
        // En el autoarranque WAYFIRE_SOCKET puede no existir aún: se calcula igual que en Wayfire
        QByteArray ruta = qgetenv("WAYFIRE_SOCKET");
        if (ruta.isEmpty())
            ruta = qgetenv("XDG_RUNTIME_DIR") + "/wayfire-" + qgetenv("WAYLAND_DISPLAY") + "-.socket";
        sockaddr_un a{};
        a.sun_family = AF_UNIX;
        if (ruta.size() >= int(sizeof a.sun_path))
            return false;
        memcpy(a.sun_path, ruta.constData(), ruta.size());
        fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
        if (fd < 0)
            return false;
        timeval t{0, 250000};
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &t, sizeof t);
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &t, sizeof t);
        if (connect(fd, reinterpret_cast<sockaddr *>(&a), sizeof a) == 0)
            return true;
        if (!avisado)
            qWarning("Esperando el IPC de Wayfire en %s", ruta.constData());
        avisado = true;
        cerrar();
        return false;
    }

    bool escribir(const QByteArray &b)
    {
        return send(fd, b.constData(), b.size(), MSG_NOSIGNAL) == b.size();
    }

    bool leer(char *b, size_t n)
    {
        while (n) {
            const ssize_t r = recv(fd, b, n, 0);
            if (r <= 0)
                return false;
            b += r;
            n -= r;
        }
        return true;
    }
};
