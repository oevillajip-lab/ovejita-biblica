#!/usr/bin/env python3
"""Arma la web app de Ovi SIN tocar la carpeta app/ (la de la APK).

1. Copia app/ a web_app/_copia/ (solo se lee app/, nunca se escribe).
2. Comprueba que cada original reemplazado sea el mismo para el que se
   escribió su versión web (huella en reemplazos.json). Si cambió, frena y
   avisa: hay que revisar ese reemplazo. Eso traba la web, nunca la APK.
3. Saca de la copia lo que solo usa el teléfono (quitar.txt), pone encima los archivos de web_app/reemplazos/ y la carpeta web/, y
   aplica los parches de web_app/parches/<ruta>.json (cambios chicos y
   exactos: si el texto a cambiar ya no está igual en app/, frena y avisa).
4. Revisa la copia (flutter analyze, sin avisos) y compila: flutter build web (queda en web_app/_copia/build/web).

Uso:
  python web_app/armar.py            # copia, comprueba y compila
  python web_app/armar.py --base-href /web/   # para publicarla en /web/
  python web_app/armar.py --anotar   # anota las huellas actuales (después
                                     # de revisar un reemplazo a mano)
"""
from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "app"
WEB = RAIZ / "web_app"
COPIA = WEB / "_copia"
REEMPLAZOS = WEB / "reemplazos"
HUELLAS = WEB / "reemplazos.json"
PARCHES = WEB / "parches"
NO_COPIAR = {"build", ".dart_tool", "android", "ios", "web", ".idea", "test"}
QUITAR = WEB / "quitar.txt"


def huella(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def reemplazos() -> list[Path]:
    return sorted(p.relative_to(REEMPLAZOS) for p in REEMPLAZOS.rglob("*") if p.is_file())


def anotar() -> None:
    datos = {}
    for rel in reemplazos():
        original = APP / rel
        datos[str(rel)] = huella(original) if original.exists() else None
    HUELLAS.write_text(json.dumps(datos, indent=2, ensure_ascii=False) + "\n")
    print(f"Anotadas {len(datos)} huellas en {HUELLAS.relative_to(RAIZ)}.")


def comprobar() -> None:
    guardadas = json.loads(HUELLAS.read_text()) if HUELLAS.exists() else {}
    cambiados = []
    for rel in reemplazos():
        original = APP / rel
        actual = huella(original) if original.exists() else None
        if str(rel) not in guardadas:
            cambiados.append(f"{rel}: reemplazo nuevo sin huella (correr --anotar)")
        elif guardadas[str(rel)] != actual:
            cambiados.append(f"app/{rel} cambió: revisar su versión web")
    if cambiados:
        print("La web no se arma hasta revisar esto (la APK no se ve afectada):")
        for c in cambiados:
            print(" -", c)
        sys.exit(1)


def parchar() -> None:
    """Aplica cada parche a la copia. Cada uno: [{"buscar", "poner"}]; el
    texto a buscar tiene que estar exactamente una vez."""
    fallas = []
    for archivo in sorted(PARCHES.rglob("*.json")):
        rel = archivo.relative_to(PARCHES).with_suffix("")
        destino = COPIA / rel
        if not destino.exists():
            fallas.append(f"app/{rel} ya no existe")
            continue
        texto = destino.read_text()
        for i, cambio in enumerate(json.loads(archivo.read_text()), 1):
            veces = texto.count(cambio["buscar"])
            if veces != 1:
                fallas.append(f"app/{rel}, cambio {i}: el texto a cambiar está {veces} veces")
                continue
            texto = texto.replace(cambio["buscar"], cambio["poner"])
        destino.write_text(texto)
    if fallas:
        print("La web no se arma hasta revisar esto (la APK no se ve afectada):")
        for f in fallas:
            print(" -", f)
        sys.exit(1)


def copiar() -> None:
    if COPIA.exists():
        shutil.rmtree(COPIA)
    shutil.copytree(
        APP,
        COPIA,
        ignore=lambda carpeta, nombres: [
            n for n in nombres if Path(carpeta) == APP and n in NO_COPIAR
        ],
    )
    for rel in reemplazos():
        destino = COPIA / rel
        destino.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(REEMPLAZOS / rel, destino)
    shutil.copytree(WEB / "web", COPIA / "web")
    for linea in QUITAR.read_text().splitlines():
        rel = linea.strip()
        if not rel or rel.startswith("#"):
            continue
        if not (COPIA / rel).exists():
            print(f"La web no se arma: quitar.txt nombra app/{rel}, que ya no existe.")
            sys.exit(1)
        (COPIA / rel).unlink()


def main() -> None:
    if "--anotar" in sys.argv:
        anotar()
        return
    comprobar()
    copiar()
    parchar()
    # La copia ya parchada tiene que quedar sin avisos, igual que la app.
    subprocess.run(["flutter", "pub", "get"], cwd=COPIA, check=True)
    subprocess.run(["flutter", "analyze", "lib"], cwd=COPIA, check=True)
    orden = ["flutter", "build", "web", "--release"]
    if "--base-href" in sys.argv:
        orden += ["--base-href", sys.argv[sys.argv.index("--base-href") + 1]]
    subprocess.run(orden, cwd=COPIA, check=True)
    print(f"Listo: {(COPIA / 'build' / 'web').relative_to(RAIZ)}")


if __name__ == "__main__":
    main()
