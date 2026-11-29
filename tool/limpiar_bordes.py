"""Quita el borde blanco fino que queda alrededor de las piezas recortadas.

Al recortar sobre fondo blanco, los píxeles del borde quedan mezclados con
el blanco del fondo. Sobre un fondo oscuro se ve una línea blanca.

Para cada píxel cerca del borde transparente:
  - toma como color verdadero el más oscuro de su alrededor (el contorno);
  - calcula cuánto blanco del fondo tiene mezclado y lo pasa a transparencia.
El resultado conserva el borde suave, pero sin blanco.

Uso:  python3 tool/limpiar_bordes.py app/assets/characters [más carpetas o archivos]
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

BANDA = 4      # píxeles desde el borde que se revisan
VENTANA = 4    # radio para buscar el color del contorno


def limpiar(path: Path) -> int:
    im = np.array(Image.open(path).convert('RGBA')).astype(np.float64)
    alpha = im[..., 3]
    visible = alpha > 0
    if not visible.any():
        return 0
    # Distancia de cada píxel visible al área transparente.
    dist = ndimage.distance_transform_edt(visible)
    banda = visible & (dist <= BANDA)
    # "Blancura" = el canal más oscuro (el blanco tiene los tres altos).
    oscuro = im[..., :3].min(axis=-1)
    oscuro_vis = np.where(alpha >= 128, oscuro, 255.0)

    h, w = alpha.shape
    ys, xs = np.nonzero(banda)
    cambiados = 0
    for y, x in zip(ys, xs):
        y0, y1 = max(0, y - VENTANA), min(h, y + VENTANA + 1)
        x0, x1 = max(0, x - VENTANA), min(w, x + VENTANA + 1)
        ventana = oscuro_vis[y0:y1, x0:x1]
        k = np.unravel_index(np.argmin(ventana), ventana.shape)
        fy, fx = y0 + k[0], x0 + k[1]
        f_osc = oscuro[fy, fx]
        c_osc = oscuro[y, x]
        if f_osc >= 250 or c_osc <= f_osc + 2:
            continue
        # c = t*F + (1-t)*blanco  ->  t = (255 - c) / (255 - F)
        t = np.clip((255 - c_osc) / (255 - f_osc), 0, 1)
        im[y, x, :3] = im[fy, fx, :3]
        im[y, x, 3] = alpha[y, x] * t
        cambiados += 1
    im[im[..., 3] < 8, 3] = 0
    Image.fromarray(np.round(im).astype(np.uint8)).save(path, optimize=True)
    return cambiados


def main(args):
    archivos = []
    for a in args:
        p = Path(a)
        archivos += sorted(p.rglob('*.png')) if p.is_dir() else [p]
    for f in archivos:
        if 'referencia' in f.parts:
            continue
        print(f'{f}: {limpiar(f)} píxeles de borde corregidos')


if __name__ == '__main__':
    main(sys.argv[1:] or ['app/assets/characters'])
