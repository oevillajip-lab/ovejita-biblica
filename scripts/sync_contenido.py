"""Sincroniza la carpeta contenido/ con Supabase (lo usa la tarea Contenido).

- contenido/historias.json  -> tabla stories (lo que se borra del JSON se apaga)
- contenido/accesorios/<lugar>/<id>.png -> tabla accessory_catalog, con la
  imagen publicada en el repositorio público de actualizaciones.
- contenido/accesorios.json (opcional) ajusta cada accesorio:
  {"id": "...", "nombre": "...", "zona": 3, "x": 450, "y": 220, "w": 600,
   "activo": true}
  Sin "zona" el accesorio es gratis para todos; con "zona": N es premio de
  esa zona del mapa. "activo": false lo apaga (sirve también para los que
  vienen con el juego).

Escribe el SQL en stdout y copia las imágenes a la carpeta que se le pase.
"""
import hashlib
import json
import os
import re
import sys

from PIL import Image

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CONT = os.path.join(RAIZ, 'contenido')
PUB_DIR = sys.argv[1]  # carpeta "accesorios" del repositorio público
URL = 'https://raw.githubusercontent.com/oevillajip-lab/ovejita-actualizaciones/main/accesorios'
LUGARES = ['cabeza', 'ojos', 'cuello', 'cuerpo', 'espalda', 'mano']
POS = {  # posición y ancho por defecto en el lienzo de la ovejita (900x1260)
    'cabeza': (455, 215, 640), 'ojos': (450, 440, 520), 'cuello': (455, 760, 440),
    'cuerpo': (460, 855, 580), 'espalda': (462, 800, 720), 'mano': (830, 900, 230),
}


def q(s):
    return "'" + str(s).replace("'", "''") + "'"


def slug(s):
    s = s.lower()
    for a, b in zip('áéíóúñü', 'aeiounu'):
        s = s.replace(a, b)
    return re.sub(r'[^a-z0-9]+', '-', s).strip('-')[:60]


out = ['begin;']

# ---- Historias
hist_path = os.path.join(CONT, 'historias.json')
if os.path.exists(hist_path):
    hist = json.load(open(hist_path, encoding='utf-8'))
    ids = []
    for i, h in enumerate(hist):
        hid = h.get('id') or slug(h['zona'] + '-' + h['titulo'])
        ids.append(hid)
        momentos = json.dumps(h['momentos'], ensure_ascii=False)
        out.append(
            'insert into public.stories (id, zona, titulo, fondo, momentos, enabled, sort, updated_at) values '
            f"({q(hid)}, {q(h['zona'])}, {q(h['titulo'])}, {q(h['fondo'])}, {q(momentos)}::jsonb, true, {i}, now()) "
            'on conflict (id) do update set zona = excluded.zona, titulo = excluded.titulo, fondo = excluded.fondo, '
            'momentos = excluded.momentos, enabled = true, sort = excluded.sort, updated_at = now();')
    lista = ', '.join(q(x) for x in ids) or "''"
    out.append(f'update public.stories set enabled = false where id not in ({lista});')

# ---- Accesorios
man_path = os.path.join(CONT, 'accesorios.json')
manifest = {m['id']: m for m in json.load(open(man_path, encoding='utf-8'))} if os.path.exists(man_path) else {}
vistos = []
reglas = []  # (id, zona o None, activo)
def archivos(lugar):
    """(ruta, zona): lugar/ = libre; lugar/bloqueados/zona-3/ = se gana al
    completar la zona 3; lugar/bloqueados/ (sin zona) = se gana al terminar
    el mapa o de sorpresa al completar cualquier zona."""
    base = os.path.join(CONT, 'accesorios', lugar)
    if not os.path.isdir(base):
        return
    for raiz, _, files in os.walk(base):
        partes = [p.lower() for p in os.path.relpath(raiz, base).split(os.sep) if p != '.']
        zona = None
        if partes and partes[0] == 'bloqueados':
            zona = 11
            if len(partes) > 1 and re.match(r'zona-?(\d+)$', partes[1]):
                zona = int(re.match(r'zona-?(\d+)$', partes[1]).group(1))
        for f in sorted(files):
            if f.lower().endswith('.png'):
                yield os.path.join(raiz, f), zona


