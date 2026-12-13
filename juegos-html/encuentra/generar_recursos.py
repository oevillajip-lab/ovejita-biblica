# Deja en recursos.json todos los dibujos que puede usar «¿Dónde está la
# ovejita?» según contenido/recursos/assets/juegos/juegos.json → encuentra
# (escondites, animales, comida, personajes, fondos, ovejas). Se corre al
# cambiar esas listas, antes de armar el juego (armar.py encuentra --carpeta encuentra).
import json
d = json.load(open('/home/claude/ovejita-biblica/contenido/recursos/assets/juegos/juegos.json'))['encuentra']
v = ['assets/juegos/lado/ovejita-cabeza-feliz.png', 'assets/juegos/lado/ovejita-cabeza.png']
v += ['assets/juegos/mundo/' + k + '.png' for k in d['escondites'] + d['ovejas']]
v += ['assets/juegos/animales/' + k + '.png' for k in d['animales']]
v += ['assets/juegos/comida/' + k + '.png' for k in d['comida']]
v += ['assets/personajes/' + k + '.png' for k in d['personajes']]
v += d['fondos']
r = json.load(open('recursos.json'))
r['dibujos'] = sorted(set(v))
json.dump(r, open('recursos.json', 'w'), ensure_ascii=False, indent=1)
print(len(r['dibujos']), 'dibujos')
