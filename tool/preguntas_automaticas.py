#!/usr/bin/env python3
"""Saca preguntas directamente del texto bíblico, sin inventar nada.

No reemplaza a generar_preguntas.py: lo alimenta. Escribe en el mismo formato
que ya entiende ese script, así la verificación contra el texto, el armado de
la migración y el mezclado de opciones siguen siendo los de siempre.

Son tres familias, todas recortadas del versículo real, con su libro,
capítulo y número al lado para que cualquiera pueda comprobarlas:

  tapar     Un nombre propio, un objeto o un número del versículo, con tres
            malas del mismo libro (creíbles, no se adivina por descarte).
            Sale a tool/preguntas/versiculos.tsv.
  libro     «¿De qué libro es este versículo?». Solo con versículos que traen
            un nombre que casi no aparece en otro libro, así la pregunta se
            puede contestar de verdad. Sale a 07-automaticas.txt.
  quien     «¿Quién dijo esto?», de los versículos con «X dijo: «...»».
            Sale a 07-automaticas.txt.

Uso:  python3 tool/preguntas_automaticas.py [--version spabes] [--max 2500]
      python3 tool/generar_preguntas.py        (después, como siempre)
"""

from __future__ import annotations

import argparse
import json
import random
import re
import unicodedata
from collections import Counter, defaultdict
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
# La misma Biblia que trae la app y con la que verifica
# generar_preguntas.py: si se genera de otra traducción, ninguna
# pregunta coincide con el texto que el jugador lee.
BIBLIA = RAIZ / 'app/assets/biblia'
SALIDA_TSV = RAIZ / 'tool/preguntas/versiculos.tsv'
SALIDA_TXT = RAIZ / 'tool/preguntas/07-automaticas.txt'

# Mayúscula no siempre es nombre propio: estas son las que engañan.
NO_SON_NOMBRES = {
    'Él', 'Ella', 'Ellos', 'Ellas', 'Esto', 'Esta', 'Este', 'Esos', 'Esas',
    'Por', 'Pero', 'Porque', 'Pues', 'Para', 'Entonces', 'Cuando', 'Como',
    'Así', 'Luego', 'También', 'Después', 'Todo', 'Toda', 'Todos', 'Todas',
    'Ahora', 'Aunque', 'Mientras', 'Antes', 'Desde', 'Hasta', 'Sobre',
    'Varones', 'Hermanos', 'Hijos', 'Hijas', 'Padre', 'Madre', 'Rey', 'Reina',
    'Señor', 'Dios', 'Jehová', 'Espíritu', 'Amén', 'Sin', 'Con', 'Según',
    'Miren', 'Mira', 'Oigan', 'Vayan', 'Vengan', 'Digan', 'Hagan', 'Nadie',
    'Cada', 'Otro', 'Otra', 'Otros', 'Otras', 'Mucho', 'Muchos', 'Alguno',
    'Nunca', 'Siempre', 'Jamás', 'Quien', 'Quién', 'Cual', 'Cuál', 'Donde',
    # Artículos y determinantes: aparecen con mayúscula a mitad de frase
    # después de una comilla o un guion de diálogo y parecen nombres.
    'Los', 'Las', 'Unos', 'Unas', 'Una', 'Sus', 'Mis', 'Tus', 'Nuestro',
    'Nuestra', 'Nuestros', 'Vuestro', 'Algunos', 'Algunas', 'Ambos',
    'Dos', 'Tres', 'Cuatro', 'Cinco', 'Seis', 'Siete', 'Ocho', 'Nueve',
    'Diez', 'Cuán', 'Fuente', 'Buenos', 'Acaso', 'Bueno', 'Buena',
    'Cómo', 'Qué', 'Quiénes', 'Cuándo', 'Cuánto', 'Cuántos', 'Dónde',
    'Adónde', 'Vengan', 'Volvió', 'Levántate', 'Escucha', 'Escuchen',
}

