"""Arma/actualiza contenido/recursos/assets/interfaz/interfaz.json con todo lo
que la app deja cambiar desde el servidor: cada texto (clave y texto de
fábrica), cada botón (id) y cada pantalla (nombre de la clase).

Respeta lo que ya se editó en el archivo; agrega lo nuevo y quita lo que ya
no existe en la app. Uso: python scripts/interfaz_inventario.py
"""
import json
import os
import subprocess
import re

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIB = os.path.join(RAIZ, 'app', 'lib')
ARCHIVO = os.path.join(RAIZ, 'contenido', 'recursos', 'assets', 'interfaz', 'interfaz.json')

AYUDA = ("Interfaz desde el servidor (sin compilar). 'textos': clave → texto (se "
         "puede poner un valor del servidor entre llaves dobles, como en las ayudas; {1}, {2}… son los "
         "números o nombres que pone la app y se pueden mover de lugar); si se borra o queda vacío, va el de "
         "fábrica. 'botones': id → lo que hace y cómo se ve cualquier pieza con id: oculto, apagado, "
         "mensaje (y titulo; con aviso: true sale como cartelito que se va solo), texto, accion (como en los avisos: biblia, rebano, juego:honda, "
         "enlace:https://…; en una pieza que no hacía nada la vuelve tocable), escala (1.1 = 10 % más "
         "grande), mover [x, y] en puntos, girar (grados), opacidad (0 a 1), imagen (otro dibujo del "
         "contenido en su lugar), latido (0.05 = late 5 %), latido_segundos, girando (segundos por vuelta). "
         "Además de los botones de la lista, son piezas: cada sección de pantalla como "
         "'NombreDePantalla.seccion' (ver '_secciones'); en el inicio 'inicio.ovejita', 'inicio.nombre', "
         "'inicio.panza', 'inicio.liga', 'inicio.espigas', 'inicio.talentos', 'inicio.lamparas', "
         "'inicio.barra', 'inicio.barra.<id>' (amigos, rebano, jugar, misiones, logros…), "
         "'inicio.boton.<id>' (los de los costados), 'inicio.arriba.<id>' (ayuda, avisos, ajustes) y "
         "'inicio.modo.<clave>' (aventura, girar, trivia). 'imagenes': 'assets/…png' → lo mismo que una "
         "pieza, para todas las veces que el juego usa ese dibujo (cambiarlo por otro, agrandarlo, que "
         "lata, que lleve a algún lado). "
         "'pantallas': nombre → {apagada, mensaje, escala_texto (0.7 a 1.5), orden, "
         "ocultas, columnas}; orden y ocultas usan los nombres de '_secciones'; columnas (1, 2 o 3) "
         "acomoda los botones de '_botones_en_grilla' (por defecto 2). Los que empiezan con _ son "
         "solo de referencia. Se regenera con "
         "scripts/interfaz_inventario.py.")


def desescapar(v):
    """Un literal de Dart como texto real (\\n es salto de línea, etc.)."""
    return re.sub(r'\\(.)', lambda m: {'n': '\n', 't': '\t'}.get(m.group(1), m.group(1)), v)


def fin_parentesis(s, i):
    """Índice del ')' que cierra el '(' de s[i] (saltando textos)."""
    nivel = 0
    j = i
    while j < len(s):
        c = s[j]
        if c == "'":
            j += 1
            while j < len(s) and s[j] != "'":
                j += 2 if s[j] == '\\' else 1
        elif c == '(':
            nivel += 1
        elif c == ')':
            nivel -= 1
            if nivel == 0:
                return j
        j += 1
    return len(s)


def secciones_de(s):
    """Secciones de seccionesServidor('Pantalla', [('id', [...]), …])."""
    salida = {}
    for m in re.finditer(r"seccionesServidor\(\s*'(\w+)'", s):
        a = m.start() + len('seccionesServidor')
        cuerpo = s[a:fin_parentesis(s, a)]
        salida[m.group(1)] = re.findall(r"\(\s*'([a-z_]+)',\s*\[", cuerpo)
        bot = re.search(r"botones:\s*const\s*\{([^}]*)\}", cuerpo)
        if bot:
            salida[m.group(1) + ':botones'] = re.findall(r"'(\w+)'", bot.group(1))
    return salida


