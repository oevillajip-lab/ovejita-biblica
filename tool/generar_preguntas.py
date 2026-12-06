#!/usr/bin/env python3
"""Genera la migración con el banco de preguntas a partir de tool/preguntas/*.txt.

Formato: una pregunta por línea, campos separados por " | ":

  grupos | cat | formato | LIBRO cap[-cap] | pregunta | correcta | mala1 | mala2 | mala3 | explicación

  grupos   letras: k = 7 a 11 años, t = 12 a 17 años, a = adultos ("ta", "kta", "a"...)
           Lo que tenga violencia gráfica, muerte cruel o temas sexuales va solo con "a".
  cat      a = Antiguo Testamento, n = Nuevo Testamento, p = Personajes,
           m = Milagros, l = Libros y datos
  formato  o = opciones, v = verdadero o falso (correcta = V o F, sin malas),
           c = completar el versículo, q = ¿quién lo dijo?
  Las malas pueden ser 1 a 3. La app recibe las opciones mezcladas.

Líneas vacías o que empiezan con # se ignoran.

Versículos para completar (tool/preguntas/versiculos.tsv, separados por " | "):

  grupos | cat | LIBRO cap:vers | palabra | mala1 | mala2 | mala3

  El texto se toma tal cual de la VBL y la palabra se reemplaza por "____",
  así la cita siempre es exacta.

Verificación: para cada pregunta se busca en el texto de la Biblia que trae la
app (VBL) que el capítulo exista y que alguna palabra importante de la
respuesta correcta (o de la explicación, para verdadero/falso) aparezca en
esos capítulos. Lo que no se encuentra se informa para revisarlo a mano.

Uso:  python3 tool/generar_preguntas.py           (escribe la migración)
      python3 tool/generar_preguntas.py --check   (solo verifica)
"""

import glob
import hashlib
import json
import os
import random
import re
import sys
import unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VBL = os.path.join(ROOT, 'app', 'assets', 'biblia', 'vbl')
# El banco se reemplaza entero cada vez, pero Supabase solo aplica las
# migraciones nuevas: si se reescribiera la de siempre, el cambio no llegaría
# nunca a la base que ya la tiene aplicada. Por eso el banco va a su propio
# archivo con fecha, y el viejo queda como estaba. Al cambiar BANCO hay que
# borrar el archivo del banco anterior: cada uno empieza con un
# «delete from trivia_questions», así que de todos modos gana el último.
BANCO = '20261206190000_banco_de_preguntas.sql'
OUT = os.path.join(ROOT, 'supabase', 'migrations', BANCO)

GROUPS = {'k': 'kids_7_11', 't': 'teens_12_17', 'a': 'adults'}
CATS = {'a': 'antiguo', 'n': 'nuevo', 'p': 'personajes', 'm': 'milagros', 'l': 'libros'}
FORMATS = {'o': 'opciones', 'v': 'verdadero_falso', 'c': 'completar', 'q': 'quien_dijo'}

STOP = set('''el la los las un una unos unas de del al y o a en por para con sin que se su sus
lo le les es fue era son muy mas más pero como cuando donde quien quién cual cuál este esta
estos estas ese esa eso todo toda todos todas otro otra dios jesus jesús hijo hijos dijo
hizo tenia tenía habia había porque sobre entre hasta desde nada algo'''.split())


def norm(s):
    s = unicodedata.normalize('NFD', s.lower())
    return ''.join(c for c in s if unicodedata.category(c) != 'Mn')


def words(s):
    return [w for w in re.findall(r'[a-z0-9ñ]+', norm(s)) if len(w) > 3 and w not in STOP]


def load_bible():
    books = {b['id']: b for b in json.load(open(os.path.join(VBL, 'libros.json')))}
    text = {}
    global raw
    raw = {}
    for f in glob.glob(os.path.join(VBL, '*.json')):
        bid = os.path.basename(f)[:-5]
        if bid not in books:
            continue
        d = json.load(open(f))
        text[bid] = [norm(' '.join(v[1] for v in ch)) for ch in d['capitulos']]
        raw[bid] = d['capitulos']
    return books, text


def sql(s):
    return "'" + s.replace("'", "''") + "'"


