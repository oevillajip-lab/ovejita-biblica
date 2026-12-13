# Deja en recursos.json los fondos y los personajes de todas las escenas para
# armar (contenido/recursos/assets/juegos/juegos.json → escenas_para_armar).
# Se corre cuando se suma una escena, antes de armar el juego
# (armar.py escena --carpeta escena).
import json
d = json.load(open('/home/claude/ovejita-biblica/contenido/recursos/assets/juegos/juegos.json'))
claves = set()
for e in d['escenas_para_armar'].values():
    claves.add(e['fondo'])
    for l in e['lugares']:
        claves.add('assets/personajes/' + l[0] + '.png')
r = json.load(open('recursos.json'))
r['dibujos'] = sorted(claves)
json.dump(r, open('recursos.json', 'w'), ensure_ascii=False, indent=1)
print(len(claves), 'dibujos')