for lugar in LUGARES:
    for ruta, zona_carpeta in archivos(lugar):
        f = os.path.basename(ruta)
        aid = slug(os.path.splitext(f)[0])
        m = manifest.get(aid, {})
        if zona_carpeta and 'zona' not in m:
            m = {**m, 'zona': zona_carpeta}
        im = Image.open(ruta).convert('RGBA')
        caja = im.split()[3].point(lambda v: 255 if v > 20 else 0).getbbox()
        if caja:
            im = im.crop(caja)
        im.thumbnail((700, 700), Image.LANCZOS)
        os.makedirs(os.path.join(PUB_DIR, lugar), exist_ok=True)
        destino = os.path.join(PUB_DIR, lugar, aid + '.png')
        im.save(destino, optimize=True)
        version = hashlib.sha1(open(destino, 'rb').read()).hexdigest()[:8]
        x, y, w = POS[lugar]
        x, y, w = m.get('x', x), m.get('y', y), m.get('w', w)
        nombre = m.get('nombre') or aid.replace('-', ' ').capitalize()
        activo = m.get('activo', True)
        zona = m.get('zona')
        vistos.append(aid)
        reglas.append((aid, zona, activo))
        out.append(
            'insert into public.accessory_catalog (id, nombre, lugar, imagen, ancho, alto, x, y, w, zona, enabled, sort, origen, updated_at) values '
            f"({q(aid)}, {q(nombre[:40])}, {q(lugar)}, {q(f'{URL}/{lugar}/{aid}.png?v={version}')}, {im.width}, {im.height}, "
            f"{x}, {y}, {w}, {int(zona or 0)}, {str(bool(activo)).lower()}, 1000, 'contenido', now()) "
            'on conflict (id) do update set nombre = excluded.nombre, lugar = excluded.lugar, imagen = excluded.imagen, '
            'ancho = excluded.ancho, alto = excluded.alto, x = excluded.x, y = excluded.y, w = excluded.w, '
            "zona = excluded.zona, enabled = excluded.enabled, origen = 'contenido', updated_at = now();")

# Los que vinieron de la carpeta y ya no están: se apagan.
lista = ', '.join(q(x) for x in vistos) or "''"
out.append(f"update public.accessory_catalog set enabled = false where origen = 'contenido' and id not in ({lista});")
# Ajustes del manifiesto para los que vienen con el juego (por ejemplo apagarlos).
for aid, m in manifest.items():
    if aid in vistos:
        continue
    if 'activo' in m:
        out.append(f"update public.accessory_catalog set enabled = {str(bool(m['activo'])).lower()} where id = {q(aid)};")
        reglas.append((aid, m.get('zona'), m['activo']))

# Premios: gratis (sin zona) o de una zona; los apagados salen de las listas.
for aid, zona, activo in reglas:
    out.append(f"""
update public.app_config c set value = jsonb_set(jsonb_set(c.value, '{{free}}',
  coalesce((select jsonb_agg(x) from jsonb_array_elements(c.value -> 'free') x where x #>> '{{}}' <> {q(aid)}), '[]'::jsonb)),
  '{{zones}}', coalesce((select jsonb_agg(coalesce((select jsonb_agg(x order by xi) from jsonb_array_elements(z) with ordinality t(x, xi)
    where x #>> '{{}}' <> {q(aid)}), '[]'::jsonb) order by zi) from jsonb_array_elements(c.value -> 'zones') with ordinality s(z, zi)), '[]'::jsonb))
where c.key = 'accessories';""")
    if not activo:
        continue
    if zona:
        out.append(f"""update public.app_config c set value = jsonb_set(c.value, array['zones', '{int(zona) - 1}'],
  (c.value #> array['zones', '{int(zona) - 1}']) || to_jsonb({q(aid)}::text)) where c.key = 'accessories'
  and jsonb_array_length(c.value -> 'zones') >= {int(zona)};""")
    else:
        out.append(f"""update public.app_config c set value = jsonb_set(c.value, '{{free}}',
  (c.value -> 'free') || to_jsonb({q(aid)}::text)) where c.key = 'accessories';""")

out.append('commit;')
print('\n'.join(out))