# Para tapar un objeto: sustantivos concretos y contables que un chico ubica.
OBJETOS = {
    'agua', 'aguas', 'pan', 'panes', 'vino', 'aceite', 'trigo', 'cebada',
    'oveja', 'ovejas', 'cordero', 'corderos', 'cabra', 'cabras', 'buey',
    'bueyes', 'burro', 'burros', 'camello', 'camellos', 'caballo', 'caballos',
    'león', 'leones', 'pez', 'peces', 'ave', 'aves', 'paloma', 'palomas',
    'cuervo', 'serpiente', 'pescado', 'piedra', 'piedras', 'roca', 'rocas',
    'arena', 'polvo', 'barro', 'madera', 'oro', 'plata', 'bronce', 'hierro',
    'arca', 'barca', 'barco', 'red', 'redes', 'copa', 'jarra', 'vasija',
    'canasta', 'túnica', 'manto', 'sandalias', 'cinturón', 'corona', 'anillo',
    'espada', 'escudo', 'lanza', 'arco', 'flechas', 'honda', 'vara', 'bastón',
    'lámpara', 'lámparas', 'candelabro', 'altar', 'templo', 'tienda', 'casa',
    'puerta', 'ventana', 'muro', 'muralla', 'torre', 'pozo', 'río', 'mar',
    'monte', 'montaña', 'desierto', 'jardín', 'huerto', 'campo', 'viña',
    'higuera', 'olivo', 'árbol', 'árboles', 'fruto', 'frutos', 'semilla',
    'estrella', 'estrellas', 'sol', 'luna', 'nube', 'nubes', 'fuego', 'humo',
    'pan', 'miel', 'leche', 'sal', 'cueva', 'cárcel', 'carro', 'yugo',
    'trono', 'cetro', 'libro', 'rollo', 'carta', 'moneda', 'monedas',
}

NUMEROS = {
    'dos', 'tres', 'cuatro', 'cinco', 'seis', 'siete', 'ocho', 'nueve',
    'diez', 'once', 'doce', 'quince', 'veinte', 'treinta', 'cuarenta',
    'cincuenta', 'sesenta', 'setenta', 'ochenta', 'noventa', 'cien',
    'ciento', 'doscientos', 'trescientos', 'quinientos', 'mil',
}

# Mayúscula de arranque de oración o de cita («“Había un hombre…») no es
# nombre propio: se exige que venga después de minúscula, coma o espacio
# que no siga a un signo de apertura.
NOMBRE = re.compile(
    r'(?<!^)(?<![.;:¿¡!?«»“”"]\s)(?<![«“"¿¡])'
    r'\b([A-ZÁÉÍÓÚÑ][a-záéíóúñ]{2,})\b')
# VBL usa “ ”, otras versiones « »: se aceptan las dos.
HABLA = re.compile(
    r'\b(?:dijo|respondió|contestó|preguntó|exclamó|gritó)[:,]\s*'
    r'(?:«(?P<a>.{20,110}?)»|“(?P<b>.{20,110}?)”)')
# «según dijo», «porque dijo»: ahí el que habla no es el nombre anterior.
NO_MANDA = re.compile(r'\b(según|porque|como|cuando|aunque|pues)\b', re.I)


def sin_tildes(s: str) -> str:
    s = unicodedata.normalize('NFD', s)
    return ''.join(c for c in s if unicodedata.category(c) != 'Mn')


def cargar(version: str) -> tuple[dict, dict]:
    """Devuelve {LIBRO: [[(vers, texto)...]...]} y los datos de cada libro."""
    carpeta = BIBLIA / version
    libros, meta = {}, {}
    for f in sorted(carpeta.glob('*.json')):
        d = json.loads(f.read_text(encoding='utf-8'))
        if f.name == 'libros.json':
            meta = {b['id']: b for b in d}
        else:
            libros[d['id']] = d['capitulos']
    if not meta:
        raise SystemExit(f'falta libros.json en {carpeta}')
    return libros, meta


