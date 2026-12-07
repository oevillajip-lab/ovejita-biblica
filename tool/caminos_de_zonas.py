"""Saca el camino que ya está dibujado en cada mapa de zona.

Los 17 mundos ilustrados tienen su caminito de tierra pintado. Este script
lo encuentra por color, lo sigue de abajo hacia arriba y escribe la curva en
el formato que usa `camino` dentro de mapa.json.

Con eso se pueden poner las paradas que uno quiera en cualquier mundo, sin
tocar las imágenes y sin calcular coordenadas a mano.

Uso:
    python tool/caminos_de_zonas.py            # todas, y la lámina de control
    python tool/caminos_de_zonas.py 01-eden    # una sola
"""

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

RAIZ = Path(__file__).resolve().parent.parent
ZONAS = RAIZ / "contenido/recursos/assets/mapa/zonas"
SALIDA = Path(__file__).parent / "caminos"

# Cuántas franjas horizontales se miran de abajo hacia arriba. Una por cada
# punto de la curva.
FRANJAS = 60

# El cielo de arriba: ahí no hay camino que buscar.
DESDE_Y = 0.06


def es_camino(r, g, b):
    """¿Este pixel es tierra del camino?

    El camino es beige: bastante claro, con el rojo por encima del verde y
    el verde por encima del azul. El pasto tiene el verde arriba de todo y
    las rocas tienen los tres canales casi iguales.
    """
    if not (120 < r < 245 and 95 < g < 215 and 60 < b < 185):
        return False
    if not (r > g > b):
        return False
    # Separación clara entre rojo y azul: el gris de las piedras no entra.
    return r - b > 28 and r - g > 8


def centro_de_franja(px, ancho, y0, y1, cerca_de=None):
    """Dónde está el camino en esta franja horizontal.

    Devuelve la x (de 0 a 1) del grupo de pixeles de tierra más ancho. Si se
    le pasa [cerca_de], prefiere el grupo que sigue al de la franja anterior:
    así no se salta a otro tramo del camino cuando la curva vuelve sobre sí.
    """
    cuenta = [0] * ancho
    for y in range(y0, y1):
        for x in range(ancho):
            r, g, b = px[x, y][:3]
            if es_camino(r, g, b):
                cuenta[x] += 1
    minimo = max(1, (y1 - y0) // 3)
    grupos, inicio = [], None
    for x in range(ancho):
        hay = cuenta[x] >= minimo
        if hay and inicio is None:
            inicio = x
        elif not hay and inicio is not None:
            grupos.append((inicio, x - 1))
            inicio = None
    if inicio is not None:
        grupos.append((inicio, ancho - 1))
    # Los grupos muy finos son pastito suelto o una piedra, no el camino.
    grupos = [g for g in grupos if g[1] - g[0] >= ancho * 0.012]
    if not grupos:
        return None
    if cerca_de is None:
        a, b = max(grupos, key=lambda g: g[1] - g[0])
    else:
        objetivo = cerca_de * ancho
        a, b = min(grupos, key=lambda g: abs((g[0] + g[1]) / 2 - objetivo))
    return (a + b) / 2 / ancho


def camino_de(imagen, pasos=FRANJAS):
    """La curva del camino, de abajo hacia arriba."""
    im = imagen.convert("RGB")
    # Achicar: más rápido y de paso promedia el ruido del dibujo.
    ancho = 360
    alto = round(im.height * ancho / im.width)
    im = im.resize((ancho, alto))
    px = im.load()
    puntos, ultima = [], None
    for i in range(pasos):
        y = 1 - i / (pasos - 1) * (1 - DESDE_Y)
        y0 = max(0, int((y - 0.5 / pasos) * alto))
        y1 = min(alto, int((y + 0.5 / pasos) * alto))
        if y1 <= y0:
            continue
        x = centro_de_franja(px, ancho, y0, y1, ultima)
        if x is None:
            continue
        ultima = x
        puntos.append((x, y))
    # Primero se corta la punta y después se suaviza: al revés, el promedio
    # disimula el salto que delata dónde se terminó el camino.
    return _suavizar(_cortar_la_punta(puntos))


def _suavizar(puntos, ventana=5):
    """Promedia cada punto con sus vecinos.

    Cada franja se mide por su cuenta, así que la curva sale temblorosa. El
    camino dibujado es suave: esto lo devuelve a su forma.
    """
    if len(puntos) < 3:
        return [(round(x, 4), round(y, 4)) for x, y in puntos]
    lado = ventana // 2
    salida = []
    for i, (_, y) in enumerate(puntos):
        a, b = max(0, i - lado), min(len(puntos), i + lado + 1)
        cerca = [p[0] for p in puntos[a:b]]
        salida.append((round(sum(cerca) / len(cerca), 4), round(y, 4)))
    # Las puntas quedan como se midieron: ahí empieza y termina el camino.
    salida[0] = (round(puntos[0][0], 4), salida[0][1])
    salida[-1] = (round(puntos[-1][0], 4), salida[-1][1])
    return salida


def _cortar_la_punta(puntos, salto=0.055):
    """Tira los puntos de arriba cuando el camino ya se terminó.

    Arriba del todo el camino suele esconderse detrás de un árbol o perderse
    en el horizonte. Ahí el detector se engancha con cualquier mancha de
    color parecido y la curva pega un salto al costado. Cuando pasa eso, de
    ese punto para arriba no hay más camino.
    """
    for i in range(len(puntos) - 1, 0, -1):
        if abs(puntos[i][0] - puntos[i - 1][0]) > salto:
            # Se corta ahí, salvo que quede una curva demasiado corta.
            if i >= len(puntos) * 0.5:
                return puntos[:i]
            break
    return puntos


def lamina(resultados, destino):
    """Una sola imagen con todos los mapas y su camino encontrado encima.

    Sirve para revisar los 17 de un vistazo en vez de abrirlos uno por uno.
    """
    cols, mini = 6, 230
    alto_mini = round(mini * 2576 / 1438)
    filas = (len(resultados) + cols - 1) // cols
    hoja = Image.new("RGB", (cols * mini, filas * (alto_mini + 22)), "white")
    d = ImageDraw.Draw(hoja)
    for i, (nombre, img, puntos) in enumerate(resultados):
        ox = (i % cols) * mini
        oy = (i // cols) * (alto_mini + 22)
        hoja.paste(img.resize((mini, alto_mini)), (ox, oy + 22))
        d.text((ox + 4, oy + 6), f"{nombre} ({len(puntos)})", fill="black")
        if len(puntos) > 1:
            d.line(
                [(ox + x * mini, oy + 22 + y * alto_mini) for x, y in puntos],
                fill=(255, 0, 0),
                width=3,
            )
    hoja.save(destino, quality=88)


def main():
    pedidos = sys.argv[1:]
    SALIDA.mkdir(parents=True, exist_ok=True)
    resultados, datos = [], {}
    for f in sorted(ZONAS.glob("*.webp")):
        nombre = f.stem
        if pedidos and nombre not in pedidos:
            continue
        img = Image.open(f)
        puntos = camino_de(img)
        datos[nombre] = [[x, y] for x, y in puntos]
        resultados.append((nombre, img.convert("RGB"), puntos))
        print(f"{nombre}: {len(puntos)} puntos")
    (SALIDA / "zonas.json").write_text(
        json.dumps(datos, indent=1), encoding="utf-8"
    )
    lamina(resultados, SALIDA / "zonas-control.jpg")
    print(f"\nlámina: {SALIDA}/zonas-control.jpg")


if __name__ == "__main__":
    main()
