# Deja en recursos.json todos los dibujos que usan las paradas de «elegir»
# (contenido/recursos/assets/mapa/mapa.json). Se corre cuando se suman
# dibujos al mapa, antes de armar el juego (armar.py elegir --carpeta elegir).
import json
m = json.load(open('/home/claude/ovejita-biblica/contenido/recursos/assets/mapa/mapa.json'))
items = set()
def walk(o):
    if isinstance(o, dict):
        if o.get('tipo') == 'elegir':
            for k in ('correctos', 'otros'):
                items.update(o.get(k, []))
        for v in o.values():
            walk(v)
    elif isinstance(o, list):
        for v in o:
            walk(v)
walk(m)
d = sorted('assets/juegos/' + i + '.png' for i in items) + ['assets/juegos/arca/completa.png']
r = json.load(open('recursos.json'))
r['dibujos'] = d
json.dump(r, open('recursos.json', 'w'), ensure_ascii=False, indent=1)
print(len(d), 'dibujos')