def nombres_por_libro(libros: dict) -> tuple[dict, Counter]:
    por_libro: dict[str, Counter] = defaultdict(Counter)
    total: Counter = Counter()
    for lib, caps in libros.items():
        for cap in caps:
            for _, t in cap:
                for m in NOMBRE.finditer(t):
                    w = m.group(1)
                    if w in NO_SON_NOMBRES:
                        continue
                    por_libro[lib][w] += 1
                    total[w] += 1
    return por_libro, total


def malas(pool: list[str], buena: str, az: random.Random) -> list[str] | None:
    """Tres opciones falsas del mismo libro, distintas entre sí y de la buena.

    Se comparan sin tildes ni mayúsculas: «Sión» y «sion» serían la misma
    opción dos veces y la pregunta tendría dos respuestas buenas."""
    buena_s = sin_tildes(buena).lower()
    vistas = {buena_s}
    cand = []
    for p in pool:
        k = sin_tildes(p).lower()
        if k in vistas:
            continue
        vistas.add(k)
        cand.append(p)
    if len(cand) < 3:
        return None
    return az.sample(cand, 3)


def tapado(texto: str, palabra: str) -> str:
    return re.sub(rf'\b{re.escape(palabra)}\b', '_', texto, count=1)


def sin_repetir(filas, pos_texto, por_palabras=False):
    """Saca las que preguntan lo mismo: la Biblia repite versículos enteros
    en los pasajes paralelos (Reyes y Crónicas, por ejemplo).

    Con por_palabras compara el conjunto de palabras y no el orden, que es
    como se diferencian algunos paralelos («tres principales guerreros» y
    «tres guerreros principales» son el mismo versículo contado dos veces)."""
    vistas, limpias = set(), []
    for f in filas:
        texto = sin_tildes(str(f[pos_texto])).lower()
        palabras = re.sub(r'[^a-z0-9ñ ]+', ' ', texto).split()
        if por_palabras:
            # El verificador recorta el versículo alrededor del hueco, así que
            # dos pasajes paralelos con el mismo entorno quedan idénticos. Se
            # compara esa ventana: ocho palabras a cada lado del hueco.
            tap = re.sub(r'[^a-z0-9ñ_ ]+', ' ', sin_tildes(str(f[8])).lower())
            trozos = tap.split()
            try:
                i = next(k for k, w in enumerate(trozos) if '_' in w)
            except StopIteration:
                i = 0
            clave = str(f[5]) + '|' + ' '.join(trozos[max(0, i - 8):i + 9])
        else:
            clave = ' '.join(palabras)
        if clave in vistas:
            continue
        vistas.add(clave)
        limpias.append(f)
    return limpias


def familia_tapar(libros, por_libro, az, tope):
    """Tapa un nombre propio, un objeto o un número; uno solo por versículo."""
    filas = []
    for lib, caps in libros.items():
        nombres = [w for w, n in por_libro[lib].items() if n >= 2]
        for ci, cap in enumerate(caps, 1):
            for vn, t in cap:
                if not 40 < len(t) < 160:
                    continue
                # Nombre propio: tiene que haber exactamente uno, para que
                # tapado no quede ambiguo.
                hallados = [w for w in por_libro[lib]
                            if re.search(rf'\b{re.escape(w)}\b', t)]
                if len(hallados) == 1 and len(nombres) >= 4:
                    w = hallados[0]
                    ms = malas(nombres, w, az)
                    if ms:
                        filas.append(('kta', 'p', lib, ci, vn, w, ms, t, tapado(t, w)))
                        continue
                # Objeto o número, si no hubo nombre.
                palabras = re.findall(r'\b[a-záéíóúñ]+\b', t)
                objs = [p for p in palabras if p in OBJETOS]
                nums = [p for p in palabras if p in NUMEROS]
                if len(objs) == 1:
                    ms = malas(sorted(OBJETOS), objs[0], az)
                    if ms:
                        filas.append(('kta', 'a', lib, ci, vn, objs[0], ms, t, tapado(t, objs[0])))
                elif len(nums) == 1:
                    ms = malas(sorted(NUMEROS), nums[0], az)
                    if ms:
                        filas.append(('kta', 'l', lib, ci, vn, nums[0], ms, t, tapado(t, nums[0])))
    # Por el versículo entero (pasajes paralelos: Samuel y Crónicas
    # cuentan lo mismo) y por el versículo ya tapado.
    filas = sin_repetir(sin_repetir(sin_repetir(filas, 7), 8), 7, True)
    az.shuffle(filas)
    return filas[:tope]


