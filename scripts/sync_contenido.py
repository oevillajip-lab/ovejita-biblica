"""Sincroniza la carpeta contenido/ con Supabase (lo usa la tarea Contenido).

- contenido/historias.json  -> tabla stories (lo que se borra del JSON se apaga)
- contenido/accesorios/<lugar>/<id>.png -> tabla accessory_catalog, con la
  imagen publicada en Cloudflare R2. La carpeta
  decide el premio: <lugar>/ libre, <lugar>/bloqueados/zona-N/ se gana al
  completar la zona N, <lugar>/bloqueados/ se gana al terminar el mapa.
- contenido/accesorios.json ajusta nombre y posición de cada accesorio
  ({"id", "nombre", "x", "y", "w"} y "activo": false para apagarlo sin
  borrarlo). Se reescribe solo: entra cada imagen nueva con sus valores y
  sale cada imagen borrada.
- Borrar la imagen de un accesorio lo borra de todo: del catálogo, de los
  inventarios de los jugadores, de las ovejitas que lo tenían puesto, de los
  premios, de su texto en el álbum (fichas.json) y del bucket.
- Borrar la imagen de un personaje (recursos/assets/personajes/<id>.png) lo
  saca de personajes.json y de su texto en el álbum.

- contenido/recursos/<ruta> -> tabla recursos: imágenes y archivos de armado
  del juego (personajes, ovejitas, escenas, mapas, juegos). La ruta dentro de
  recursos/ es la clave que usa el juego (recursos/assets/personajes/x.png ->
  'assets/personajes/x.png'). Las imágenes PNG/JPG se publican convertidas
  a WebP (unas 5 veces más livianas, misma imagen) con la misma clave, así
  el juego las baja rápido sin cambiar ningún nombre; lo demás va tal cual.
  Lo que se borra de la carpeta se borra de la tabla y del bucket.

Escribe el SQL en stdout, deja en la carpeta que se le pase exactamente los
archivos que hay que publicar y actualiza contenido/accesorios.json.
"""
import hashlib
import io
import json
import os
import re
import sys

from PIL import Image

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CONT = os.path.join(RAIZ, 'contenido')
# Cuántas zonas tiene el mapa (la última es la de «terminar el mapa»).
with open(os.path.join(CONT, 'recursos', 'assets', 'mapa', 'mapa.json'), encoding='utf-8') as _f:
    ZONAS_DEL_MAPA = len(json.load(_f)['zonas'])
