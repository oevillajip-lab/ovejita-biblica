"""Arma la carpeta app/assets/fabrica/ con todo lo básico del contenido
(grupo 'base' de la tabla recursos) y los mapas de todos los mundos (grupos
'zona-N') y los juegos HTML (grupos 'juego-…') tal como están publicados ahora: los mismos bytes y el mismo hash
que bajaría el teléfono. Se corre al compilar el APK.

Así el juego instalado ya trae todo lo básico: no lo descarga. Si después el
servidor cambia un archivo, su hash deja de coincidir y el teléfono baja solo
ese. Las versiones de la Biblia y los accesorios no vienen: se bajan al
elegirlos o ganarlos. Los mapas y los juegos HTML sí, para que la Aventura y
los juegos nunca queden cargando con señal mala ni sin internet.

Uso: DB_URL=... python3 scripts/fabrica.py
Si mientras tanto la tarea Contenido está subiendo (los archivos nuevos ya
están pero la lista todavía tiene el hash viejo), espera y vuelve a leer la
lista. Si después de varios intentos sigue sin coincidir, falla: no se compila
un APK con la fábrica incompleta."""
import hashlib
import json
import os
import pathlib
import subprocess
import sys
import time
import urllib.request

raiz = pathlib.Path(__file__).resolve().parent.parent
salida = raiz / 'app' / 'assets' / 'fabrica'

db = os.environ.get('DB_URL')
if not db:
    sys.exit('Falta DB_URL (secreto SUPABASE_DB_URL) para leer la lista publicada.')

INTENTOS = 8
ESPERA = 30  # segundos entre intentos


def leer_lista():
    return json.loads(subprocess.run(
        ['psql', db, '-qtAX', '-c',
         "select coalesce(json_agg(json_build_object('clave', clave, 'url', url, "
         "'hash', hash, 'bytes', bytes, 'grupo', grupo, 'orden', orden) "
         "order by clave), '[]') from public.recursos where grupo = 'base' or grupo like 'zona-%' or grupo like 'juego-%'"],
        check=True, capture_output=True, text=True).stdout)


def nombre_local(f):
    """Igual que Recurso.nombreLocal en la app: hash + extensión publicada."""
    ruta = f['url'].split('?', 1)[0]
    archivo = ruta.rsplit('/', 1)[-1]
    return f['hash'] + (archivo[archivo.rfind('.'):] if '.' in archivo else '')


def bajar(url):
    # Cloudflare rechaza el agente por defecto de Python (403): va con nombre.
    pedido = urllib.request.Request(url, headers={'User-Agent': 'ovi-fabrica/1.0'})
    with urllib.request.urlopen(pedido, timeout=60) as r:
        return r.read()


salida.mkdir(parents=True, exist_ok=True)
for intento in range(1, INTENTOS + 1):
    filas = leer_lista()
    for viejo in salida.iterdir():
        if viejo.name not in ('.gitignore', 'manifiesto.json'):
            viejo.unlink()
    total = 0
    distinto = None
    for f in filas:
        # Mientras Contenido publica, un archivo puede cambiar a medio bajar o
        # el servidor tardar en responder: las dos cosas se esperan y se
        # vuelve a empezar (con la lista nueva), hasta INTENTOS veces.
        try:
            datos = bajar(f['url'])
        except (TimeoutError, OSError) as fallo:
            distinto = f"{f['clave']} (no respondió: {fallo})"
            break
        if hashlib.sha1(datos).hexdigest() != f['hash']:
            distinto = f['clave']
            break
        (salida / nombre_local(f)).write_bytes(datos)
        total += len(datos)
    if distinto is None:
        break
    if intento == INTENTOS:
        sys.exit(f'No se pudo bajar bien el contenido publicado: {distinto}')
    print(f'{distinto}: el contenido se está subiendo; reintento en {ESPERA} s ({intento}/{INTENTOS})')
    time.sleep(ESPERA)

(salida / 'manifiesto.json').write_text(json.dumps(filas, ensure_ascii=False), encoding='utf-8')
print(f'Fábrica: {len(filas)} archivos, {total // 1024} KB')
