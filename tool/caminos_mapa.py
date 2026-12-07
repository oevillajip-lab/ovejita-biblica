"""Los caminos serpenteantes de los mundos.

Cada camino se define una sola vez acá, con unos pocos puntos de control, y
de esa misma definición salen las dos cosas que tienen que coincidir:

  - la imagen de referencia (PNG) que se le pasa al generador de imágenes
    para que dibuje el mapa siguiendo ese trazado;
  - la lista de puntos que va en `camino` dentro de mapa.json, que es la que
    usa el juego para repartir las paradas.

Como las dos salen del mismo dato, no se pueden desalinear. Si algún día hay
que mover un camino, se cambia acá y se vuelven a generar las dos cosas.

Uso:
    python tool/caminos_mapa.py            # genera todo en tool/caminos/
    python tool/caminos_mapa.py 1          # solo el camino 1
"""

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

# Tamaño de los mapas, igual que las ilustraciones que ya existen.
ANCHO, ALTO = 1438, 2576

# El cielo de arriba: el camino nunca sube de acá.
HORIZONTE = 0.12

SALIDA = Path(__file__).parent / "caminos"

# Puntos de control de cada camino, de abajo hacia arriba.
# x: 0 izquierda, 1 derecha.  y: 0 arriba, 1 abajo.
CONTROLES = {
    1: [(0.18, 0.96), (0.72, 0.85), (0.26, 0.71), (0.76, 0.57),
        (0.24, 0.43), (0.70, 0.29), (0.44, 0.15)],
    2: [(0.80, 0.96), (0.26, 0.86), (0.74, 0.73), (0.22, 0.60),
        (0.70, 0.46), (0.30, 0.32), (0.60, 0.15)],
    3: [(0.50, 0.96), (0.20, 0.82), (0.66, 0.70), (0.30, 0.56),
        (0.78, 0.44), (0.40, 0.30), (0.62, 0.15)],
    4: [(0.22, 0.96), (0.52, 0.88), (0.78, 0.74), (0.44, 0.62),
        (0.18, 0.48), (0.54, 0.34), (0.80, 0.17)],
    5: [(0.76, 0.96), (0.44, 0.84), (0.20, 0.70), (0.56, 0.58),
        (0.82, 0.44), (0.46, 0.30), (0.22, 0.15)],
    6: [(0.40, 0.96), (0.76, 0.86), (0.48, 0.72), (0.18, 0.58),
        (0.52, 0.44), (0.82, 0.30), (0.50, 0.15)],
}


def curva(puntos, por_tramo=14):
    """Suaviza los puntos de control con una spline de Catmull-Rom.

    Devuelve muchos puntos seguidos: el juego une los puntos con rectas, así
    que cuantos más haya, más redonda se ve la curva.
    """
    p = [puntos[0]] + list(puntos) + [puntos[-1]]
    salida = []
    for i in range(len(p) - 3):
        p0, p1, p2, p3 = p[i], p[i + 1], p[i + 2], p[i + 3]
        for j in range(por_tramo):
            t = j / por_tramo
            t2, t3 = t * t, t * t * t
            x = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t
                       + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2
                       + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
            y = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t
                       + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2
                       + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
            # Nada por encima del horizonte ni fuera de la imagen.
            salida.append((min(max(x, 0.04), 0.96),
                           min(max(y, HORIZONTE), 0.97)))
    salida.append(puntos[-1])
    return [(round(x, 4), round(y, 4)) for x, y in salida]


# Ancho del camino arriba (lejos) y abajo (cerca), en pixeles.
ANCHO_LEJOS, ANCHO_CERCA = 34, 130


def _ancho_en(y):
    """El camino se afina a lo lejos: es lo que da la sensación de distancia.

    Sin esto el generador copia un camino de grosor parejo y el mapa queda
    plano, como una cinta pegada encima del dibujo.
    """
    t = (y - HORIZONTE) / (0.97 - HORIZONTE)
    return ANCHO_LEJOS + (ANCHO_CERCA - ANCHO_LEJOS) * min(max(t, 0), 1)


def _contorno(puntos, extra=0.0):
    """Los dos bordes del camino, para dibujarlo como una cinta que se afina.

    Para cada punto se mira hacia dónde va la curva y se corre media anchura
    hacia cada costado, en perpendicular.
    """
    izq, der = [], []
    for i, (x, y) in enumerate(puntos):
        ax, ay = puntos[max(i - 1, 0)]
        bx, by = puntos[min(i + 1, len(puntos) - 1)]
        dx, dy = (bx - ax) * ANCHO, (by - ay) * ALTO
        largo = (dx * dx + dy * dy) ** 0.5 or 1.0
        # Perpendicular a la dirección de la curva.
        px, py = -dy / largo, dx / largo
        mitad = _ancho_en(y) / 2 + extra
        cx, cy = x * ANCHO, y * ALTO
        izq.append((cx + px * mitad, cy + py * mitad))
        der.append((cx - px * mitad, cy - py * mitad))
    return izq + der[::-1]


def referencia(puntos, destino):
    """La imagen que se le pasa al generador: el camino y nada más."""
    img = Image.new("RGB", (ANCHO, ALTO), (255, 255, 255))
    d = ImageDraw.Draw(img)
    # El cielo marcado, para que el generador sepa dónde termina el suelo.
    d.rectangle([0, 0, ANCHO, int(ALTO * HORIZONTE)], fill=(214, 235, 255))
    # Un borde oscuro y el camino claro encima: se lee de lejos.
    #
    # Además de la cinta va un redondel en cada punto: en las curvas cerradas
    # los dos bordes se cruzan y dejan muescas, y los redondeles las tapan.
    for extra, color in ((9, (90, 70, 50)), (0, (214, 178, 122))):
        d.polygon(_contorno(puntos, extra=extra), fill=color)
        for x, y in puntos:
            r = _ancho_en(y) / 2 + extra
            cx, cy = x * ANCHO, y * ALTO
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color)
    # Dónde empieza y dónde termina, del tamaño que le toca a esa distancia.
    for (x, y), color in ((puntos[0], (60, 160, 90)),
                          (puntos[-1], (200, 70, 70))):
        r = _ancho_en(y) / 2
        cx, cy = x * ANCHO, y * ALTO
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color)
    destino.parent.mkdir(parents=True, exist_ok=True)
    img.save(destino, quality=92)


def main():
    cuales = [int(a) for a in sys.argv[1:]] or sorted(CONTROLES)
    for n in cuales:
        puntos = curva(CONTROLES[n])
        referencia(puntos, SALIDA / f"camino-{n}.jpg")
        (SALIDA / f"camino-{n}.json").write_text(
            json.dumps({"camino": [[x, y] for x, y in puntos]}),
            encoding="utf-8",
        )
        print(f"camino {n}: {len(puntos)} puntos -> {SALIDA}/camino-{n}.*")


if __name__ == "__main__":
    main()
