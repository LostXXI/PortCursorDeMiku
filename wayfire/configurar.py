#!/usr/bin/env python3
"""Añade o quita Miku Colgante en wayfire.ini sin tocar el resto (deja una copia .bak-miku).

  configurar.py poner  INI PROGRAMA TAMAÑO   instalar (el cursor solo se cambia la primera vez)
  configurar.py quitar INI
  configurar.py cursor INI TEMA TAMAÑO       cambiar el cursor
  configurar.py leer   INI                   muestra el tema de cursor actual
"""
import os, re, shutil, sys

def seccion(lin, nombre):
    """(inicio, fin) de las líneas de [nombre], o None."""
    for i, l in enumerate(lin):
        if l.strip() == f"[{nombre}]":
            f = i + 1
            while f < len(lin) and not re.match(r"\s*\[[^\]]+\]\s*$", lin[f]):
                f += 1
            return i + 1, f
    return None

def opcion(lin, sec, clave):
    """(primera, última+1) de una opción, contando las líneas que continúan con \\."""
    r = seccion(lin, sec)
    if r:
        for i in range(*r):
            if re.match(rf"\s*{re.escape(clave)}\s*=", lin[i]):
                f = i
                while lin[f].rstrip().endswith("\\") and f + 1 < len(lin):
                    f += 1
                return i, f + 1
    return None

def poner(lin, sec, clave, valor):
    o = opcion(lin, sec, clave)
    if o:
        lin[o[0]:o[1]] = [f"{clave} = {valor}"]
        return
    r = seccion(lin, sec)
    if not r:
        lin += ["", f"[{sec}]"]
        r = (len(lin), len(lin))
    lin.insert(r[0], f"{clave} = {valor}")

def plugins(lin):
    o = opcion(lin, "core", "plugins")
    if not o:
        return None, []
    t = " ".join(l.rstrip().rstrip("\\") for l in lin[o[0]:o[1]])
    return o, t.split("=", 1)[1].split()

def main():
    accion, ini = sys.argv[1:3]
    ini = os.path.realpath(ini)
    original = open(ini, encoding="utf-8").read()
    lin = original.splitlines()
    if accion == "leer":
        o = opcion(lin, "input", "cursor_theme")
        print(lin[o[0]].split("=", 1)[1].strip() if o else "")
        return
    if accion == "cursor":
        poner(lin, "input", "cursor_theme", sys.argv[3])
        poner(lin, "input", "cursor_size", sys.argv[4])
    elif accion == "poner":
        binario, tam = sys.argv[3:5]
        primera = opcion(lin, "autostart", "miku_colgante") is None
        o, lista = plugins(lin)
        faltan = [p for p in ("ipc", "ipc-rules", "autostart") if p not in lista]
        if not o:
            # sin la opción, Wayfire usa su lista por defecto: no la reemplazamos a ciegas
            sys.exit(f"{ini} no tiene 'plugins' en [core]. Añade esa línea con tus plugins más: ipc ipc-rules autostart")
        if faltan:
            lin[o[0]:o[1]] = ["plugins = \\"] + [f"  {p} \\" for p in lista + faltan[:-1]] + [f"  {faltan[-1]}"]
        if primera:
            poner(lin, "input", "cursor_theme", "Miku-Colgante")
            poner(lin, "input", "cursor_size", tam)
        poner(lin, "autostart", "miku_colgante", binario)
    else:
        for sec, clave in (("autostart", "miku_colgante"), ("input", "cursor_theme"), ("input", "cursor_size")):
            o = opcion(lin, sec, clave)
            if o and (sec == "autostart" or opcion_es_miku):
                del lin[o[0]:o[1]]
            if clave == "miku_colgante":
                t = opcion(lin, "input", "cursor_theme")
                opcion_es_miku = bool(t) and any(c in lin[t[0]] for c in ("Miku-Colgante", "Teto-Colgante"))
    nuevo = "\n".join(lin) + "\n"
    if nuevo == original:
        print(f"{ini}: sin cambios")
        return
    copia = ini + ".bak-miku"
    if accion == "poner" and not os.path.exists(copia):
        shutil.copy2(ini, copia)
        print(f"Copia de seguridad: {copia}")
    with open(ini, "w", encoding="utf-8") as f:
        f.write(nuevo)
    print(f"Actualizado: {ini}")

main()
