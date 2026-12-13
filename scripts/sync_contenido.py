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

from valores import leer_config, rellenar, tiene

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CONT = os.path.join(RAIZ, 'contenido')
# Cuántas zonas tiene el mapa (la última es la de «terminar el mapa»).
with open(os.path.join(CONT, 'recursos', 'assets', 'mapa', 'mapa.json'), encoding='utf-8') as _f:
    _ZONAS = json.load(_f)['zonas']
ZONAS_DEL_MAPA = len(_ZONAS)
# Cada mundo de la Aventura es un paquete (grupo 'zona-N', N = su lugar en
# mapa.json): su mapa y sus personajes. Los 2 primeros vienen siempre (van en
# 'base' y en el APK); los demás se bajan de a uno, siempre el que se juega y
# el siguiente (app_config trivia_offline.mundos_adelante).
MUNDOS_QUE_VIENEN = 2
_NUMERO_DE_ZONA = {z['id']: i + 1 for i, z in enumerate(_ZONAS)}
_MUNDO_DE = {}
for _i, _z in enumerate(_ZONAS):
    for _k in ('imagen', 'fondo'):
        if _z.get(_k):
            _MUNDO_DE[_z[_k]] = _i + 1
with open(os.path.join(CONT, 'recursos', 'assets', 'personajes', 'personajes.json'), encoding='utf-8') as _f:
    for _p in json.load(_f)['personajes']:
        if _p.get('zona') in _NUMERO_DE_ZONA:
            _MUNDO_DE[f"assets/personajes/{_p['id']}.png"] = _NUMERO_DE_ZONA[_p['zona']]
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
# Las secciones del armario (y su posición por defecto en el lienzo) vienen
# de secciones.json: una carpeta nueva en contenido/accesorios/ con el id de
# una sección nueva es una sección más, sin compilar.
with open(os.path.join(CONT, 'recursos', 'assets', 'accesorios', 'secciones.json'), encoding='utf-8') as _f:
    SECCIONES = json.load(_f)['secciones']
LUGARES = [x['id'] for x in SECCIONES]
POS = {x['id']: (x.get('x', 450), x.get('y', 600), x.get('w', 400)) for x in SECCIONES}
# Datos del manifiesto que van en columnas propias (el resto va a «datos»).
COLUMNAS = {'id', 'nombre', 'x', 'y', 'w', 'activo'}
# Carpetas de premio especial: no se ganan por zonas (tienda, eventos).
ESPECIALES = {'tienda', 'especiales', 'eventos'}
ZONA_ESPECIAL = 99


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
        if partes and partes[0] in ESPECIALES:
            zona = ZONA_ESPECIAL
        elif partes and partes[0] == 'bloqueados':
            # Sin zona: se gana al terminar el mapa (la última zona).
            zona = ZONAS_DEL_MAPA
            if len(partes) > 1 and re.match(r'zona-?(\d+)$', partes[1]):
                zona = int(re.match(r'zona-?(\d+)$', partes[1]).group(1))
        for f in sorted(files):
            # <id>--sola.png, <id>--espalda.png, <id>--<pieza>.png: imágenes
            # extra del accesorio <id> (se leen junto con él).
            if f.lower().endswith('.png') and '--' not in f:
                yield os.path.join(raiz, f), zona


def publicar(ruta, lugar, nombre):
    """Publica una imagen recortada y devuelve (url, ancho, alto)."""
    im = Image.open(ruta).convert('RGBA')
    caja = im.split()[3].point(lambda v: 255 if v > 20 else 0).getbbox()
    if caja:
        im = im.crop(caja)
    im.thumbnail((700, 700), Image.LANCZOS)
    os.makedirs(os.path.join(PUB_DIR, lugar), exist_ok=True)
    destino = os.path.join(PUB_DIR, lugar, nombre + '.png')
    im.save(destino, optimize=True)
    version = hashlib.sha1(open(destino, 'rb').read()).hexdigest()[:8]
    return f'{URL}/{lugar}/{nombre}.png?v={version}', im.width, im.height


