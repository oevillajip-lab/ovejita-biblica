"""Arma el SQL para volver a cargar los datos de una copia de seguridad.

Las copias las hace la función «copia» de Supabase todos los días y quedan en
el bucket privado «copias» (copia-AAAA-MM-DD.json.gz, las últimas 14). Se
bajan desde el panel de Supabase (Storage → copias).

Uso:
    python3 scripts/restaurar_copia.py copia-2026-12-10.json.gz > restaurar.sql
    python3 scripts/restaurar_copia.py copia.json.gz public.profiles public.wallets > solo_esas.sql

El SQL vacía cada tabla y la vuelve a llenar con lo de la copia, todo junto
(si algo falla, no cambia nada). La estructura de las tablas sale de
supabase/migrations: primero la base tiene que estar con todas las
migraciones aplicadas. Revisar el SQL antes de correrlo.
"""
import gzip
import json
import sys


def literal(texto):
    return "'" + texto.replace("'", "''") + "'"


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    with gzip.open(sys.argv[1], 'rt', encoding='utf-8') as f:
        copia = json.load(f)
    pedidas = set(sys.argv[2:])
    tablas = [t for t in copia if t != 'fecha' and (not pedidas or t in pedidas)]
    print(f"-- Copia del {copia.get('fecha')}: {len(tablas)} tablas")
    print('begin;')
    print('set session_replication_role = replica;  -- sin disparadores ni claves foráneas mientras carga')
    for t in tablas:
        print(f'truncate {t} cascade;')
    for t in tablas:
        filas = copia[t]
        if not filas:
            continue
        print(f'insert into {t} select * from json_populate_recordset(null::{t}, '
              f'{literal(json.dumps(filas, ensure_ascii=False))}::json);')
    print('set session_replication_role = origin;')
    print('commit;')


if __name__ == '__main__':
    main()
