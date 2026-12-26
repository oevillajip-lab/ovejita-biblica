#!/usr/bin/env python3
"""Rearma todos los juegos HTML en su carpeta del servidor.

Existe porque arreglar el código de un juego no alcanza: hasta que no se
rearma, lo que juega la gente sigue siendo el HTML viejo. Y las carpetas no
siempre se llaman igual que el juego (arca se publica como arca_noe), así que
rearmar a mano se presta a publicar en el lugar equivocado, que no da error:
simplemente no le llega al jugador.

Uso:  python3 -I scripts/armar_juegos.py
"""
import json
import os
import subprocess
import sys

AQUI = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FUENTES = os.path.join(AQUI, 'juegos-html')

lista = json.load(open(os.path.join(FUENTES, 'publicados.json'), encoding='utf-8'))
juegos = lista['juegos']

fallaron = []
for fuente, carpeta in sorted(juegos.items()):
    r = subprocess.run([sys.executable, '-I', os.path.join(FUENTES, 'armar.py'),
                        fuente, '--carpeta', carpeta],
                       capture_output=True, text=True, cwd=AQUI)
    if r.returncode:
        fallaron.append(fuente)
        print(f'  MAL   {fuente} -> {carpeta}')
        print('        ' + (r.stderr or r.stdout).strip().replace('\n', '\n        '))
    else:
        print(f'  armado {fuente} -> {carpeta}')

# La gran aventura se arma por otro camino y hoy ese camino está roto. No se
# tapa: se dice en cada corrida, para que no se olvide.
print('\nAparte: La gran aventura (viajera) no entra acá. ' + lista['_aparte'])

if fallaron:
    sys.exit(f'NO SE PUDIERON ARMAR: {", ".join(fallaron)}')
print(f'{len(juegos)} juegos armados.')
