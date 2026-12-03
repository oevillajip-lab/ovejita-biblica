"""Arma los fondos de la carrera a partir de sus tres capas.

Las capas de cada escena (cielo atrás, fondo = paisaje lejano, base = el
camino) se suben a contenido/capas/carrera/ de una de estas dos formas:

  * Una carpeta por escena: <escena>/cielo.png, <escena>/fondo.png y
    <escena>/base.png. Cada capa es una franja apaisada de cualquier largo; la
    base puede ser un tramo corto, que se repite a lo ancho.
  * Una capa de dos escenas por imagen (franja arriba y franja abajo):
    cielo-diluvio-egipto.png, fondo-diluvio-egipto.png, base-diluvio-egipto.png

Con las tres capas se arma el fondo 3:1 que lee el juego,
contenido/recursos/assets/juegos/fondos/carrera-<escena>.webp. Después,
según zonas.json (qué escena va en cada zona, con respaldos), se escribe la
lista de fondos de la carrera en juegos.json, una por zona. Corre en la tarea
Contenido antes de subir: nada de esto requiere compilar.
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

ANCHO, ALTO = 3000, 1000     # 3:1, como lee la carrera
PISO = 0.86                  # la ovejita pisa al 86 % del alto
BASE_ALTO = 0.19             # alto de la base (el camino)
EXT = ('.png', '.jpg', '.jpeg', '.webp')
PAR = re.compile(r'^(cielo|fondo|base)-([a-z0-9]+)-([a-z0-9]+)\.(png|jpg|jpeg|webp)$')


def a_lo_ancho(img: Image.Image) -> Image.Image:
    return img.resize((ANCHO, round(img.height * ANCHO / img.width)), Image.LANCZOS)


def cielo_lleno(img: Image.Image, hasta: int) -> Image.Image:
    """El cielo a lo ancho, estirado apenas para llegar hasta [hasta] (donde
    ya tapa el paisaje), así no queda ninguna franja vacía debajo."""
    c = a_lo_ancho(img.convert('RGBA'))
    if c.height < hasta:
        c = c.resize((ANCHO, hasta), Image.LANCZOS)
    lienzo = Image.new('RGBA', (ANCHO, ALTO))
    if c.height < ALTO:
        lienzo.paste(c.crop((0, c.height - 1, ANCHO, c.height)).resize((ANCHO, ALTO)), (0, 0))
    lienzo.alpha_composite(c.crop((0, 0, ANCHO, min(c.height, ALTO))), (0, 0))
    return lienzo


def primera_fila_llena(img: Image.Image) -> int:
    """Primera fila donde el paisaje ya cubre todo el ancho (tapa el cielo)."""
    alfa = img.getchannel('A')
    for y in range(img.height):
        if alfa.crop((0, y, img.width, y + 1)).getextrema()[0] > 250:
            return y
    return img.height
def base_repetida(img: Image.Image) -> Image.Image:
    alto = round(ALTO * BASE_ALTO)
    b = img.convert('RGBA')
    b = b.crop(b.getbbox() or (0, 0, b.width, b.height))  # sin bordes vacíos
    # Sin el borde de abajo medio transparente (si no, se ve el cielo debajo).
    alfa = b.getchannel('A')
    abajo = b.height
    while abajo > 1 and alfa.crop((0, abajo - 1, b.width, abajo)).getextrema()[1] < 200:
        abajo -= 1
    b = b.crop((0, 0, b.width, abajo))
    b = b.resize((max(1, round(b.width * alto / b.height)), alto), Image.LANCZOS)
    fila = Image.new('RGBA', (ANCHO, alto))
    # Se repite a lo ancho y el último tramo se escala para empalmar justo.
    veces = max(1, round(ANCHO / b.width))
    tramo = b.resize((ANCHO // veces + 1, alto), Image.LANCZOS)
    for i in range(veces):
        fila.alpha_composite(tramo, (i * (ANCHO // veces), 0))
    return fila


def armar(escena: str, cielo: Image.Image, fondo: Image.Image, base: Image.Image) -> None:
    b = base_repetida(base)
    y_base = ALTO - b.height
    f = a_lo_ancho(fondo.convert('RGBA'))
    # El paisaje apoya un poco por debajo del borde de arriba del camino.
    y_fondo = max(0, y_base + round(b.height * 0.35) - f.height)
    lienzo = cielo_lleno(cielo, y_fondo + primera_fila_llena(f) + 10)
    lienzo.alpha_composite(f, (0, y_fondo))
    lienzo.alpha_composite(b, (0, y_base))
    FONDOS.mkdir(parents=True, exist_ok=True)
    lienzo.convert('RGB').save(FONDOS / f'carrera-{escena}.webp', quality=88, method=6)


def capa_de(carpeta: Path, nombre: str) -> Path | None:
    for ext in EXT:
        if (carpeta / f'{nombre}{ext}').exists():
            return carpeta / f'{nombre}{ext}'
    return None


def leer_capas() -> dict[str, dict[str, Image.Image]]:
    capas: dict[str, dict[str, Image.Image]] = {}
    for p in sorted(CAPAS.iterdir()):
        if p.is_dir():
            for n in ('cielo', 'fondo', 'base'):
                if (f := capa_de(p, n)) is not None:
                    capas.setdefault(p.name, {})[n] = Image.open(f)
        elif (m := PAR.match(p.name.lower())):
            img = Image.open(p).convert('RGBA')
            mitad = img.height // 2
            capas.setdefault(m[2], {})[m[1]] = img.crop((0, 0, img.width, mitad))
            capas.setdefault(m[3], {})[m[1]] = img.crop((0, mitad, img.width, mitad * 2))
        elif p.is_file() and p.suffix.lower() in EXT:
            print(f'{p.name}: va en una carpeta por escena o como capa-escena1-escena2', file=sys.stderr)
    return capas


def main() -> None:
    if not CAPAS.exists():
        return
    hechos = []
    for escena, c in sorted(leer_capas().items()):
        faltan = [n for n in ('cielo', 'fondo', 'base') if n not in c]
        if faltan:
            print(f'{escena}: faltan {", ".join(faltan)} (todavía no se arma)', file=sys.stderr)
            continue
        armar(escena, c['cielo'], c['fondo'], c['base'])
        hechos.append(escena)
    print(f'Fondos de carrera armados: {", ".join(hechos) or "ninguno"}')

    # La lista de la carrera: posición = número de zona.
    zonas_json = CAPAS / 'zonas.json'
    if not zonas_json.exists():
        return
    zonas = json.loads(zonas_json.read_text(encoding='utf-8'))['zonas']
    hay = {p.stem.removeprefix('carrera-') for p in FONDOS.glob('carrera-*.webp')}
    lista = []
    for n in range(len(zonas)):
        elegida = next((e for e in zonas[str(n)] if e in hay), None) if str(n) in zonas else None
        if elegida is None:
            sys.exit(f'zonas.json: la zona {n} no tiene ningún fondo que exista')
        lista.append(elegida)
    datos = json.loads(JUEGOS.read_text(encoding='utf-8'))
    datos.setdefault('carrera_por_defecto', {})['fondos'] = lista
    JUEGOS.write_text(json.dumps(datos, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    print(f'Fondos por zona: {lista}')


if __name__ == '__main__':
    main()
