"""Genera `partes.json` (nombre -> ancho y alto) en cada carpeta de piezas de
personajes. La app lo usa para escalar y centrar cada pieza.

Acepta piezas .png y .svg. En un SVG se usa el tamaño de su viewBox (o de
width/height si no tiene viewBox). Si en una carpeta hay de los dos tipos,
gana el SVG.

Ejecutar después de agregar o cambiar piezas:
    python3 tool/manifiesto_piezas.py
"""
import json
import re
import xml.etree.ElementTree as ET
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent / "app" / "assets" / "characters"


def tamano_svg(ruta: Path) -> list[float]:
    raiz = ET.parse(ruta).getroot()
    vb = raiz.get("viewBox")
    if vb:
        _, _, w, h = (float(v) for v in re.split(r"[ ,]+", vb.strip()))
        return [w, h]
    def num(v):
        return float(re.sub(r"[a-z%]+$", "", v or "0"))
    return [num(raiz.get("width")), num(raiz.get("height"))]


carpetas = sorted({p.parent for p in RAIZ.rglob("*") if p.suffix.lower() in (".png", ".svg")})
for carpeta in carpetas:
    if carpeta.name == "referencia":
        continue
    partes = {}
    for png in sorted(carpeta.glob("*.png")):
        with Image.open(png) as im:
            partes[png.stem] = [im.width, im.height]
    for svg in sorted(carpeta.glob("*.svg")):
        partes[svg.stem] = tamano_svg(svg)
    (carpeta / "partes.json").write_text(json.dumps(partes, indent=2, ensure_ascii=False) + "\n")
    print(f"{carpeta.relative_to(RAIZ)}: {len(partes)} piezas")
