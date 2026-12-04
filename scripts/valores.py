"""Textos con valores del servidor: {{clave.ruta}} se reemplaza por el valor
de app_config (por ejemplo {{rebanos.rangos.1.desde}} → «1.000»). Así una
ayuda nunca queda con un número viejo: se cambia el valor y el texto sigue.

Las listas se cuentan desde 0. Los números enteros salen con punto de miles.
Si una clave no existe, se frena con error (mejor no publicar que publicar
un texto roto).
"""
import json
import os
import re
import subprocess

PATRON = re.compile(r'\{\{\s*([A-Za-z0-9_.]+)\s*\}\}')


def leer_config():
    """app_config del servidor (necesita DB_URL), o de un archivo de prueba."""
    archivo = os.environ.get('VALORES_ARCHIVO')
    if archivo:
        with open(archivo, encoding='utf-8') as fh:
            return json.load(fh)
    url = os.environ.get('DB_URL')
    if not url:
        return None
    salida = subprocess.run(
        ['psql', url, '-qtAX', '-c', 'select json_object_agg(key, value) from public.app_config'],
        check=True, capture_output=True, text=True).stdout.strip()
    return json.loads(salida or '{}')


def formato(v):
    if isinstance(v, bool):
        return 'sí' if v else 'no'
    if isinstance(v, int) or (isinstance(v, float) and v.is_integer()):
        return f'{int(v):,}'.replace(',', '.')
    if isinstance(v, float):
        return str(v).replace('.', ',')
    if isinstance(v, str):
        return v
    raise ValueError(f'no es un valor simple: {v!r}')


def valor(config, ruta):
    actual = config
    for parte in ruta.split('.'):
        if isinstance(actual, list) and parte.isdigit() and int(parte) < len(actual):
            actual = actual[int(parte)]
        elif isinstance(actual, dict) and parte in actual:
            actual = actual[parte]
        else:
            raise KeyError(ruta)
    return formato(actual)


def tiene(texto):
    return bool(PATRON.search(texto))


def rellenar(texto, config, donde=''):
    def cambio(m):
        try:
            return valor(config, m.group(1))
        except (KeyError, ValueError) as e:
            raise SystemExit(f'{donde}: el valor {{{{{m.group(1)}}}}} no existe en app_config ({e})')
    return PATRON.sub(cambio, texto)