def sql_array(items):
    return "'{" + ','.join('"' + i.replace('\\', '\\\\').replace('"', '\\"').replace("'", "''") + '"' for i in items) + "}'"


def parse():
    out, errors = [], []
    for path in sorted(glob.glob(os.path.join(ROOT, 'tool', 'preguntas', '*.txt'))):
        for n, line in enumerate(open(path, encoding='utf-8'), 1):
            line = line.strip()
            if not line or line.startswith('#'):
                continue
            f = [x.strip() for x in line.split(' | ')]
            where = f'{os.path.basename(path)}:{n}'
            if len(f) < 7:
                errors.append(f'{where}: faltan campos')
                continue
            groups, cat, fmt, ref, question = f[:5]
            explanation = f[-1]
            answers = f[5:-1]
            if not groups or any(g not in GROUPS for g in groups) or cat not in CATS or fmt not in FORMATS:
                errors.append(f'{where}: grupos/cat/formato inválido')
                continue
            m = re.match(r'^([1-3]?[A-Z]{2,3}) (\d+)(?:-(\d+))?$', ref)
            if not m:
                errors.append(f'{where}: cita inválida {ref}')
                continue
            out.append(dict(where=where, groups=[GROUPS[g] for g in groups], cat=CATS[cat], fmt=FORMATS[fmt],
                            book=m[1], c1=int(m[2]), c2=int(m[3] or m[2]), question=question,
                            answers=answers, explanation=explanation))
    vpath = os.path.join(ROOT, 'tool', 'preguntas', 'versiculos.tsv')
    if os.path.exists(vpath):
        for n, line in enumerate(open(vpath, encoding='utf-8'), 1):
            line = line.strip()
            if not line or line.startswith('#'):
                continue
            f = [x.strip() for x in line.split(' | ')]
            where = f'versiculos.tsv:{n}'
            m = re.match(r'^([1-3]?[A-Z]{2,3}) (\d+):(\d+)$', f[2]) if len(f) >= 5 else None
            if not m or any(g not in GROUPS for g in f[0]) or f[1] not in CATS:
                errors.append(f'{where}: línea inválida')
                continue
            out.append(dict(where=where, groups=[GROUPS[g] for g in f[0]], cat=CATS[f[1]], fmt='completar',
                            book=m[1], c1=int(m[2]), c2=int(m[2]), verse=int(m[3]), question=None,
                            answers=f[3:], explanation=None))
    return out, errors


def fill_verse(q, books):
    """Arma la pregunta de completar con el texto exacto del versículo."""
    chapter = raw[q['book']][q['c1'] - 1]
    verse = next((v[1] for v in chapter if v[0] == q['verse']), None)
    if verse is None:
        raise ValueError('versículo no encontrado')
    word = q['answers'][0]
    m = re.search(r'(?<![\wáéíóúñü])' + re.escape(word) + r'(?![\wáéíóúñü])', verse)
    if not m:
        raise ValueError(f'«{word}» no está en el versículo: {verse}')
    text = verse[:m.start()] + '____' + verse[m.end():]
    ws = text.split()
    i = next(k for k, w in enumerate(ws) if '____' in w)
    lo, hi = max(0, i - 14), min(len(ws), i + 10)
    snippet = ('… ' if lo > 0 else '') + ' '.join(ws[lo:hi]) + (' …' if hi < len(ws) else '')
    q['question'] = f'Completa el versículo: «{snippet}»'
    q['explanation'] = f"{books[q['book']]['nombre']} {q['c1']}:{q['verse']}"


def build(q, books):
    if q['fmt'] == 'verdadero_falso':
        if q['answers'] != ['V'] and q['answers'] != ['F']:
            raise ValueError('verdadero/falso necesita V o F')
        options = ['Verdadero', 'Falso']
        correct = 0 if q['answers'][0] == 'V' else 1
    else:
        if not 2 <= len(q['answers']) <= 4:
            raise ValueError('necesita de 2 a 4 opciones')
        if len(set(map(norm, q['answers']))) != len(q['answers']):
            raise ValueError('opciones repetidas')
        options = list(q['answers'])
        rnd = random.Random(hashlib.md5(q['question'].encode()).hexdigest())
        rnd.shuffle(options)
        correct = options.index(q['answers'][0])
    name = books[q['book']]['nombre']
    ref = f"{name} {q['c1']}" + (f"-{q['c2']}" if q['c2'] != q['c1'] else '')
    return options, correct, ref


