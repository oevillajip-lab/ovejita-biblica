"""Arma/actualiza contenido/recursos/assets/interfaz/interfaz.json con todo lo
que la app deja cambiar desde el servidor: cada texto (clave y texto de
fábrica), cada botón (id) y cada pantalla (nombre de la clase).

Respeta lo que ya se editó en el archivo; agrega lo nuevo y quita lo que ya
no existe en la app. Uso: python scripts/interfaz_inventario.py
"""
import json
import os
import re

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIB = os.path.join(RAIZ, 'app', 'lib')
ARCHIVO = os.path.join(RAIZ, 'contenido', 'recursos', 'assets', 'interfaz', 'interfaz.json')

AYUDA = ("Interfaz desde el servidor (sin compilar). 'textos': clave → texto (se "
         "puede poner un valor del servidor entre llaves dobles, como en las ayudas); si se borra o queda vacío, va el de "
         "fábrica. 'botones': id → {oculto, apagado, mensaje, texto, accion} (accion "
         "como en los avisos: biblia, rebano, juego:honda, enlace:https://…). "
         "'pantallas': nombre → {apagada, mensaje, escala_texto (0.7 a 1.5), orden, "
         "ocultas}; orden y ocultas usan los nombres de '_secciones' (solo de referencia). Se regenera con "
         "scripts/interfaz_inventario.py.")


def desescapar(v):
    """Un literal de Dart como texto real (\\n es salto de línea, etc.)."""
    return re.sub(r'\\(.)', lambda m: {'n': '\n', 't': '\t'}.get(m.group(1), m.group(1)), v)


def secciones_de(s):
    """Secciones de seccionesServidor('Pantalla', [('id', [...]), …])."""
    salida = {}
    for m in re.finditer(r"seccionesServidor\(\s*'(\w+)'", s):
        resto = s[m.end():]
        fin = resto.find('\n                      ]),') if '\n                      ]),' in resto else len(resto)
        ids = re.findall(r"\(\s*'([a-z_]+)',\s*\[", resto[:fin])
        salida[m.group(1)] = ids
    return salida


def escaneo():
    textos, botones, pantallas = {}, {}, set()
    global SECCIONES
    SECCIONES = {}
    for raiz, _, archivos in os.walk(LIB):
        for f in sorted(archivos):
            if not f.endswith('.dart'):
                continue
            s = open(os.path.join(raiz, f), encoding='utf-8').read()
            for k, v in re.findall(r"Interfaz\.t\(\s*'([\w.]+)',\s*'((?:[^'\\]|\\.)*)'", s):
                textos[k] = desescapar(v)
            for k in re.findall(r"(?:AppButton\(\s*id:|BotonServidor\(\s*id:|_action\(|_boton\()\s*'([\w.]+)'", s):
                botones[k] = True
            SECCIONES.update(secciones_de(s))
            pantallas.update(re.findall(r'class (\w+(?:Screen|Game))\s+extends\s+State(?:ful|less)Widget', s))
    return textos, botones, sorted(pantallas)


def secc(nombre, datos):
    """Anota (de referencia) las secciones que se pueden ordenar u ocultar."""
    datos = dict(datos)
    if nombre in SECCIONES:
        datos['_secciones'] = SECCIONES[nombre]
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
    }
    os.makedirs(os.path.dirname(ARCHIVO), exist_ok=True)
    with open(ARCHIVO, 'w', encoding='utf-8') as fh:
        json.dump(nuevo, fh, ensure_ascii=False, indent=1)
        fh.write('\n')
    print(f"{len(nuevo['textos'])} textos, {len(nuevo['botones'])} botones, {len(nuevo['pantallas'])} pantallas")


if __name__ == '__main__':
    main()