def fuentes_locales():
    """El código de la app como está en la carpeta (lo que se va a compilar)."""
    for raiz, _, archivos in os.walk(LIB):
        for f in sorted(archivos):
            if f.endswith('.dart'):
                yield open(os.path.join(raiz, f), encoding='utf-8').read()


def fuentes_publicadas():
    """El código de la app que ya está subido (el de la última compilación).

    Los textos y botones que usa la app instalada no se borran del archivo
    hasta que una compilación nueva los reemplace; si no, el servidor dejaría
    de poder cambiarlos para quien tiene esa app.
    """
    raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    try:
        lista = subprocess.run(
            ['git', 'ls-tree', '-r', '--name-only', 'HEAD', 'app/lib'],
            cwd=raiz, capture_output=True, text=True, check=True,
        ).stdout.split()
    except (OSError, subprocess.CalledProcessError) as fallo:
        print(f'Sin git: solo se revisa el código local ({fallo})')
        return
    for nombre in lista:
        if nombre.endswith('.dart'):
            yield subprocess.run(
                ['git', 'show', f'HEAD:{nombre}'],
                cwd=raiz, capture_output=True, text=True, check=True,
            ).stdout


def leer(fuente, textos, botones, pantallas, secciones):
    for s in fuente:
        for k, v in re.findall(r"Interfaz\.[tf]\(\s*'([\w.]+)',\s*'((?:[^'\\]|\\.)*)'", s):
            textos.setdefault(k, desescapar(v))
        for k in re.findall(r"(?:AppButton\(\s*id:|BotonServidor\(\s*id:|Pieza\(\s*id:|_action\(|_boton\()\s*'([\w.]+)'", s):
            botones[k] = True
        for k, v in secciones_de(s).items():
            secciones.setdefault(k, v)
        pantallas.update(re.findall(r'class (\w+(?:Screen|Game))\s+extends\s+State(?:ful|less)Widget', s))


def escaneo():
    textos, botones, pantallas = {}, {}, set()
    global SECCIONES
    SECCIONES = {}
    # Primero el local (manda su texto y sus secciones), después lo publicado.
    leer(fuentes_locales(), textos, botones, pantallas, SECCIONES)
    leer(fuentes_publicadas(), textos, botones, pantallas, SECCIONES)
    return textos, botones, sorted(pantallas)


def secc(nombre, datos):
    """Anota (de referencia) las secciones que se pueden ordenar u ocultar."""
    datos = dict(datos)
    if nombre in SECCIONES:
        datos['_secciones'] = SECCIONES[nombre]
    if nombre + ':botones' in SECCIONES:
        datos['_botones_en_grilla'] = SECCIONES[nombre + ':botones']
    return datos


def main():
    textos, botones, pantallas = escaneo()
    viejo = {}
    if os.path.exists(ARCHIVO):
        viejo = json.load(open(ARCHIVO, encoding='utf-8'))
    vt, vb, vp = viejo.get('textos', {}), viejo.get('botones', {}), viejo.get('pantallas', {})
    nuevo = {
        '_ayuda': AYUDA,
        'textos': {k: vt.get(k, v) for k, v in sorted(textos.items())},
        'botones': {k: vb.get(k, {}) for k in sorted(botones)},
        'pantallas': {k: secc(k, vp.get(k, {})) for k in pantallas},
        # Lo que el servidor cambia de cada dibujo (se escribe a mano).
        'imagenes': viejo.get('imagenes', {}),
    }
    os.makedirs(os.path.dirname(ARCHIVO), exist_ok=True)
    with open(ARCHIVO, 'w', encoding='utf-8') as fh:
        json.dump(nuevo, fh, ensure_ascii=False, indent=1)
        fh.write('\n')
    print(f"{len(nuevo['textos'])} textos, {len(nuevo['botones'])} botones, {len(nuevo['pantallas'])} pantallas")


if __name__ == '__main__':
    main()
