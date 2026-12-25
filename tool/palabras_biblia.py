"""Saca los nombres propios de la Biblia para los juegos de palabras.

La sopa (y mañana el crucigrama) necesitan muchos más nombres de los que se
pueden escribir a mano. La Biblia entera ya está publicada en el servidor,
así que se sacan de ahí.

Un nombre propio se reconoce porque va en mayúscula en medio de la oración.
Eso solo no alcanza: «Señor», «Padre» o «Acaso» también van en mayúscula.
El filtro que los separa es comparar con cuántas veces aparece la MISMA
palabra en minúscula: un nombre propio casi nunca aparece así.

Correr:  python3 tool/palabras_biblia.py
Escribe en juegos.json tres grupos según lo conocido que sea el nombre:
«biblia_conocidos», «biblia» y «biblia_raras» (estas últimas no se les dan a
los más chiquitos).
"""
import collections
import json
import os
import re
import sys
import unicodedata

BIBLIA = 'contenido/recursos/assets/biblia'
VERSION = 'spabll'
JUEGOS = 'contenido/recursos/assets/juegos/juegos.json'

# Cuántas veces tiene que aparecer para entrar, y cuántas letras puede tener
# (más de 12 no entra en la grilla de un celular).
MINIMO = 5
CONOCIDO = 50
# Entre MINIMO y esto, son nombres de verdad pero poco conocidos (Jedutún,
# Ahimaas): van aparte para no dárselos a los más chiquitos.
RARA = 10
LARGO = (3, 12)
# Si aparece en minúscula más de esta parte de las veces, no es un nombre.
TOPE_MINUSCULA = 0.10


def pelar(p):
    return ''.join(c for c in unicodedata.normalize('NFD', p)
                   if unicodedata.category(c) != 'Mn')


def contar():
    """Dos cuentas por palabra: veces que es nombre propio y veces en minúscula.

    Vale como nombre propio cuando va en mayúscula, NO abre la oración y NO
    está pegada a otra palabra en mayúscula. Lo último importa: esta versión
    escribe los nombres compuestos con espacio («Bet Zur», «Hazar Susim»), y
    «Bet» suelta no es una palabra que nadie pueda buscar en una grilla.
    """
    base = os.path.join(BIBLIA, VERSION)
    mayus, minus = collections.Counter(), collections.Counter()
    # El guion va DENTRO de la palabra: así «Bet-shán» queda entera y se
    # descarta sola más abajo (no es una palabra para una grilla de letras),
    # en vez de dejar suelta una «Bet» que no significa nada.
    palabra = re.compile(r"[A-Za-zÁÉÍÓÚÑáéíóúñ]+(?:-[A-Za-zÁÉÍÓÚÑáéíóúñ]+)*")
    cierra = ('.', '!', '?', ':', ';', '»', '"')
    for f in sorted(os.listdir(base)):
        if not f.endswith('.json'):
            continue
        with open(os.path.join(base, f), encoding='utf-8') as fh:
            libro = json.load(fh)
        # libros.json es el índice de la carpeta, no un libro.
        if not isinstance(libro, dict) or 'capitulos' not in libro:
            continue
        for cap in libro['capitulos']:
            for v in cap:
                texto = v[1] if isinstance(v, list) and len(v) > 1 else ''
                if not isinstance(texto, str):
                    continue
                tokens = [(m.group(0), m.start(), m.end()) for m in palabra.finditer(texto)]
                for i, (w, ini, fin) in enumerate(tokens):
                    if w[0].islower():
                        minus[pelar(w).upper()] += 1
                        continue
                    if i == 0:
                        continue                      # abre el versículo
                    antes = texto[tokens[i - 1][2]:ini]
                    if any(c in antes for c in cierra):
                        continue                      # abre la oración
                    if tokens[i - 1][0][0].isupper():
                        continue                      # pegada a otra mayúscula
                    if i + 1 < len(tokens) and tokens[i + 1][0][0].isupper():
                        sig = texto[fin:tokens[i + 1][1]]
                        if not any(c in sig for c in cierra):
                            continue                  # nombre compuesto
                    mayus[w] += 1
    return mayus, minus


def elegir(mayus, minus):
    nombres = []
    for p, veces in mayus.items():
        letras = pelar(p)
        if not (LARGO[0] <= len(letras) <= LARGO[1]):
            continue
        if not letras.isalpha() or not letras.isascii():
            continue
        if veces < MINIMO:
            continue
        # El filtro que separa un nombre de una palabra común.
        if minus[letras.upper()] > veces * TOPE_MINUSCULA:
            continue
        nombres.append((p.upper(), veces))
    nombres.sort(key=lambda x: (-x[1], x[0]))
    return nombres


def main():
    mayus, minus = contar()
    nombres = elegir(mayus, minus)
    conocidos = [p for p, v in nombres if v >= CONOCIDO]
    resto = [p for p, v in nombres if RARA <= v < CONOCIDO]
    raras = [p for p, v in nombres if v < RARA]

    with open(JUEGOS, encoding='utf-8') as fh:
        datos = json.load(fh, object_pairs_hook=collections.OrderedDict)
    grupos = datos['sopa']['palabras']
    # Lo que ya estaba escrito a mano manda: no se repite acá.
    amano = {pelar(p).upper() for g, l in grupos.items()
             if not g.startswith('biblia') for p in l}
    conocidos = [p for p in conocidos if pelar(p).upper() not in amano]
    resto = [p for p in resto if pelar(p).upper() not in amano]
    raras = [p for p in raras if pelar(p).upper() not in amano]
    grupos['biblia_conocidos'] = conocidos
    grupos['biblia'] = resto
    grupos['biblia_raras'] = raras

    with open(JUEGOS, 'w', encoding='utf-8') as fh:
        json.dump(datos, fh, ensure_ascii=False, indent=1)
        fh.write('\n')

    total = sum(len(l) for l in grupos.values())
    print(f'nombres en mayúscula hallados : {len(mayus)}')
    print(f'pasan el filtro               : {len(nombres)}')
    print(f'  conocidos ({CONOCIDO}+ veces)      : {len(conocidos)}')
    print(f'  corrientes ({RARA}-{CONOCIDO - 1} veces)    : {len(resto)}')
    print(f'  raras ({MINIMO}-{RARA - 1} veces)           : {len(raras)}')
    print(f'palabras del juego, en total  : {total}')
    print()
    print('muestra de conocidos:', ', '.join(conocidos[:18]))
    print('muestra del resto   :', ', '.join(resto[:18]))
    print('muestra de raras    :', ', '.join(raras[:18]))


if __name__ == '__main__':
    sys.exit(main())