def extras(ruta, lugar, aid):
    """Imágenes extra junto a la del accesorio: sola, espalda y piezas."""
    carpeta, base = os.path.dirname(ruta), os.path.splitext(os.path.basename(ruta))[0]
    datos = {}
    for f in sorted(os.listdir(carpeta)):
        if not (f.lower().endswith('.png') and f.startswith(base + '--')):
            continue
        sufijo = slug(os.path.splitext(f)[0][len(base) + 2:])
        url, _, _ = publicar(os.path.join(carpeta, f), lugar, f'{aid}--{sufijo}')
        if sufijo in ('sola', 'espalda'):
            datos[sufijo] = url
        elif sufijo.startswith('espalda-'):
            datos.setdefault('piezas_espalda', {})[sufijo[8:]] = url
        else:
            datos.setdefault('piezas', {})[sufijo] = url
    return datos


for lugar in LUGARES:
    for ruta, zona_carpeta in archivos(lugar):
        f = os.path.basename(ruta)
        aid = slug(os.path.splitext(f)[0])
        m = manifest.get(aid, {})
        imagen, ancho, alto = publicar(ruta, lugar, aid)
        x, y, w = POS[lugar]
        x, y, w = m.get('x', x), m.get('y', y), m.get('w', w)
        nombre = m.get('nombre') or aid.replace('-', ' ').capitalize()
        activo = m.get('activo', True)
        zona = zona_carpeta
        vistos.append(aid)
        fila = {'id': aid, 'nombre': nombre, 'x': x, 'y': y, 'w': w}
        if not activo:
            fila['activo'] = False
        # Lo demás del manifiesto (texto, precio, agarre, lugares del
        # estante...) se conserva y va a «datos», con las imágenes extra.
        propio = {k: v for k, v in m.items() if k not in COLUMNAS}
        fila.update(propio)
        nuevo_manifest.append(fila)
        datos = dict(propio)
        datos.update(extras(ruta, lugar, aid))
        sort = int(m.get('orden', 1000))
        out.append(
            'insert into public.accessory_catalog (id, nombre, lugar, imagen, ancho, alto, x, y, w, zona, enabled, sort, origen, datos, updated_at) values '
            f"({q(aid)}, {q(nombre[:40])}, {q(lugar)}, {q(imagen)}, {ancho}, {alto}, "
            f"{x}, {y}, {w}, {int(zona or 0)}, {str(bool(activo)).lower()}, {sort}, 'contenido', "
            f"{q(json.dumps(datos, ensure_ascii=False))}::jsonb, now()) "
            'on conflict (id) do update set nombre = excluded.nombre, lugar = excluded.lugar, imagen = excluded.imagen, '
            'ancho = excluded.ancho, alto = excluded.alto, x = excluded.x, y = excluded.y, w = excluded.w, '
            "zona = excluded.zona, enabled = excluded.enabled, sort = excluded.sort, datos = excluded.datos, "
            "origen = 'contenido', updated_at = now();")
        # Precio: se vende en la tienda; sin precio, sale de la tienda.
        precio = m.get('precio')
        if isinstance(precio, int) and precio > 0 and activo:
            out.append(f'insert into public.tienda (accesorio, precio, activo, orden) values ({q(aid)}, {precio}, true, {sort}) '
                       'on conflict (accesorio) do update set precio = excluded.precio, activo = true, orden = excluded.orden;')
        else:
            out.append(f'update public.tienda set activo = false where accesorio = {q(aid)};')

# Lo puesto que quedó fuera de su sección (un objeto que pasó, por ejemplo,
# de la mano al estante) se saca: cada cosa va con la clave de su sección y
# los tesoros con «tesoro:N».
out.append("""
update public.mascots m set equipped_accessories = (
    select coalesce(jsonb_object_agg(e.key, e.value), '{}'::jsonb)
    from jsonb_each_text(m.equipped_accessories) e
    join public.accessory_catalog c on c.id = e.value
    where case when c.lugar = 'tesoro' then e.key ~ '^tesoro:([0-9]{1,2}|[a-z0-9-]+:[0-9]{1,2})$' else e.key = c.lugar end)
  where exists (select 1 from jsonb_each_text(m.equipped_accessories) e
                left join public.accessory_catalog c on c.id = e.value
                where c.id is null or case when c.lugar = 'tesoro' then e.key !~ '^tesoro:([0-9]{1,2}|[a-z0-9-]+:[0-9]{1,2})$'
                                           else e.key <> c.lugar end);""")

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

