"""Sigue el caminito de arena de cada mundo, curva por curva.

El detector viejo miraba cada franja horizontal y se quedaba con la mancha de
arena más a la izquierda. En una S eso falla: la franja cruza el camino dos
veces y se corta el lazo entero.

Este arranca abajo, donde el camino entra, y en cada franja elige la mancha
más cercana a donde venía. Así sigue la curva de verdad. Después reparte las
paradas a lo largo del camino, no por altura, para que queden parejas.

Uso:
    python tool/camino_seguido.py                 # todos los mundos nuevos
    python tool/camino_seguido.py jacob jose      # solo esos
"""

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

RAIZ = Path(__file__).resolve().parent.parent
ZONAS = RAIZ / "contenido/recursos/assets/mapa/zonas"
SALIDA = Path(__file__).parent / "caminos"

# Una franja por cada 6 píxeles de alto: suficiente para no perder una curva.
PASO = 6

# El color del camino cambia de un mundo a otro: crema en los verdes, dorado
# en Salmos, gris claro en Jeremías, que es el apagado. Un filtro fijo no
# sirve para los tres. Así que se toma el color de cada imagen donde el
# camino entra, abajo, y se busca ese.
def color_del_camino(im: Image.Image) -> tuple[int, int, int]:
    an, al = im.size
    px = im.load()
    mejor = (0, None)
    for y in range(int(al * 0.97), int(al * 0.88), -4):
        tramo, ini = None, None
        for x in range(an + 1):
            claro = False
            if x < an:
                r, g, b = px[x, y][:3]
                # Claro, nada saturado y nunca más azul o verde que rojo.
                claro = r > 195 and g > 175 and b > 115 and r >= g >= b
            if claro and ini is None:
                ini = x
            elif not claro and ini is not None:
                if x - ini > (tramo[1] - tramo[0] if tramo else 0):
                    tramo = (ini, x - 1)
                ini = None
        if tramo and tramo[1] - tramo[0] > mejor[0]:
            mejor = (tramo[1] - tramo[0], (y, tramo))
    if mejor[1] is None:
        return (240, 215, 165)
    y, (a, b) = mejor[1]
    muestras = [px[x, y][:3] for x in range(a + (b - a) // 4, b - (b - a) // 4 + 1)]
    n = len(muestras) or 1
    return tuple(sum(c[i] for c in muestras) // n for i in range(3))


def hacer_es_camino(seed: tuple[int, int, int]):
    sr, sg, sb = seed

    def es_camino(r: int, g: int, b: int) -> bool:
        return abs(r - sr) <= 34 and abs(g - sg) <= 34 and abs(b - sb) <= 42

    return es_camino


def manchas(fila: list[bool], minimo: int) -> list[tuple[int, int]]:
    """Los tramos seguidos de camino en una franja: (desde, hasta)."""
    out, ini = [], None
    for x, hay in enumerate(fila + [False]):
        if hay and ini is None:
            ini = x
        elif not hay and ini is not None:
            if x - ini >= minimo:
                out.append((ini, x - 1))
            ini = None
    return out


def seguir(im: Image.Image) -> list[tuple[float, float]]:
    an, al = im.size
    px = im.load()
    es_camino = hacer_es_camino(color_del_camino(im))
    minimo = max(6, an // 60)
    puntos: list[tuple[float, float]] = []
    venia: float | None = None
    # De abajo hacia arriba: así empieza la historia.
    for y in range(al - PASO, int(al * 0.03), -PASO):
        fila = [es_camino(*px[x, y][:3]) for x in range(an)]
        tramos = manchas(fila, minimo)
        if not tramos:
            continue
        # El camino tiene un ancho parejo; un edificio o un peñasco no.
        tramos = [t for t in tramos if an * 0.03 <= t[1] - t[0] <= an * 0.30]
        if not tramos:
            continue
        centros = [(a + b) / 2 for a, b in tramos]
        if venia is None:
            # Arranca por el tramo más ancho de los de abajo.
            i = max(range(len(tramos)), key=lambda k: tramos[k][1] - tramos[k][0])
        else:
            i = min(range(len(centros)), key=lambda k: abs(centros[k] - venia))
            # Un salto enorme es otra parte del camino, no la continuación.
            if abs(centros[i] - venia) > an * 0.07:
                continue
        venia = centros[i]
        puntos.append((venia / an, y / al))
    return puntos


def repartir(puntos: list[tuple[float, float]], cuantas: int, an: int, al: int):
    """Reparte las paradas a lo largo del camino, no por altura."""
    if len(puntos) < 2:
        return []
    largos = [0.0]
    for (x1, y1), (x2, y2) in zip(puntos, puntos[1:]):
        dx, dy = (x2 - x1) * an, (y2 - y1) * al
        largos.append(largos[-1] + (dx * dx + dy * dy) ** 0.5)
    total = largos[-1]
    # Se dejan los extremos con aire para que el ícono no quede cortado.
    salida = []
    for k in range(cuantas):
        meta = total * (0.06 + 0.88 * k / max(cuantas - 1, 1))
        j = min(range(len(largos)), key=lambda i: abs(largos[i] - meta))
        salida.append((round(puntos[j][0], 4), round(puntos[j][1], 4)))
    return salida


def main() -> None:
    SALIDA.mkdir(exist_ok=True)
    nombres = sys.argv[1:] or [
        "jacob", "jose", "tabernaculo", "moab", "samuel", "salomon",
        "reino-dividido", "isaias", "jeremias", "ezequiel", "regreso",
        "job", "salmos", "cartas",
    ]
    todo = {}
    laminas = []
    for n in nombres:
        f = ZONAS / f"{n}.webp"
        if not f.exists():
            print(f"{n}: no está {f.name}")
            continue
        im = Image.open(f).convert("RGB")
        puntos = seguir(im)
        paradas = repartir(puntos, 6, *im.size)
        todo[n] = paradas
        print(f"{n}: {len(puntos)} puntos del camino, {len(paradas)} paradas")

        vista = im.copy()
        d = ImageDraw.Draw(vista)
        an, al = im.size
        if len(puntos) > 1:
            d.line([(x * an, y * al) for x, y in puntos], fill=(255, 0, 0), width=7)
        for i, (x, y) in enumerate(paradas):
            cx, cy = x * an, y * al
            d.ellipse([cx - 34, cy - 34, cx + 34, cy + 34],
                      fill=(255, 255, 255), outline=(20, 20, 20), width=6)
            d.text((cx - 6, cy - 10), str(i + 1), fill=(20, 20, 20))
        vista.thumbnail((330, 600))
        laminas.append((n, vista))

    (SALIDA / "paradas.json").write_text(
        json.dumps(todo, ensure_ascii=False, indent=1), encoding="utf-8")

    if laminas:
        an = max(v.size[0] for _, v in laminas)
        al = max(v.size[1] for _, v in laminas)
        cols = 7
        filas = (len(laminas) + cols - 1) // cols
        hoja = Image.new("RGB", (cols * an, filas * (al + 18)), (255, 255, 255))
        dd = ImageDraw.Draw(hoja)
        for i, (n, v) in enumerate(laminas):
            cx, cy = (i % cols) * an, (i // cols) * (al + 18)
            dd.text((cx + 4, cy + 4), n, fill=(0, 0, 0))
            hoja.paste(v, (cx, cy + 16))
        hoja.save(SALIDA / "paradas-control.jpg", quality=86)
        print("lámina:", SALIDA / "paradas-control.jpg")


if __name__ == "__main__":
    main()
