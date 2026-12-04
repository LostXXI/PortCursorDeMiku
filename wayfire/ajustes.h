// Ajustes guardados en ~/.config/miku-colgante/ajustes.ini
#pragma once
#include <QColor>
#include <QDir>
#include <QFileInfo>
#include <QPoint>
#include <QSettings>
#include <QStandardPaths>

struct Ajustes {
    bool visible = true;
    QString personaje = "miku"; // miku o teto
    int tamano = 96;
    int largo = 150;
    int grosor = 3;
    QColor color{"#464646"};
    QPoint enganche{34, 44};

    static constexpr int TamMin = 32, TamMax = 384, LargoMin = 20, LargoMax = 800, GrosorMin = 1, GrosorMax = 20, EngMin = -64, EngMax = 256;

    bool operator==(const Ajustes &o) const
    {
        return visible == o.visible && personaje == o.personaje && tamano == o.tamano && largo == o.largo && grosor == o.grosor && color == o.color && enganche == o.enganche;
    }
    bool operator!=(const Ajustes &o) const { return !(*this == o); }

    static QString archivo()
    {
        return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + "/miku-colgante/ajustes.ini";
    }

    static Ajustes leer()
    {
        Ajustes a;
        const QSettings s(archivo(), QSettings::IniFormat);
        const auto entero = [&](const char *clave, int defecto, int min, int max) {
            bool ok = false;
            const int v = s.value(clave, defecto).toInt(&ok);
            return ok ? qBound(min, v, max) : defecto;
        };
        a.visible = s.value("visible", a.visible).toBool();
        if (s.value("personaje").toString() == "teto")
            a.personaje = "teto";
        a.tamano = entero("tamano", a.tamano, TamMin, TamMax);
        a.largo = entero("largo", a.largo, LargoMin, LargoMax);
        a.grosor = entero("grosor", a.grosor, GrosorMin, GrosorMax);
        const QColor c(s.value("color").toString());
        if (c.isValid())
            a.color = c;
        a.enganche = QPoint(entero("enganche_x", a.enganche.x(), EngMin, EngMax), entero("enganche_y", a.enganche.y(), EngMin, EngMax));
        return a;
    }

    void guardar() const
    {
        QDir().mkpath(QFileInfo(archivo()).path());
        QSettings s(archivo(), QSettings::IniFormat);
        s.setValue("visible", visible);
        s.setValue("personaje", personaje);
        s.setValue("tamano", tamano);
        s.setValue("largo", largo);
        s.setValue("grosor", grosor);
        s.setValue("color", color.name());
        s.setValue("enganche_x", enganche.x());
        s.setValue("enganche_y", enganche.y());
    }

    // formato que lee kde/main.qml
    QString paraKwin() const
    {
        return QString("%1|%2|%3|%4|%5|%6|%7|%8").arg(visible ? 1 : 0).arg(tamano).arg(largo).arg(color.name()).arg(enganche.x()).arg(enganche.y()).arg(grosor).arg(personaje);
    }
};
