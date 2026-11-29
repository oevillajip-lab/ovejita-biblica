"""Convierte una Biblia de eBible.org (formato VPL: "GEN 1:1 texto") en los
archivos que usa la app: un índice (libros.json) y un archivo por libro.

Uso:
  python3 -I tool/convertir_biblia.py <carpeta_descarga>/spavbl_vpl.txt app/assets/biblia/vbl

Formato de cada libro (por ejemplo GEN.json):
  {"id": "GEN", "capitulos": [[[1, "texto"], [2, "texto"], ...], ...]}
"""
import json
import sys
from collections import OrderedDict
from pathlib import Path

# Código eBible -> (nombre en español, abreviatura, testamento)
LIBROS = [
    ("GEN", "Génesis", "Gn", "AT"), ("EXO", "Éxodo", "Éx", "AT"), ("LEV", "Levítico", "Lv", "AT"),
    ("NUM", "Números", "Nm", "AT"), ("DEU", "Deuteronomio", "Dt", "AT"), ("JOS", "Josué", "Jos", "AT"),
    ("JDG", "Jueces", "Jue", "AT"), ("RUT", "Rut", "Rt", "AT"), ("1SA", "1 Samuel", "1 S", "AT"),
    ("2SA", "2 Samuel", "2 S", "AT"), ("1KI", "1 Reyes", "1 R", "AT"), ("2KI", "2 Reyes", "2 R", "AT"),
    ("1CH", "1 Crónicas", "1 Cr", "AT"), ("2CH", "2 Crónicas", "2 Cr", "AT"), ("EZR", "Esdras", "Esd", "AT"),
    ("NEH", "Nehemías", "Neh", "AT"), ("EST", "Ester", "Est", "AT"), ("JOB", "Job", "Job", "AT"),
    ("PSA", "Salmos", "Sal", "AT"), ("PRO", "Proverbios", "Pr", "AT"), ("ECC", "Eclesiastés", "Ec", "AT"),
    ("SOL", "Cantares", "Cnt", "AT"), ("ISA", "Isaías", "Is", "AT"), ("JER", "Jeremías", "Jer", "AT"),
    ("LAM", "Lamentaciones", "Lm", "AT"), ("EZE", "Ezequiel", "Ez", "AT"), ("DAN", "Daniel", "Dn", "AT"),
    ("HOS", "Oseas", "Os", "AT"), ("JOE", "Joel", "Jl", "AT"), ("AMO", "Amós", "Am", "AT"),
    ("OBA", "Abdías", "Abd", "AT"), ("JON", "Jonás", "Jon", "AT"), ("MIC", "Miqueas", "Mi", "AT"),
    ("NAH", "Nahúm", "Nah", "AT"), ("HAB", "Habacuc", "Hab", "AT"), ("ZEP", "Sofonías", "Sof", "AT"),
    ("HAG", "Hageo", "Hag", "AT"), ("ZEC", "Zacarías", "Zac", "AT"), ("MAL", "Malaquías", "Mal", "AT"),
    ("MAT", "Mateo", "Mt", "NT"), ("MAR", "Marcos", "Mc", "NT"), ("LUK", "Lucas", "Lc", "NT"),
    ("JOH", "Juan", "Jn", "NT"), ("ACT", "Hechos", "Hch", "NT"), ("ROM", "Romanos", "Ro", "NT"),
    ("1CO", "1 Corintios", "1 Co", "NT"), ("2CO", "2 Corintios", "2 Co", "NT"), ("GAL", "Gálatas", "Gá", "NT"),
    ("EPH", "Efesios", "Ef", "NT"), ("PHI", "Filipenses", "Flp", "NT"), ("COL", "Colosenses", "Col", "NT"),
    ("1TH", "1 Tesalonicenses", "1 Ts", "NT"), ("2TH", "2 Tesalonicenses", "2 Ts", "NT"),
    ("1TI", "1 Timoteo", "1 Ti", "NT"), ("2TI", "2 Timoteo", "2 Ti", "NT"), ("TIT", "Tito", "Tit", "NT"),
    ("PHM", "Filemón", "Flm", "NT"), ("HEB", "Hebreos", "Heb", "NT"), ("JAM", "Santiago", "Stg", "NT"),
    ("1PE", "1 Pedro", "1 P", "NT"), ("2PE", "2 Pedro", "2 P", "NT"), ("1JO", "1 Juan", "1 Jn", "NT"),
    ("2JO", "2 Juan", "2 Jn", "NT"), ("3JO", "3 Juan", "3 Jn", "NT"), ("JUD", "Judas", "Jud", "NT"),
    ("REV", "Apocalipsis", "Ap", "NT"),
]


def main(src: str, out: str) -> None:
    out_dir = Path(out)
    out_dir.mkdir(parents=True, exist_ok=True)
    books: "OrderedDict[str, OrderedDict[int, list]]" = OrderedDict()
    for line in Path(src).read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if not line:
            continue
        parts = line.split(" ", 2)
        if len(parts) < 3 or not parts[2].strip():
            continue  # versículo vacío (algunas traducciones los omiten)
        code, ref, text = parts
        chapter, verse = ref.split(":")
        books.setdefault(code, OrderedDict()).setdefault(int(chapter), []).append([int(verse), text.strip()])

    index = []
    for code, name, abbr, testament in LIBROS:
        chapters = books.get(code)
        if not chapters:
            raise SystemExit(f"Falta el libro {code}")
        max_ch = max(chapters)
        data = {"id": code, "capitulos": [chapters.get(c, []) for c in range(1, max_ch + 1)]}
        (out_dir / f"{code}.json").write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
        index.append({"id": code, "nombre": name, "abrev": abbr, "testamento": testament, "capitulos": max_ch})
    (out_dir / "libros.json").write_text(json.dumps(index, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"{len(index)} libros, {sum(len(v) for b in books.values() for v in b.values())} versículos")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
