"""Genera `partes.json` (nombre -> ancho y alto en píxeles) en cada carpeta
de piezas de personajes. La app lo usa para escalar y centrar cada pieza.

Ejecutar después de agregar o cambiar piezas:
    python3 tool/manifiesto_piezas.py
"""
import json
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent / "app" / "assets" / "characters"

for carpeta in sorted({p.parent for p in RAIZ.rglob("*.png")}):
    if carpeta.name == "referencia":
        continue
    partes = {}
    for png in sorted(carpeta.glob("*.png")):
        with Image.open(png) as im:
            partes[png.stem] = [im.width, im.height]
    (carpeta / "partes.json").write_text(json.dumps(partes, indent=2, ensure_ascii=False) + "\n")
    print(f"{carpeta.relative_to(RAIZ)}: {len(partes)} piezas")