def main():
    check_only = '--check' in sys.argv
    books, text = load_bible()
    qs, errors = parse()
    warnings = []
    seen = {}
    rows = []
    for q in qs:
        if q['book'] not in books:
            errors.append(f"{q['where']}: libro {q['book']} no existe")
            continue
        if q['c2'] > books[q['book']]['capitulos'] or q['c1'] < 1 or q['c2'] < q['c1']:
            errors.append(f"{q['where']}: capítulo fuera de rango")
            continue
        if q.get('verse'):
            try:
                fill_verse(q, books)
            except ValueError as e:
                errors.append(f"{q['where']}: {e}")
                continue
        key = norm(q['question'])
        if key in seen:
            errors.append(f"{q['where']}: pregunta repetida (ver {seen[key]})")
            continue
        seen[key] = q['where']
        try:
            options, correct, ref = build(q, books)
        except ValueError as e:
            errors.append(f"{q['where']}: {e}")
            continue
        chapters = ' '.join(text[q['book']][q['c1'] - 1:q['c2']])
        if q.get('verse'):
            rows.append((q, options, correct, ref + ':' + str(q['verse'])))
            continue
        # «¿De qué libro es este versículo?»: ahí la respuesta correcta es el
        # nombre del libro, que nunca va a estar dentro del capítulo. Lo que
        # hay que comprobar es lo otro: que el versículo citado sea de verdad
        # de ese capítulo, que además es una verificación más fuerte.
        cita = re.search(r'[«“](.+?)[»”]', q['question'])
        if cita and norm(q['answers'][0]) == norm(books[q['book']]['nombre']):
            if norm(cita.group(1)) not in norm(chapters):
                warnings.append(
                    f"{q['where']}: el versículo citado no está en {ref}")
            rows.append((q, options, correct, ref))
            continue
        probe = q['explanation'] if q['fmt'] == 'verdadero_falso' else q['answers'][0]
        ws = words(probe)
        if ws and not any(w in chapters or w[:-1] in chapters for w in ws):
            warnings.append(f"{q['where']}: no encontré «{probe}» en {ref}")
        rows.append((q, options, correct, ref))

    by_group = {g: sum(1 for q, *_ in rows if g in q['groups']) for g in GROUPS.values()}
    by_book = {}
    for q, *_ in rows:
        by_book[q['book']] = by_book.get(q['book'], 0) + 1
    missing = [b for b in books if b not in by_book]

    print(f'{len(rows)} preguntas', by_group)
    print(f'libros sin preguntas ({len(missing)}):', ' '.join(missing))
    for e in errors:
        print('ERROR', e)
    for w in warnings:
        print('REVISAR', w)
    if errors:
        sys.exit(1)
    if check_only:
        return

    lines = [
        # El banco se reemplaza entero: eso borra las preguntas viejas y, con
        # ellas, el registro de cuáles vio cada jugador (apunta a preguntas
        # que ya no existen). La guardia de datos exige declararlo.
        '-- permite-borrar: trivia_questions, trivia_seen',
        '-- Banco de preguntas de toda la Biblia (generado por tool/generar_preguntas.py',
        '-- desde tool/preguntas/*.txt; no editar a mano).',
        '-- Reemplaza las preguntas anteriores.',
        '',
        'delete from public.trivia_questions;',
        '',
        'insert into public.trivia_questions (age_groups, category, format, book, question, options, correct_index, reference, explanation) values',
    ]
    vals = []
    for q, options, correct, ref in rows:
        vals.append('(' + ', '.join([
            "'{" + ','.join(q['groups']) + "}'", sql(q['cat']), sql(q['fmt']), sql(q['book']),
            sql(q['question']), sql_array(options), str(correct), sql(ref), sql(q['explanation'])
        ]) + ')')
    lines.append(',\n'.join(vals) + ';')
    open(OUT, 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
    print('escrito', os.path.relpath(OUT, ROOT))


if __name__ == '__main__':
    main()
