#!/usr/bin/env python3
"""Activa la bandeja ("tray") en la configuración de Waybar sin tocar el resto (deja una copia .bak-miku).

Salida: 0 = ya estaba o se activó; 3 = hay que hacerlo a mano.
"""
import glob, os, re, shutil, signal, sys

LISTAS = ("modules-right", "modules-center", "modules-left")
CASA = os.path.expanduser("~")
CONF = os.environ.get("XDG_CONFIG_HOME") or CASA + "/.config"


class Json:
    """JSON con comentarios y comas finales, como el de Waybar. Cada nodo es (tipo, inicio, valor)."""
    def __init__(self, texto):
        self.t, self.i = texto, 0
        self.raiz = self.valor()
        self.blanco()
        if self.i != len(texto):
            raise ValueError("sobra texto al final")

    def blanco(self):
        self.i = re.compile(r"(?:\s+|//[^\n]*|/\*.*?\*/)*", re.S).match(self.t, self.i).end()

    def ver(self):
        self.blanco()
        if self.i >= len(self.t):
            raise ValueError("el archivo está incompleto")
        return self.t[self.i]

    def texto(self):
        m = re.compile(r'"((?:[^"\\]|\\.)*)"', re.S).match(self.t, self.i)
        if not m:
            raise ValueError(f"se esperaba un texto en la posición {self.i}")
        self.i = m.end()
        return m[1]

    def valor(self):
        c, ini = self.ver(), self.i
        if c in "{[":
            self.i += 1
            cierre, hijos = "}]"[c == "["], []
            while self.ver() != cierre:
                clave = None
                if c == "{":
                    clave = self.texto()
                    if self.ver() != ":":
                        raise ValueError(f"falta ':' en la posición {self.i}")
                    self.i += 1
                hijos.append((clave, self.valor()))
                if self.ver() == ",":
                    self.i += 1
                elif self.ver() != cierre:
                    raise ValueError(f"falta ',' en la posición {self.i}")
            self.i += 1
            return c, ini, hijos
        if c == '"':
            return "s", ini, self.texto()
        m = re.compile(r"[-+.\w]+").match(self.t, self.i)
        if not m:
            raise ValueError(f"carácter inesperado en la posición {self.i}")
        self.i = m.end()
        return "l", ini, m[0]


def simple(n):
    """El contenido sin posiciones, para comparar antes y después."""
    return (n[0], [(k, simple(v)) for k, v in n[2]]) if n[0] in "{[" else (n[0], n[2])


def barras(raiz):
    return [raiz] if raiz[0] == "{" else [v for _, v in raiz[2] if v[0] == "{"]


def tiene_tray(n):
    if n[0] == "[" and any(v[0] == "s" and v[2].split("#")[0] == "tray" for _, v in n[2]):
        return True
    return n[0] in "{[" and any(tiene_tray(v) for _, v in n[2])


def en_marcha():
    """(pid, configuración indicada con -c) de cada Waybar del usuario."""
    for d in glob.glob("/proc/[0-9]*"):
        try:
            if os.stat(d).st_uid != os.getuid() or open(d + "/comm").read().strip() != "waybar":
                continue
            a = open(d + "/cmdline").read().split("\0")
            c = None
            for i, x in enumerate(a):
                if x in ("-c", "--config") and i + 1 < len(a):
                    c = a[i + 1]
                elif x.startswith("--config="):
                    c = x.split("=", 1)[1]
            yield int(d[6:]), c and os.path.join(os.readlink(d + "/cwd"), os.path.expanduser(c))
        except OSError:
            pass


def configuracion():
    for _, c in en_marcha():
        if c:
            return c
    for d in (CONF + "/waybar", CASA + "/.config/waybar", CASA + "/waybar", "/etc/xdg/waybar"):
        for n in ("config", "config.jsonc"):
            if os.path.isfile(f"{d}/{n}"):
                return f"{d}/{n}"
    return None


def leer(ruta):
    with open(ruta, encoding="utf-8", newline="") as f:
        return f.read()