def familia_libro(libros, meta, por_libro, total, az, tope):
    """¿De qué libro es? Solo con versículos que traen un nombre propio de
    ese libro y casi de ningún otro: si no, la pregunta no se puede contestar."""
    propios: dict[str, set] = {}
    for lib, c in por_libro.items():
        marca = {w for w, n in c.items() if n >= 4 and n / total[w] >= 0.85}
        if marca:
            propios[lib] = marca
    filas = []
    ids = list(libros)
    for lib, caps in libros.items():
        if lib not in propios:
            continue
        hermanos = [x for x in ids
                    if x != lib and meta[x]['testamento'] == meta[lib]['testamento']]
        if len(hermanos) < 3:
            continue
        for ci, cap in enumerate(caps, 1):
            for vn, t in cap:
                if not 60 < len(t) < 170 or '«' in t or '“' in t:
                    continue
                if not any(re.search(rf'\b{re.escape(w)}\b', t) for w in propios[lib]):
                    continue
                tres = az.sample(hermanos, 3)
                filas.append(('ta', 'l', lib, ci, vn, t, tres))
    filas = sin_repetir(filas, 5)
    az.shuffle(filas)
    return filas[:tope]


def quienes_hablan(libros) -> set[str]:
    """Nombres que en algún lugar de la Biblia aparecen hablando.

    Sirven de distractores para «¿quién dijo esto?»: si se toma cualquier
    nombre propio salen opciones como «Arca» o «Monte», que no son personas
    y delatan la respuesta."""
    cuenta: Counter = Counter()
    for caps in libros.values():
        for cap in caps:
            for _, t in cap:
                m = HABLA.search(t)
                if not m:
                    continue
                antes = t[:m.start()]
                for w in NOMBRE.findall(antes):
                    if w not in NO_SON_NOMBRES:
                        cuenta[w] += 1
    # Tres veces o más: así un lugar que por casualidad quedó antes de un
    # «dijo» («en Berea… dijo») no termina de opción.
    return {w for w, n in cuenta.items() if n >= 3}


