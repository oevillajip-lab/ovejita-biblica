#!/usr/bin/env bash
# Subir al repositorio, sin tapar nada.
#
# Existe porque se subió un cambio con «|| true» al final: eso se traga el
# error, el push falla y uno sigue creyendo que subió. Pasó con La oveja
# perdida el 26/12/2026: se dio por subida y no estaba.
#
# Acá no hay silenciadores. Si algo falla, falla a la vista y se corta:
#   - nada de 2>/dev/null, nada de || true
#   - set -e corta al primer error, set -u no deja usar variables sin definir
#   - set -o pipefail: un error en medio de una tubería no se pierde
#
# Uso:  scripts/subir.sh "mensaje del commit"
#       scripts/subir.sh -F archivo_con_el_mensaje
set -euo pipefail

cd "$(dirname "$0")/.."

if [ $# -eq 0 ]; then
  echo "Falta el mensaje del commit." >&2
  echo "Uso: scripts/subir.sh \"mensaje\"   |   scripts/subir.sh -F archivo" >&2
  exit 2
fi

# 1. Que no entre ningún parche nuevo. Es instantáneo y va primero.
echo "— Sin parches"
python3 scripts/sin_parches.py

# 2. Las pruebas del servidor, antes de subir. Si no hay base local, se dice;
#    no se saltean en silencio.
if [ -n "${PGHOST:-}" ] && [ -d supabase/pruebas ]; then
  echo "— Pruebas del servidor"
  supabase/pruebas/correr.sh
else
  echo "— Pruebas del servidor: NO SE CORRIERON (falta PGHOST)." >&2
  echo "  Levantá la base local y volvé a intentar, o corré las pruebas a mano." >&2
  exit 3
fi

# 3. Si se tocó algún juego HTML: rearmarlos (si no, lo que juega la gente
#    sigue siendo el HTML viejo) y abrirlos en un navegador de verdad. Un
#    juego puede arrancar, no tirar ningún error y estar roto igual: el
#    rompecabezas repartía candados, la sopa se quedaba en la carga.
if git status --porcelain | grep -qE 'juegos-html/|assets/juegos_web/'; then
  echo "— Rearmar los juegos HTML"
  python3 -I scripts/armar_juegos.py
  echo "— Probar los juegos en el navegador"
  if ! python3 -c "import playwright" ; then
    echo "Falta playwright: no se pueden probar los juegos." >&2
    echo "Instalalo (pip install playwright --break-system-packages && playwright install chromium)" >&2
    echo "o corré la prueba a mano antes de subir." >&2
    exit 5
  fi
  python3 -I scripts/probar_juegos.py
fi

# 4. El commit.
echo "— Commit"
git add -A
git commit "$@"

# 5. Ponerse al día con lo que haya subido otro. Si hay conflicto, el rebase
#    se detiene y este script corta: se resuelve a mano, no se fuerza.
echo "— Traer lo de origin"
git fetch origin main
if ! git rebase origin/main; then
  echo >&2
  echo "CONFLICTO al ponerse al día. El rebase quedó a medias." >&2
  echo "Resolvelo, hacé «git rebase --continue» y volvé a correr este script." >&2
  exit 4
fi

# 6. Subir. Sin --force nunca.
echo "— Subir"
git push origin main

echo "LISTO: $(git log --oneline -1)"
