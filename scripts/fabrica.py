"""Arma la carpeta app/assets/fabrica/ con todo lo básico del contenido
(grupo 'base' de la tabla recursos) tal como está publicado ahora: los mismos
bytes y el mismo hash que bajaría el teléfono. Se corre al compilar el APK.

Así el juego instalado ya trae todo lo básico: no lo descarga. Si después el
servidor cambia un archivo, su hash deja de coincidir y el teléfono baja solo
ese. Lo bloqueado (zonas, versiones de la Biblia, accesorios) no viene: se
baja al desbloquearlo.

Uso: DB_URL=... python3 scripts/fabrica.py
Si un archivo no se puede bajar o su hash no coincide, falla: no se compila
un APK con la fábrica incompleta."""
import hashlib
import json
import os
import pathlib
import subprocess
import sys
import urllib.request

raiz = pathlib.Path(__file__).resolve().parent.parent
salida = raiz / 'app' / 'assets' / 'fabrica'

db = os.environ.get('DB_URL')
if not db:
    sys.exit('Falta DB_URL (secreto SUPABASE_DB_URL) para leer la lista publicada.')

filas = json.loads(subprocess.run(
    ['psql', db, '-qtAX', '-c',
     "select coalesce(json_agg(json_build_object('clave', clave, 'url', url, "
     "'hash', hash, 'bytes', bytes, 'grupo', grupo, 'orden', orden) "
     "order by clave), '[]') from public.recursos where grupo = 'base'"],
    check=True, capture_output=True, text=True).stdout)


def nombre_local(f):
    """Igual que Recurso.nombreLocal en la app: hash + extensión publicada."""
    ruta = f['url'].split('?', 1)[0]
    archivo = ruta.rsplit('/', 1)[-1]
    return f['hash'] + (archivo[archivo.rfind('.'):] if '.' in archivo else '')


salida.mkdir(parents=True, exist_ok=True)
for viejo in salida.iterdir():
    if viejo.name not in ('.gitignore', 'manifiesto.json'):
        viejo.unlink()

total = 0
for f in filas:
    # Cloudflare rechaza el agente por defecto de Python (403): va con nombre.
    pedido = urllib.request.Request(f['url'], headers={'User-Agent': 'ovi-fabrica/1.0'})
    with urllib.request.urlopen(pedido, timeout=60) as r:
        datos = r.read()
    if hashlib.sha1(datos).hexdigest() != f['hash']:
        sys.exit(f"El archivo publicado no coincide con su hash: {f['clave']}")
    (salida / nombre_local(f)).write_bytes(datos)
    total += len(datos)

(salida / 'manifiesto.json').write_text(json.dumps(filas, ensure_ascii=False), encoding='utf-8')
print(f'Fábrica: {len(filas)} archivos, {total // 1024} KB')
