"""Saca el camino de un mapa siguiendo su esqueleto.

El método por franjas horizontales (`caminos_de_zonas.py`) se pierde cuando
el camino es ancho y dobla sobre sí mismo: los dos tramos paralelos se
juntan en una sola mancha y la curva sale derecha por el medio.

Acá se hace bien: se marca todo lo que es tierra, se adelgaza la mancha
hasta dejarla de un pixel de ancho (su esqueleto) y se camina ese hilo
desde abajo hasta arriba. Así da igual cuánto doble.

Uso:
    python tool/camino_esqueleto.py <imagen> [salida.json]
"""

import json
import sys
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage
from skimage.morphology import binary_closing, disk, skeletonize


def mascara(im, ancho=420):
    """Qué pixeles son tierra del camino.

    Beige: claro, con el rojo arriba del verde y el verde arriba del azul, y
    buena distancia entre el rojo y el azul. El pasto tiene el verde arriba
    de todo y las piedras tienen los tres canales casi iguales.
    """
    alto = round(im.height * ancho / im.width)
    a = np.asarray(im.convert("RGB").resize((ancho, alto)), dtype=np.int16)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = (
        (r > 150) & (r < 250)
        & (g > 120) & (g < 225)
        & (b > 70) & (b < 195)
        & (r > g) & (g > b)
        & (r - b > 40) & (r - g > 10)
    )
    # El puente y las piedras cortan el camino en pedazos: se cierran los
    # huecos chicos para que vuelva a ser uno solo.
    m = binary_closing(m, disk(5))
    # Y de todo lo beige se queda la mancha más grande, que es el camino:
    # las motitas sueltas de pastito seco se descartan.
    etiquetas, cuantas = ndimage.label(m)
    if cuantas == 0:
        return m
    tam = ndimage.sum(m, etiquetas, range(1, cuantas + 1))
    return etiquetas == (int(tam.argmax()) + 1)


def hilo(m):
    """El esqueleto de la mancha: el camino de un pixel de ancho."""
    return skeletonize(m)


def recorrer(esq):
    """Camina el hilo desde el punto más bajo hasta el más alto.

    Se busca el camino más corto entre los dos extremos sobre el propio
    hilo, así no se mete por las ramitas que deja el adelgazado.
    """
    ys, xs = np.nonzero(esq)
    if len(ys) == 0:
        return []
    inicio = (int(ys.max()), int(xs[ys.argmax()]))
    fin = (int(ys.min()), int(xs[ys.argmin()]))

    alto, ancho = esq.shape
    previo = {inicio: None}
    cola = deque([inicio])
    while cola:
        y, x = cola.popleft()
        if (y, x) == fin:
            break
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                ny, nx = y + dy, x + dx
                if (
                    0 <= ny < alto and 0 <= nx < ancho
                    and esq[ny, nx] and (ny, nx) not in previo
                ):
                    previo[(ny, nx)] = (y, x)
                    cola.append((ny, nx))
    if fin not in previo:
        return []
    camino, p = [], fin
    while p is not None:
        camino.append(p)
        p = previo[p]
    camino.reverse()  # de abajo hacia arriba
    return [(x / ancho, y / alto) for y, x in camino]


def ralear(puntos, cuantos=60):
    """Deja unos pocos puntos repartidos parejo por el recorrido."""
    if len(puntos) <= cuantos:
        return [(round(x, 4), round(y, 4)) for x, y in puntos]
    paso = (len(puntos) - 1) / (cuantos - 1)
    return [
        (round(puntos[round(i * paso)][0], 4), round(puntos[round(i * paso)][1], 4))
        for i in range(cuantos)
    ]


def camino_de(ruta):
    im = Image.open(ruta)
    return ralear(recorrer(hilo(mascara(im))))


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return
    puntos = camino_de(sys.argv[1])
    print(f"{len(puntos)} puntos")
    destino = Path(sys.argv[2] if len(sys.argv) > 2 else "camino.json")
    destino.write_text(
        json.dumps({"camino": [[x, y] for x, y in puntos]}), encoding="utf-8"
    )
    print(destino)


if __name__ == "__main__":
    main()