# Juegos HTML: lo que el teléfono baja para cada uno (games.config.web.usa)
# sale de su usa.json, que arma armar.py con todos los dibujos que usa. Así
# un dibujo nuevo en un juego nunca queda sin bajar.
web_dir = os.path.join(CONT, 'recursos', 'assets', 'juegos_web')
if os.path.isdir(web_dir):
    for juego in sorted(os.listdir(web_dir)):
        usa_json = os.path.join(web_dir, juego, 'usa.json')
        if not os.path.exists(usa_json):
            continue
        usa = json.load(open(usa_json, encoding='utf-8'))
        if not isinstance(usa, list) or not all(isinstance(x, str) for x in usa):
            sys.exit(f'{usa_json}: tiene que ser una lista de archivos')
        faltan = [x for x in usa if not os.path.exists(os.path.join(CONT, 'recursos', x))
                  and not x.startswith('assets/juegos_web/')]
        if faltan:
            sys.exit(f'{usa_json}: no existen {faltan[:5]}')
        out.append("update public.games set config = jsonb_set(config, '{web,usa}', $usa$"
                   + json.dumps(usa, ensure_ascii=False)
                   + "$usa$::jsonb) where id = '" + juego.replace("'", "") + "' and config ? 'web';")

# Logros: la lista (nombre, qué cuenta, meta, premio) la usa el servidor para
# darlos y pagarlos, así que va a app_config 'logros' tal cual.
logros_json = os.path.join(CONT, 'recursos', 'assets', 'logros', 'logros.json')
if os.path.exists(logros_json):
    with open(logros_json, encoding='utf-8') as fh:
        logros = json.load(fh)
    logros.pop('_ayuda', None)
    ids = [l['id'] for l in logros.get('logros', [])]
    if len(ids) != len(set(ids)):
        sys.exit('logros.json: hay ids repetidos')
    out.append("insert into public.app_config (key, value) values ('logros', $logros$"
               + json.dumps(logros, ensure_ascii=False)
               + "$logros$::jsonb) on conflict (key) do update set value = excluded.value;")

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
    """Cada mundo de la Aventura (su mapa y sus personajes) se baja en su
    paquete 'zona-N'; los 2 primeros van en 'base'. Cada versión de la
    Biblia, solo si el jugador la elige. Cada juego web en su paquete (y en
    el APK)."""
    b = re.match(r'assets/biblia/([a-z0-9_]+)/', clave)
    if b:
        return f'biblia-{b.group(1)}'
    j = re.match(r'assets/juegos_web/([a-z0-9_]+)/', clave)
    if j:
        return f'juego-{j.group(1)}'
    mundo = _MUNDO_DE.get(clave)
    if mundo and mundo > MUNDOS_QUE_VIENEN:
        return f'zona-{mundo}'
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


CONFIG = None


def para_publicar(clave, datos):
    """(bytes, sufijo) que se publican: PNG y JPG van como WebP si así
    pesan menos (el juego reconoce el formato por el contenido, no por el
    nombre); los JSON con {{valores}} salen con los números del servidor
    (scripts/valores.py); el resto tal cual."""
    global CONFIG
    ext = clave.rsplit('.', 1)[-1].lower()
    if ext == 'json':
        texto = datos.decode('utf-8')
        if tiene(texto):
            if CONFIG is None:
                CONFIG = leer_config()
                if CONFIG is None:
                    sys.exit(f'{clave} usa {{{{valores}}}} y no hay DB_URL para leerlos')
            return rellenar(texto, CONFIG, clave).encode('utf-8'), ''
        return datos, ''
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