def familia_quien(libros, por_libro, az, tope, gente):
    """¿Quién dijo esto? Solo cuando se sabe sin dudar quién habla: un único
    nombre antes del verbo, pegado a él y sin un «según» o un «porque» en el
    medio (en «su madre, según dijo» el que habla no es el nombre anterior)."""
    filas = []
    for lib, caps in libros.items():
        nombres = [w for w, n in por_libro[lib].items()
                   if n >= 3 and w in gente]
        if len(nombres) < 4:
            continue
        for ci, cap in enumerate(caps, 1):
            for vn, t in cap:
                m = HABLA.search(t)
                if not m:
                    continue
                antes = t[:m.start()]
                cand = [w for w in NOMBRE.findall(antes) if w not in NO_SON_NOMBRES]
                primera = re.match(r'^([A-ZÁÉÍÓÚÑ][a-záéíóúñ]{2,})\b', t)
                if primera and primera.group(1) not in NO_SON_NOMBRES:
                    cand.insert(0, primera.group(1))
                unicos = list(dict.fromkeys(cand))
                if len(unicos) != 1:
                    continue
                quien = unicos[0]
                cola = antes[antes.rfind(quien) + len(quien):]
                if len(cola) > 40 or NO_MANDA.search(cola):
                    continue
                ms = malas(nombres, quien, az)
                if ms:
                    frase = m.group('a') or m.group('b')
                    filas.append(('kta', 'p', lib, ci, vn, quien, frase, ms))
    filas = sin_repetir(filas, 6)
    az.shuffle(filas)
    return filas[:tope]


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument('--version', default='vbl')
    p.add_argument('--tapar', type=int, default=4500)
    p.add_argument('--libro', type=int, default=1000)
    p.add_argument('--quien', type=int, default=800)
    p.add_argument('--semilla', type=int, default=20261206)
    args = p.parse_args()

    az = random.Random(args.semilla)
    libros, meta = cargar(args.version)
    # Los versículos que ya usaste a mano no se vuelven a usar: tu pregunta
    # escrita siempre gana.
    a_mano_refs = set()
    if SALIDA_TSV.exists():
        for linea in SALIDA_TSV.read_text(encoding='utf-8').splitlines():
            if linea.startswith('# fin de las escritas a mano'):
                break
            partes = [x.strip() for x in linea.split('|')]
            if len(partes) > 2 and ':' in partes[2]:
                a_mano_refs.add(partes[2])
    por_libro, total = nombres_por_libro(libros)

    tapar = [f for f in familia_tapar(libros, por_libro, az, args.tapar * 2)
             if f'{f[2]} {f[3]}:{f[4]}' not in a_mano_refs][:args.tapar]
    cual = familia_libro(libros, meta, por_libro, total, az, args.libro)
    dichos = familia_quien(libros, por_libro, az, args.quien,
                           quienes_hablan(libros))

    # Tapar va al .tsv que ya existe, respetando lo escrito a mano.
    viejo = SALIDA_TSV.read_text(encoding='utf-8') if SALIDA_TSV.exists() else ''
    a_mano = [l for l in viejo.splitlines()
              if l.strip() and not l.startswith('# automáticas')]
    corte = next((i for i, l in enumerate(a_mano)
                  if l.startswith('# fin de las escritas a mano')), len(a_mano))
    lineas = a_mano[:corte] + ['# fin de las escritas a mano',
                               '# automáticas: las genera tool/preguntas_automaticas.py']
    for g, cat, lib, ci, vn, w, ms, _, _t in tapar:
        lineas.append(f'{g} | {cat} | {lib} {ci}:{vn} | {w} | ' + ' | '.join(ms))
    SALIDA_TSV.write_text('\n'.join(lineas) + '\n', encoding='utf-8')

    # Libro y quién dijo van a su propio .txt.
    out = ['# Preguntas sacadas del texto por tool/preguntas_automaticas.py.',
           '# No editar a mano: se reescribe entero cada vez que corre.',
           '# grupos | cat | formato | cita | pregunta | correcta | malas... | explicación',
           '']
    for g, cat, lib, ci, vn, t, tres in cual:
        nom = meta[lib]['nombre']
        preg = f'¿De qué libro de la Biblia es esto? «{t}»'
        mal = ' | '.join(meta[x]['nombre'] for x in tres)
        out.append(f'{g} | {cat} | o | {lib} {ci} | {preg} | {nom} | {mal} | '
                   f'Está en {nom} {ci}:{vn}.')
    for g, cat, lib, ci, vn, quien, frase, ms in dichos:
        nom = meta[lib]['nombre']
        preg = f'¿Quién dijo esto? «{frase}»'
        out.append(f'{g} | {cat} | q | {lib} {ci} | {preg} | {quien} | '
                   + ' | '.join(ms) + f' | Lo dice {nom} {ci}:{vn}.')
    SALIDA_TXT.write_text('\n'.join(out) + '\n', encoding='utf-8')

    print(f'tapar una palabra : {len(tapar):>5}  -> {SALIDA_TSV.name}')
    print(f'¿de qué libro es? : {len(cual):>5}  -> {SALIDA_TXT.name}')
    print(f'¿quién dijo esto? : {len(dichos):>5}  -> {SALIDA_TXT.name}')
    print(f'                    {len(tapar) + len(cual) + len(dichos):>5}  en total')
    print('\nAhora: python3 tool/generar_preguntas.py')


if __name__ == '__main__':
    main()
