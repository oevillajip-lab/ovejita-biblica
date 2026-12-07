"""Recorta las medallas de una lámina y las deja con fondo transparente.

Las medallas se generan de a varias en una misma imagen sobre fondo blanco.
Este script encuentra cada una, la recorta y borra el blanco de alrededor.

El blanco se borra desde afuera hacia adentro, así el blanco que está dentro
de la medalla (los brillos) no se toca: el contorno oscuro lo protege.

Uso:
    python tool/recortar_medallas.py lamina.jpg nombre1 nombre2 ...
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

SALIDA = Path("contenido/recursos/assets/logros/medallas")
LADO = 320  # tamaño final de cada medalla


def recortes(ruta):
    """Las cajas de cada medalla, en el orden en que se leen."""
    im = Image.open(ruta).convert("RGB")
    a = np.asarray(im, dtype=np.int16)
    # Todo lo que no es casi blanco es parte de alguna medalla.
    tinta = a.min(axis=2) < 232
    tinta = ndimage.binary_closing(tinta, np.ones((9, 9)))
    etiquetas, cuantas = ndimage.label(tinta)
    cajas = []
    for i, (fy, fx) in enumerate(ndimage.find_objects(etiquetas), 1):
        alto, ancho = fy.stop - fy.start, fx.stop - fx.start
        # Las manchitas sueltas no son medallas.
        if alto < im.height * 0.15 or ancho < im.width * 0.08:
            continue
        cajas.append((fy.start, fy.stop, fx.start, fx.stop))
    # De arriba hacia abajo y de izquierda a derecha.
    filas = {}
    for c in cajas:
        clave = round(c[0] / (im.height * 0.25))
        filas.setdefault(clave, []).append(c)
    orden = []
    for k in sorted(filas):
        orden += sorted(filas[k], key=lambda c: c[2])
    return im, orden


def sin_fondo(trozo):
    """Borra el blanco de afuera, dejando la medalla recortada."""
    a = np.asarray(trozo.convert("RGB"), dtype=np.int16)
    blanco = a.min(axis=2) > 228
    # Se marca el blanco que toca el borde: ese es el de afuera.
    etiquetas, _ = ndimage.label(blanco)
    bordes = set(etiquetas[0, :]) | set(etiquetas[-1, :])
    bordes |= set(etiquetas[:, 0]) | set(etiquetas[:, -1])
    bordes.discard(0)
    afuera = np.isin(etiquetas, list(bordes))
    alfa = np.where(afuera, 0, 255).astype(np.uint8)
    out = trozo.convert("RGBA")
    out.putalpha(Image.fromarray(alfa))
    return out


def main():
    lamina, nombres = sys.argv[1], sys.argv[2:]
    im, cajas = recortes(lamina)
    if len(cajas) != len(nombres):
        print(f"encontré {len(cajas)} medallas y me diste {len(nombres)} nombres")
        return
    SALIDA.mkdir(parents=True, exist_ok=True)
    for (y0, y1, x0, x1), nombre in zip(cajas, nombres):
        m = 6
        trozo = im.crop((max(x0 - m, 0), max(y0 - m, 0),
                         min(x1 + m, im.width), min(y1 + m, im.height)))
        png = sin_fondo(trozo)
        # Cuadrada, para que todas se vean del mismo tamaño en la pantalla.
        lado = max(png.size)
        lienzo = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
        lienzo.paste(png, ((lado - png.width) // 2, (lado - png.height) // 2))
        lienzo.resize((LADO, LADO), Image.LANCZOS).save(SALIDA / f"{nombre}.png")
        print(f"{nombre}.png")


if __name__ == "__main__":
    main()