def incluidos(raiz, vistos):
    for b in barras(raiz):
        for k, v in b[2]:
            if k != "include":
                continue
            for r in ([v] if v[0] == "s" else [x for _, x in v[2]] if v[0] == "[" else []):
                for f in sorted(glob.glob(os.path.expandvars(os.path.expanduser(str(r[2]))))):
                    if os.path.realpath(f) not in vistos:
                        vistos.add(os.path.realpath(f))
                        yield f


def insertar(t, lista):
    """Pone "tray" como primer módulo, con el mismo formato que el resto."""
    i = lista[1] + 1
    if not lista[2]:
        return t[:i] + '"tray"' + t[i:]
    p = lista[2][0][1][1]
    sangria = re.search(r"\n[ \t]*\Z", t[i:p])
    return t[:p] + '"tray",' + (sangria[0] if sangria else " ") + t[p:]


def a_mano(motivo, ruta):
    print(f'{motivo}\nAñade "tray" a "modules-right" en {ruta} y reinicia Waybar:\n  "modules-right": ["tray", …tus módulos…],')
    sys.exit(3)


def main():
    principal = configuracion()
    if not principal:
        a_mano("No encuentro la configuración de Waybar.", CONF + "/waybar/config")
    try:
        vistos, docs = {os.path.realpath(principal)}, [(principal, leer(principal))]
        for ruta, t in docs:                        # la lista crece con los "include"
            docs += [(f, leer(f)) for f in incluidos(Json(t).raiz, vistos)]
        arboles = [(r, t, Json(t).raiz) for r, t in docs]
    except (ValueError, OSError, RecursionError) as e:
        a_mano(f"No puedo leer con seguridad la configuración de Waybar ({e}).", principal)
    if any(tiene_tray(a) for _, _, a in arboles):
        print("Waybar ya tiene la bandeja activada.")
        return
    destino = next(((r, t, v) for clave in LISTAS for r, t, a in arboles for b in barras(a)
                    for k, v in b[2] if k == clave and v[0] == "["), None)
    if not destino:
        a_mano("La configuración de Waybar no tiene listas de módulos.", principal)
    ruta, t, lista = destino
    nuevo = insertar(t, lista)
    # comprobación: lo único distinto es "tray"
    antes, despues = Json(t).raiz, Json(nuevo).raiz
    lista_antes = next(v for b in barras(antes) for k, v in b[2] if v[1] == lista[1] and v[0] == "[")
    lista_antes[2].insert(0, (None, ("s", 0, "tray")))
    if simple(antes) != simple(despues):
        a_mano("No puedo editar con seguridad la configuración de Waybar.", ruta)
    ruta = os.path.realpath(ruta)
    try:
        if ruta.startswith("/etc/"):                # la del sistema no se toca: se copia a la carpeta personal
            final = f"{CONF}/waybar/{os.path.basename(ruta)}"
            if ruta != os.path.realpath(principal) or os.path.exists(final):
                a_mano("La configuración de Waybar es la del sistema.", ruta)
            os.makedirs(os.path.dirname(final), exist_ok=True)
        else:
            final = ruta
            if not os.path.exists(ruta + ".bak-miku"):
                shutil.copy2(ruta, ruta + ".bak-miku")
                print(f"Copia de seguridad: {ruta}.bak-miku")
        with open(final, "w", encoding="utf-8", newline="") as f:
            f.write(nuevo)
    except OSError as e:
        a_mano(f"No puedo escribir la configuración de Waybar ({e.strerror}).", ruta)
    print(f"Bandeja activada en Waybar: {final}")
    for pid, _ in en_marcha():                      # recargar, solo si Waybar ya atiende esa señal
        try:
            if int(re.search(r"SigCgt:\s*(\w+)", open(f"/proc/{pid}/status").read())[1], 16) >> (signal.SIGUSR2 - 1) & 1:
                os.kill(pid, signal.SIGUSR2)
        except OSError:
            pass


main()
