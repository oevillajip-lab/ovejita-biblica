#!/usr/bin/env bash
# Aplica UNA migración entera o nada, con la guardia de datos: si alguna
# tabla pública pierde filas sin que la migración lo declare
# (-- permite-borrar: tabla1, tabla2), se deshace todo.
# Uso: aplicar_migracion.sh <archivo.sql> [conexión]   (sin conexión usa PG*)
set -euo pipefail
f="$1"
destino=(); if [ -n "${2:-}" ]; then destino=(-d "$2"); fi
aqui="$(cd "$(dirname "$0")" && pwd)"
permitidas="$(grep -oiE '^-- *permite-borrar: *.*' "$f" | head -1 | sed -E 's/^-- *permite-borrar: *//I' || true)"
n="$(basename "$f")"
{
  cat "$aqui/pruebas/_guardia_antes.sql"
  cat "$f"
  echo
  cat "$aqui/pruebas/_guardia_despues.sql"
  if [ -n "${REGISTRAR:-}" ]; then
    echo "insert into ci.migraciones (archivo) values ('$n');"
  fi
} | psql "${destino[@]}" -v ON_ERROR_STOP=1 -v permitidas="$permitidas" -qtAX -1 -f - > /dev/null
