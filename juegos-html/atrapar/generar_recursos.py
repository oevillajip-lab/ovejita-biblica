# Deja en recursos.json todos los dibujos que caen en las paradas de «atrapar»
# (buenos y malos, según contenido/recursos/assets/mapa/mapa.json). Se corre
# cuando se suman dibujos al mapa, antes de armar el juego
# (armar.py atrapar --carpeta atrapar).
import json
m = json.load(open('/home/claude/ovejita-biblica/contenido/recursos/assets/mapa/mapa.json'))
items = set()
def walk(o):
    if isinstance(o, dict):
        if o.get('tipo') == 'atrapar':
            for k in ('buenos', 'malos'):
                items.update(o.get(k, []))
        for v in o.values():
            walk(v)
    elif isinstance(o, list):
        for v in o:
            walk(v)
walk(m)
r = json.load(open('recursos.json'))
fijos = [d for d in r['dibujos'] if '/lado/' in d or '/fondos/' in d]
r['dibujos'] = fijos + sorted('assets/juegos/' + i + '.png' for i in items)
json.dump(r, open('recursos.json', 'w'), ensure_ascii=False, indent=1)
print(len(r['dibujos']), 'dibujos')
