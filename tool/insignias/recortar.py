"""Recorta las insignias de las hojas generadas: quita el fondo (blanco o
negro) desde los bordes, separa cada insignia y la deja centrada en un
cuadrado transparente."""

import sys

import numpy as np
from PIL import Image
from scipy import ndimage

LADO = 512


def fondo(rgb, oscuro):
    """Máscara del fondo: color de fondo conectado con el borde."""
    r, g, b = (rgb[..., i].astype(int) for i in range(3))
    if oscuro:
        cerca = (r + g + b) < 60
    else:
        cerca = (r > 238) & (g > 238) & (b > 238)
    etiquetas, _ = ndimage.label(cerca)
    borde = np.unique(np.concatenate([
        etiquetas[0], etiquetas[-1], etiquetas[:, 0], etiquetas[:, -1]]))
    borde = borde[borde > 0]
    return np.isin(etiquetas, borde)


def insignias(ruta, oscuro=False, minimo=0.01):
    im = Image.open(ruta).convert('RGB')
    rgb = np.asarray(im)
    bg = fondo(rgb, oscuro)
    fg = ndimage.binary_fill_holes(~bg)
    fg = ndimage.binary_opening(fg, iterations=2)
    etiquetas, n = ndimage.label(fg)
    areas = ndimage.sum(fg, etiquetas, range(1, n + 1))
    grandes = [i + 1 for i, a in enumerate(areas) if a > minimo * fg.size]
    piezas = []
    for i in grandes:
        sl = ndimage.find_objects((etiquetas == i).astype(int))[0]
        mask = etiquetas[sl] == i
        # Borde suave: la máscara se desenfoca apenas.
        alfa = ndimage.gaussian_filter(mask.astype(float), 0.8)
        rgba = np.dstack([rgb[sl], (alfa * 255).clip(0, 255).astype(np.uint8)])
        cy = (sl[0].start + sl[0].stop) / 2
        cx = (sl[1].start + sl[1].stop) / 2
        piezas.append((cx, cy, Image.fromarray(rgba, 'RGBA')))
    return piezas


def cuadrado(img):
    """Centra en un cuadrado transparente con un poco de margen."""
    w, h = img.size
    lado = int(max(w, h) * 1.04)
    lienzo = Image.new('RGBA', (lado, lado), (0, 0, 0, 0))
    lienzo.paste(img, ((lado - w) // 2, (lado - h) // 2), img)
    return lienzo.resize((LADO, LADO), Image.LANCZOS)


if __name__ == '__main__':
    ruta, oscuro = sys.argv[1], sys.argv[2] == 'oscuro'
    for cx, cy, img in insignias(ruta, oscuro):
        print(f'{cx:.0f} {cy:.0f} {img.size}')
