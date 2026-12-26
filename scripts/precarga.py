"""Arma app/assets/precarga/precarga.json con los archivos de contenido que
lista contenido/precarga.txt (se corre al compilar el APK).

El juego los usa mientras no tenga la versión del servidor: así abre sin
conexión la primera vez. Si un archivo de la lista no existe, falla (no se
compila un APK con la precarga incompleta)."""
import json
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from valores import leer_config, rellenar, tiene  # noqa: E402  # parche-permitido: el import va después de tocar sys.path, no hay otra forma

raiz = pathlib.Path(__file__).resolve().parent.parent
lista = raiz / 'contenido' / 'precarga.txt'
recursos = raiz / 'contenido' / 'recursos'
salida = raiz / 'app' / 'assets' / 'precarga' / 'precarga.json'

datos = {}
faltan = []
config = None
for linea in lista.read_text(encoding='utf-8').splitlines():
    clave = linea.strip()
    if not clave or clave.startswith('#'):
        continue
    archivo = recursos / clave
    if not archivo.is_file():
        faltan.append(clave)
        continue
    texto = archivo.read_text(encoding='utf-8')
    # Los {{valores}} salen con los números del servidor, igual que lo publicado.
    if tiene(texto):
        if config is None:
            config = leer_config()
            if config is None:
                sys.exit(f'{clave} usa {{{{valores}}}} y no hay DB_URL para leerlos')
        texto = rellenar(texto, config, clave)
    json.loads(texto)  # Solo JSON válido.
    datos[clave] = texto

if faltan:
    sys.exit('Faltan archivos de la precarga: ' + ', '.join(faltan))
salida.parent.mkdir(parents=True, exist_ok=True)
salida.write_text(json.dumps(datos, ensure_ascii=False), encoding='utf-8')
print(f'Precarga: {len(datos)} archivos, {salida.stat().st_size // 1024} KB')
