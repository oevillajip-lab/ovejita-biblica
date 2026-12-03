"""Arma los fondos de la carrera a partir de sus tres capas.

Cada imagen de contenido/capas/carrera/ trae UNA capa de DOS escenas, una
franja arriba y otra abajo (así cada pedido a GPT sale grande, sin recortar):

    cielo-diluvio-egipto.png   -> cielo de diluvio (arriba) y de egipto (abajo)
    fondo-diluvio-egipto.png   -> lo de lejos, con el cielo transparente
    base-diluvio-egipto.png    -> el camino abajo, el resto transparente

Cuando una escena tiene sus tres capas, se apilan (cielo, fondo, base) en el
fondo 3:1 que usa el juego, contenido/recursos/assets/juegos/fondos/
carrera-<escena>.png, y la escena se suma a juegos.json. Corre en la tarea
Contenido antes de subir: se suben las capas y el fondo sale solo, sin
compilar. Las capas quedan guardadas por si un día la carrera las mueve por
separado.
"""

import json
import re
import sys
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
CAPAS = RAIZ / 'contenido' / 'capas' / 'carrera'
FONDOS = RAIZ / 'contenido' / 'recursos' / 'assets' / 'juegos' / 'fondos'
JUEGOS = RAIZ / 'contenido' / 'recursos' / 'assets' / 'juegos' / 'juegos.json'

ANCHO, ALTO = 1536, 512      # 3:1, como lee la carrera
NOMBRE = re.compile(r'^(cielo|fondo|base)-([a-z0-9]+)-([a-z0-9]+)\.(png|jpg|jpeg|webp)$')


def franjas(archivo: Path) -> tuple[Image.Image, Image.Image]:
    img = Image.open(archivo).convert('RGBA')
    mitad = img.height // 2
    return tuple(
        img.crop((0, y, img.width, y + mitad)).resize((ANCHO, ALTO), Image.LANCZOS)
        for y in (0, mitad)
    )


def main() -> None:
    if not CAPAS.exists():
        return
    capas: dict[str, dict[str, Image.Image]] = {}
    for f in sorted(CAPAS.iterdir()):
        m = NOMBRE.match(f.name.lower())
        if not m:
            if f.is_file() and not f.name.lower().endswith('.md'):
                print(f'{f.name}: el nombre tiene que ser capa-escena1-escena2', file=sys.stderr)
            continue
        arriba, abajo = franjas(f)
        capas.setdefault(m[2], {})[m[1]] = arriba
        capas.setdefault(m[3], {})[m[1]] = abajo

    datos = json.loads(JUEGOS.read_text(encoding='utf-8'))
    lista = datos.setdefault('carrera_por_defecto', {}).setdefault('fondos', [])
    hechos = []
    for escena, c in sorted(capas.items()):
        faltan = [n for n in ('cielo', 'fondo', 'base') if n not in c]
        if faltan:
            print(f'{escena}: faltan {", ".join(faltan)} (todavía no se arma)', file=sys.stderr)
            continue
        lienzo = Image.new('RGBA', (ANCHO, ALTO), (255, 255, 255, 255))
        for n in ('cielo', 'fondo', 'base'):
            lienzo.alpha_composite(c[n])
        FONDOS.mkdir(parents=True, exist_ok=True)
        lienzo.convert('RGB').save(FONDOS / f'carrera-{escena}.png', optimize=True)
        if escena not in lista:
            lista.append(escena)
        hechos.append(escena)
    JUEGOS.write_text(json.dumps(datos, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    print(f'Fondos de carrera armados: {", ".join(hechos) or "ninguno"}')


if __name__ == '__main__':
    main()
