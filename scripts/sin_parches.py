#!/usr/bin/env python3
"""Busca parches y silenciadores en todo el repositorio.

La primera regla del proyecto es que ningún error se ignora, se apaga ni se
esquiva. Esta prueba la hace cumplir sola, en vez de depender de que alguien
se acuerde.

Busca las formas conocidas de tapar un fallo:

  || true  || :        el comando falla y el guion sigue como si nada
  2>/dev/null          se tira el error a la basura
  set +e               se apaga el corte al primer error
  --no-verify          se saltean los controles de git
  push --force         se pisa lo que subió otro
  catch (_) {}         en Dart: se traga la excepción sin anotarla
  catch {}  catch (e) {}   en JavaScript: lo mismo
  // ignore:  // ignore_for_file:   se apaga el análisis
  # noqa  # type: ignore           se apaga el análisis en Python
  exception when others then null  en SQL: se traga el error

Si algo de eso hace falta de verdad, se declara en la misma línea con
«parche-permitido: motivo». Queda a la vista, se puede buscar y hay que
escribir por qué. Lo que no se puede es que pase sin que nadie lo vea.

Uso:  python3 scripts/sin_parches.py
Sale con 1 si encuentra algo sin declarar.
"""

import os
import re
import sys

AQUI = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Carpetas que no son nuestras o no son código.
SALTAR = {
    '.git', 'node_modules', 'build', '.dart_tool', '.gradle', 'Pods',
    'contenido', 'docs', '.idea', '.vscode', 'android', 'ios', 'web_app',
}

EXTENSIONES = {'.sh', '.yml', '.yaml', '.dart', '.js', '.py', '.sql', '.md',
               '.html'}

# Cada regla: nombre, en qué archivos aplica, cómo se ve el parche y si vive
# dentro de un comentario. Esto último importa: «|| true» dentro de un
# comentario no tapa nada y hay que ignorarlo, pero «# noqa» y «// ignore:»
# SON comentarios, así que para esos hay que mirar la línea entera.
REGLAS = [
    ('se traga el error del comando', {'.sh', '.yml', '.yaml', '.py', '.html'},
     re.compile(r'\|\|\s*(true|:)(\s|$)'), False),
    ('tira el error a la basura', {'.sh', '.yml', '.yaml', '.py', '.dart'},
     re.compile(r'2>\s*/dev/null'), False),
    ('apaga el corte al primer error', {'.sh', '.yml', '.yaml'},
     re.compile(r'set\s+\+e'), False),
    ('saltea los controles de git', {'.sh', '.yml', '.yaml', '.py'},
     re.compile(r'--no-verify'), False),
    ('pisa lo que subió otro', {'.sh', '.yml', '.yaml', '.py'},
     re.compile(r'push\s+.*--force'), False),
    ('se traga la excepción', {'.dart'},
     re.compile(r'catch\s*\(\s*_\s*\)'), False),
    ('se traga la excepción', {'.js', '.html'},
     re.compile(r'catch\s*(\([^)]*\))?\s*\{\s*\}'), False),
    ('apaga el análisis', {'.dart'},
     re.compile(r'//\s*ignore(_for_file)?:'), True),
    ('apaga el análisis', {'.py'},
     re.compile(r'#\s*(noqa|type:\s*ignore)'), True),
    ('se traga el error', {'.sql'},
     re.compile(r'when\s+others\s+then\s+null', re.I), False),
]

# Esta misma prueba nombra los parches para poder buscarlos: no se busca a
# sí misma ni a su documentación.
ARCHIVOS_PROPIOS = {'scripts/sin_parches.py'}

# Con qué empieza un comentario en cada tipo de archivo.
COMENTARIO = {'.sh': '#', '.yml': '#', '.yaml': '#', '.py': '#',
              '.dart': '//', '.js': '//', '.sql': '--', '.md': None,
              # En HTML el comentario es <!-- -->, y además hay direcciones
              # con «//» adentro: se mira la línea entera.
              '.html': None}


def revisar():
    hallados = []
    declarados = 0
    for raiz, carpetas, archivos in os.walk(AQUI):
        carpetas[:] = [c for c in carpetas if c not in SALTAR and not c.startswith('.')]
        for nombre in archivos:
            ext = os.path.splitext(nombre)[1]
            if ext not in EXTENSIONES:
                continue
            ruta = os.path.join(raiz, nombre)
            rel = os.path.relpath(ruta, AQUI)
            if rel in ARCHIVOS_PROPIOS:
                continue
            try:
                with open(ruta, encoding='utf-8') as fh:
                    lineas = fh.readlines()
            except (UnicodeDecodeError, OSError):
                continue
            corte = COMENTARIO.get(ext)
            for n, linea in enumerate(lineas, 1):
                # Lo que está dentro de un comentario no tapa nada: este mismo
                # archivo y el de subir.sh nombran los parches para explicarlos.
                codigo = linea
                if corte:
                    i = linea.find(corte)
                    if i >= 0:
                        codigo = linea[:i]
                for motivo, exts, patron, en_comentario in REGLAS:
                    donde = linea if en_comentario else codigo
                    if ext not in exts or not patron.search(donde):
                        continue
                    if 'parche-permitido:' in linea:
                        declarados += 1
                        continue
                    hallados.append((rel, n, motivo, linea.strip()[:100]))
    return hallados, declarados


def main():
    hallados, declarados = revisar()
    if declarados:
        print(f'declarados a propósito (con su motivo): {declarados}')
    if not hallados:
        print('Sin parches: ningún error tapado.')
        return 0
    print(f'PARCHES SIN DECLARAR: {len(hallados)}')
    print()
    for rel, n, motivo, texto in hallados:
        print(f'  {rel}:{n}  ({motivo})')
        print(f'      {texto}')
    print()
    print('Se arregla de una de estas dos formas, nunca borrando la prueba:')
    print('  - que el error deje de taparse y se trate de verdad;')
    print('  - o, si hace falta, declarándolo en la línea con')
    print('    «parche-permitido: motivo» para que quede a la vista.')
    return 1


if __name__ == '__main__':
    sys.exit(main())
