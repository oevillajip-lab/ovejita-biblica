#!/usr/bin/env bash
# Pruebas del servidor: arma una base vacía, aplica TODAS las migraciones en
# orden, carga el seed y jugadores de prueba, y corre cada prueba_*.sql.
# Si una migración o una prueba falla, termina en rojo.
#
# Uso:  PGHOST=localhost PGUSER=postgres PGPASSWORD=... supabase/pruebas/correr.sh
# (variables estándar de Postgres; nunca la base de producción). Solo crea y
# borra bases llamadas "ovi_prueba...".
set -euo pipefail
export PGOPTIONS="-c client_min_messages=warning"

AQUI="$(cd "$(dirname "$0")" && pwd)"
RAIZ="$(cd "$AQUI/.." && pwd)"
BASE="ovi_prueba"

psql -d postgres -qtAX -v ON_ERROR_STOP=1 -c "drop database if exists $BASE" -c "create database $BASE"
P() { psql -d "$BASE" -qtAX -v ON_ERROR_STOP=1 "$@"; }

P -f "$AQUI/00_supabase_minimo.sql"
for f in "$RAIZ"/migrations/*.sql; do
  echo "migración $(basename "$f")"
  PGDATABASE="$BASE" "$RAIZ/aplicar_migracion.sh" "$f"
done
P -f "$RAIZ/seed.sql" > /dev/null
P -f "$AQUI/01_jugadores.sql" > /dev/null

fallas=0

for f in "$AQUI"/prueba_*.sql; do
  # Cada prueba corre en su propia base copiada, así no se pisan entre sí.
  copia="${BASE}_$(basename "$f" .sql)"
  psql -d postgres -qtAX -c "drop database if exists $copia" -c "create database $copia template $BASE" > /dev/null
  if salida=$(psql -d "$copia" -qtAX -v ON_ERROR_STOP=1 -f "$AQUI/_ayuda.sql" -f "$f" 2>&1); then
    echo "BIEN  $(basename "$f")"
  else
    echo "FALLA $(basename "$f")"
    echo "$salida" | grep -E "ERROR|FALLA" | head -5
    fallas=$((fallas + 1))
  fi
  psql -d postgres -qtAX -c "drop database $copia" > /dev/null
done
# La guardia de datos tiene que frenar una migración que borra sin avisar.
tmp="$(mktemp -d)"
echo "delete from public.push_tokens;" > "$tmp/borra.sql"
printf -- "-- permite-borrar: push_tokens\ndelete from public.push_tokens;\n" > "$tmp/borra_avisando.sql"
if PGDATABASE="$BASE" "$RAIZ/aplicar_migracion.sh" "$tmp/borra.sql" 2>/dev/null; then  # parche-permitido: acá la migración TIENE que fallar (es lo que se prueba); su error es el resultado esperado, no un fallo tapado
  echo "FALLA guardia: dejó pasar una migración que borraba avisos"; fallas=$((fallas + 1))
elif [ "$(P -c 'select count(*) from public.push_tokens')" = "0" ]; then
  echo "FALLA guardia: frenó pero no deshizo"; fallas=$((fallas + 1))
else
  echo "BIEN  guardia de datos (frena y deshace)"
fi
if PGDATABASE="$BASE" "$RAIZ/aplicar_migracion.sh" "$tmp/borra_avisando.sql"; then
  echo "BIEN  guardia de datos (deja pasar lo declarado)"
else
  echo "FALLA guardia: frenó un borrado declarado"; fallas=$((fallas + 1))
fi
rm -rf "$tmp"

psql -d postgres -qtAX -c "drop database $BASE" > /dev/null

if [ "$fallas" -gt 0 ]; then
  echo "$fallas prueba(s) fallaron."
  exit 1
fi
echo "Todas las pruebas del servidor pasaron."