# Carpeta donde se preparan los archivos para Cloudflare R2 (vacía en cada
# corrida): <dir>/accesorios/... y <dir>/recursos/... La tarea Contenido la
# sube al bucket y borra del bucket lo que ya no está.
SUBIR = sys.argv[1]
R2 = 'https://pub-3199a90d279e4e33b0831beb1e2cdccc.r2.dev'
PUB_DIR = os.path.join(SUBIR, 'accesorios')
URL = R2 + '/accesorios'
REC_DIR = os.path.join(SUBIR, 'recursos')
os.makedirs(PUB_DIR, exist_ok=True)
os.makedirs(REC_DIR, exist_ok=True)
LUGARES = ['cabeza', 'ojos', 'cuello', 'cuerpo', 'espalda', 'mano']
POS = {  # posición y ancho por defecto en el lienzo de la ovejita (900x1260)
    'cabeza': (455, 165, 640), 'ojos': (450, 414, 520), 'cuello': (455, 720, 330),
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
nuevo_manifest = []
def archivos(lugar):
    """(ruta, zona): lugar/ = libre; lugar/bloqueados/zona-3/ = se gana al
    completar la zona 3; lugar/bloqueados/ (sin zona) = se gana al terminar
    el mapa o de sorpresa al completar cualquier zona."""
    base = os.path.join(CONT, 'accesorios', lugar)
    if not os.path.isdir(base):
        return
    for raiz, dirs, files in os.walk(base):
        # Orden fijo: el manifiesto sale igual en cualquier máquina.
        dirs.sort()
        partes = [p.lower() for p in os.path.relpath(raiz, base).split(os.sep) if p != '.']
        zona = None
        if partes and partes[0] == 'bloqueados':
            # Sin zona: se gana al terminar el mapa (la última zona).
            zona = ZONAS_DEL_MAPA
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
        zona = zona_carpeta
        vistos.append(aid)
        fila = {'id': aid, 'nombre': nombre, 'x': x, 'y': y, 'w': w}
        if not activo:
            fila['activo'] = False
        nuevo_manifest.append(fila)
        out.append(
            'insert into public.accessory_catalog (id, nombre, lugar, imagen, ancho, alto, x, y, w, zona, enabled, sort, origen, updated_at) values '
            f"({q(aid)}, {q(nombre[:40])}, {q(lugar)}, {q(f'{URL}/{lugar}/{aid}.png?v={version}')}, {im.width}, {im.height}, "
            f"{x}, {y}, {w}, {int(zona or 0)}, {str(bool(activo)).lower()}, 1000, 'contenido', now()) "
            'on conflict (id) do update set nombre = excluded.nombre, lugar = excluded.lugar, imagen = excluded.imagen, '
            'ancho = excluded.ancho, alto = excluded.alto, x = excluded.x, y = excluded.y, w = excluded.w, '
            "zona = excluded.zona, enabled = excluded.enabled, origen = 'contenido', updated_at = now();")

# Los que vinieron de la carpeta y ya no están: se borran de todo (catálogo,
# inventarios y ovejitas que lo tenían puesto).
lista = ', '.join(q(x) for x in vistos) or "''"
out.append(f"""
create temp table _accesorios_borrados on commit drop as
  select id from public.accessory_catalog where origen = 'contenido' and id not in ({lista});
update public.mascots m set equipped_accessories = (
    select coalesce(jsonb_object_agg(e.key, e.value), '{{}}'::jsonb)
    from jsonb_each_text(m.equipped_accessories) e
    where e.value not in (select id from _accesorios_borrados))
  where exists (select 1 from jsonb_each_text(m.equipped_accessories) e
                where e.value in (select id from _accesorios_borrados));
delete from public.accessory_inventory where accessory_id in (select id from _accesorios_borrados);
delete from public.accessory_catalog where id in (select id from _accesorios_borrados);""")
# El manifiesto queda con una fila por imagen, sin restos de las borradas.
with open(man_path, 'w', encoding='utf-8') as fh:
    fh.write('[\n' + ',\n'.join(' ' + json.dumps(m, ensure_ascii=False) for m in nuevo_manifest) + '\n]\n')

# Premios: las listas se arman de nuevo con lo que está encendido en el
# catálogo (zona 0 = libre, zona N = se gana al completar la zona N). Así lo
# que se borra o se apaga sale solo de las listas.
out.append("""
update public.app_config c set value = jsonb_set(jsonb_set(c.value, '{free}',
  (select coalesce(jsonb_agg(a.id order by a.sort, a.id), '[]'::jsonb)
     from public.accessory_catalog a where a.enabled and a.zona = 0)),
  '{zones}', (select coalesce(jsonb_agg(
      (select coalesce(jsonb_agg(a.id order by a.sort, a.id), '[]'::jsonb)
         from public.accessory_catalog a where a.enabled and a.zona = n) order by n), '[]'::jsonb)
     from generate_series(1, jsonb_array_length(c.value -> 'zones')) n))
where c.key = 'accessories';""")

# ---- Textos del álbum y lista de personajes sin restos de lo borrado
# (se ordenan antes de publicar los recursos, así sale la versión limpia).
def reescribir_json(ruta, datos):
    with open(ruta, 'w', encoding='utf-8') as fh:
        fh.write(json.dumps(datos, ensure_ascii=False, indent=1) + '\n')


pers_dir = os.path.join(CONT, 'recursos', 'assets', 'personajes')
pers_json = os.path.join(pers_dir, 'personajes.json')
con_imagen = {os.path.splitext(f)[0] for f in os.listdir(pers_dir)
              if f.lower().endswith('.png')} if os.path.isdir(pers_dir) else set()
if os.path.exists(pers_json):
    pj = json.load(open(pers_json, encoding='utf-8'))
    quedan = [x for x in pj.get('personajes', []) if x.get('id') in con_imagen]
    if len(quedan) != len(pj.get('personajes', [])):
        pj['personajes'] = quedan
        reescribir_json(pers_json, pj)

fichas_json = os.path.join(CONT, 'recursos', 'assets', 'album', 'fichas.json')
if os.path.exists(fichas_json):
    fj = json.load(open(fichas_json, encoding='utf-8'))
    antes = (len(fj.get('accesorios', {})), len(fj.get('personajes', {})))
    fj['accesorios'] = {k: v for k, v in fj.get('accesorios', {}).items() if k in vistos}
    fj['personajes'] = {k: v for k, v in fj.get('personajes', {}).items() if k in con_imagen}
    if (len(fj['accesorios']), len(fj['personajes'])) != antes:
        reescribir_json(fichas_json, fj)


# ---- Recursos
def grupo_de(clave):
    """Los mapas de cada zona se bajan al desbloquearla (la 1 ya viene).
    Cada versión de la Biblia, solo si el jugador la elige."""
    b = re.match(r'assets/biblia/([a-z0-9_]+)/', clave)
    if b:
        return f'biblia-{b.group(1)}'
    m = re.match(r'assets/mapa/zonas/(\d+)-', clave)
    if m and int(m.group(1)) > 1:
        return f'zona-{int(m.group(1))}'
    return 'base'


def orden_de(clave):
    """Qué se baja primero: armados, la ovejita, el mapa y después el resto."""
    if clave.endswith('.json'):
        return 0
    for prefijo, n in (('assets/characters/', 10), ('assets/mapa/', 20),
                       ('assets/escenas/', 30), ('assets/personajes/', 40)):
        if clave.startswith(prefijo):
            return n
    return 100


def para_publicar(clave, datos):
    """(bytes, sufijo) que se publican: PNG y JPG van como WebP si así
    pesan menos (el juego reconoce el formato por el contenido, no por el
    nombre); el resto tal cual."""
    ext = clave.rsplit('.', 1)[-1].lower()
    if ext not in ('png', 'jpg', 'jpeg'):
        return datos, ''
    im = Image.open(io.BytesIO(datos))
    buf = io.BytesIO()
    if ext == 'png':
        im.save(buf, 'WEBP', quality=95, alpha_quality=100, method=4)
    else:
        im.convert('RGB').save(buf, 'WEBP', quality=85, method=4)
    webp = buf.getvalue()
    return (webp, '.webp') if len(webp) < len(datos) else (datos, '')


rec_base = os.path.join(CONT, 'recursos')
claves = []
for raiz, dirs, files in os.walk(rec_base):
    dirs.sort()
    for f in sorted(files):
        if f.startswith('.') or f.lower().endswith('.md'):
            continue
        origen = os.path.join(raiz, f)
        clave = os.path.relpath(origen, rec_base).replace(os.sep, '/')
        datos, sufijo = para_publicar(clave, open(origen, 'rb').read())
        h = hashlib.sha1(datos).hexdigest()
        publicado = clave + sufijo
        destino = os.path.join(REC_DIR, publicado)
        os.makedirs(os.path.dirname(destino), exist_ok=True)
        with open(destino, 'wb') as fh:
            fh.write(datos)
        claves.append(clave)
        out.append(
            'insert into public.recursos (clave, url, hash, bytes, grupo, orden, updated_at) values '
            f"({q(clave)}, {q(f'{R2}/recursos/{publicado}?v={h[:12]}')}, {q(h)}, {len(datos)}, "
            f"{q(grupo_de(clave))}, {orden_de(clave)}, now()) "
            'on conflict (clave) do update set url = excluded.url, hash = excluded.hash, bytes = excluded.bytes, '
            'grupo = excluded.grupo, orden = excluded.orden, updated_at = now() '
            'where public.recursos.hash is distinct from excluded.hash '
            'or public.recursos.grupo is distinct from excluded.grupo '
            'or public.recursos.orden is distinct from excluded.orden;')
lista = ', '.join(q(x) for x in claves) or "''"
out.append(f'delete from public.recursos where clave not in ({lista});')
out.append('commit;')
print('\n'.join(out))
