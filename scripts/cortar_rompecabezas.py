"""Corta una imagen 2x2 de Gemini en 4 escenas de 800x800 para el
rompecabezas y las suma a juegos.json (rompecabezas_por_zona).
Uso: python3 scripts/cortar_rompecabezas.py imagen.jpg zona:nombre zona:nombre zona:nombre zona:nombre
(orden: arriba izq, arriba der, abajo izq, abajo der)."""
import json, sys
import numpy as np
from PIL import Image

RAIZ = 'contenido/recursos/assets/'

def hueco(v, n):
    mid = [i for i in range(int(n * .35), int(n * .65)) if v[i] > .97]
    return (min(mid), max(mid)) if mid else (n // 2, n // 2)

def main(img, destinos):
    im = Image.open(img).convert('RGB'); a = np.array(im); H, W, _ = a.shape
    blanco = a.min(axis=2) > 235
    cx = hueco(blanco.mean(axis=0), W); cy = hueco(blanco.mean(axis=1), H)
    cajas = [(0, 0, cx[0], cy[0]), (cx[1] + 1, 0, W, cy[0]), (0, cy[1] + 1, cx[0], H), (cx[1] + 1, cy[1] + 1, W, H)]
    p = RAIZ + 'juegos/juegos.json'; raw = open(p).read(); j = json.loads(raw)
    r = j['rompecabezas_por_zona']
    for destino, caja in zip(destinos, cajas):
        zona, nombre = destino.split(':')
        c = im.crop(caja); ca = np.array(c).min(axis=2) > 235
        filas = np.where(ca.mean(axis=1) < .9)[0]; cols = np.where(ca.mean(axis=0) < .9)[0]
        c = c.crop((cols[0], filas[0], cols[-1] + 1, filas[-1] + 1))
        s = min(c.size); x = (c.width - s) // 2; y = (c.height - s) // 2
        c = c.crop((x, y, x + s, y + s)).resize((800, 800), Image.LANCZOS)
        clave = f'assets/rompecabezas/{nombre}.webp'
        c.save(RAIZ + clave[len('assets/'):], 'WEBP', quality=85, method=6)
        lista = r.setdefault(zona, [])
        if clave not in lista: lista.append(clave)
        print(zona, clave)
    json.dump(j, open(p, 'w'), ensure_ascii=False, indent=1); open(p, 'a').write('\n')

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2:6])
