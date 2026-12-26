"""Trae de eBible.org las Biblias en español que se pueden redistribuir y las
deja en contenido/recursos/assets/biblia/<id>/ para que el juego las ofrezca
sin compilar. Actualiza contenido/recursos/assets/biblia/versiones.json.

Lo usa la tarea "Biblias" de GitHub (allí hay internet hacia eBible).

Uso:
  python3 -I tool/importar_biblias.py listar
  python3 -I tool/importar_biblias.py importar [id1 id2 ...]   (sin ids: todas)

Solo se toman las que eBible marca como redistribuibles, completas (39 libros
del Antiguo y 27 del Nuevo Testamento) y con licencia de dominio público o
Creative Commons que permita compartir (no "NoDerivs"/"NonCommercial").
"""
import csv
import html
import io
import json
import re
import sys
import urllib.request
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from convertir_biblia import main as convertir  # noqa: E402  # parche-permitido: el import va después de tocar sys.path, no hay otra forma

RAIZ = Path(__file__).resolve().parent.parent
DESTINO = RAIZ / 'contenido' / 'recursos' / 'assets' / 'biblia'
VERSIONES = DESTINO / 'versiones.json'
INCLUIDA = 'spavbl'  # la Biblia Libre ya viene dentro de la app ('vbl')


def bajar(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'ovi-biblias'}), timeout=120) as r:
        return r.read()


def campo(fila, *nombres):
    claves = {k.lower(): k for k in fila}
    for n in nombres:
        if n.lower() in claves:
            return (fila[claves[n.lower()]] or '').strip()
    return ''


def candidatas():
    texto = bajar('https://ebible.org/Scriptures/translations.csv').decode('utf-8-sig')
    filas = list(csv.DictReader(io.StringIO(texto)))
    salida = []
    for f in filas:
        if campo(f, 'languageCode') != 'spa':
            continue
        if campo(f, 'Redistributable').lower() != 'true':
            continue
        try:
            ot = int(campo(f, 'OTbooks') or 0)
            nt = int(campo(f, 'NTbooks') or 0)
        except ValueError:
            continue
        if ot < 39 or nt < 27:
            continue
        salida.append(f)
    return filas[0].keys() if filas else [], salida


def licencia(texto):
    t = texto.lower()
    if 'noderiv' in t or 'no derivative' in t or 'noncommercial' in t or 'non-commercial' in t:
        return None
    if 'public domain' in t or 'dominio público' in t or 'publicdomain/zero' in t:
        return 'Dominio público'
    if 'by-sa' in t or 'share-alike' in t or 'sharealike' in t or 'compartirigual' in t:
        return 'CC BY-SA 4.0'
    if 'creative commons' in t or 'licenses/by/' in t:
        return 'CC BY 4.0'
    return None


def credito(id_):
    crudo = bajar(f'https://ebible.org/{id_}/copyright.htm').decode('utf-8', 'replace')
    cuerpo = re.sub(r'(?is)<(script|style).*?</\1>', ' ', crudo)
    cuerpo = re.sub(r'(?s)<[^>]+>', ' ', cuerpo)
    cuerpo = html.unescape(re.sub(r'\s+', ' ', cuerpo)).replace('\ufeff', '')
    # Sin los botones de navegación de la página.
    return re.sub(r'\^ < >( \S+)?', ' ', cuerpo).strip()


def listar():
    columnas, lista = candidatas()
    print('Columnas:', ', '.join(columnas))
    for f in lista:
        print(f"{campo(f, 'translationId')} | {campo(f, 'shortTitle')} | {campo(f, 'title')} | "
              f"AT {campo(f, 'OTbooks')} NT {campo(f, 'NTbooks')} | {campo(f, 'Copyright')[:80]}")


def importar(ids):
    _, lista = candidatas()
    if ids:
        lista = [f for f in lista if campo(f, 'translationId') in ids]
    actual = json.loads(VERSIONES.read_text(encoding='utf-8')) if VERSIONES.exists() else {}
    previas = {v['id']: v for v in actual.get('versiones', [])}
    nuevas = []
    for f in lista:
        id_ = campo(f, 'translationId')
        if id_.lower() == INCLUIDA:
            continue
        cred = credito(id_)
        lic = licencia(cred + ' ' + campo(f, 'Copyright'))
        if lic is None:
            print(f'SALTEADA {id_}: licencia que no permite compartir o no se entiende')
            continue
        datos = zipfile.ZipFile(io.BytesIO(bajar(f'https://ebible.org/Scriptures/{id_}_vpl.zip')))
        txt = next(n for n in datos.namelist() if n.endswith('_vpl.txt'))
        tmp = Path('/tmp') / f'{id_}_vpl.txt'
        tmp.write_bytes(datos.read(txt))
        carpeta = id_.lower()  # el juego usa ids en minúsculas
        try:
            convertir(str(tmp), str(DESTINO / carpeta))
        except SystemExit as e:
            print(f'SALTEADA {id_}: {e}')
            continue
        previa = previas.get(carpeta, {})
        nuevas.append({
            'id': carpeta,
            # Lo que ya se revisó a mano en versiones.json se respeta.
            'nombre': previa.get('nombre') or campo(f, 'title'),
            'sigla': previa.get('sigla') or campo(f, 'shortTitle') or id_.upper(),
            'licencia': previa.get('licencia') or lic,
            'credito': previa.get('credito') or cred[:1500],
            'activa': previa.get('activa', True),
        })
        print(f'LISTA {id_}: {campo(f, "title")} ({lic})')
    ids_nuevas = {v['id'] for v in nuevas}
    versiones = [v for v in actual.get('versiones', []) if v['id'] not in ids_nuevas] + nuevas
    salida = {
        '_ayuda': actual.get('_ayuda', ''),
        'por_defecto': actual.get('por_defecto', 'vbl'),
        'versiones': versiones,
    }
    VERSIONES.write_text(json.dumps(salida, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')


if __name__ == '__main__':
    if len(sys.argv) < 2 or sys.argv[1] not in ('listar', 'importar'):
        raise SystemExit(__doc__)
    if sys.argv[1] == 'listar':
        listar()
    else:
        importar(sys.argv[2:])
