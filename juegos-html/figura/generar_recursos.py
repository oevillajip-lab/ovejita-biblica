# Deja en recursos.json todas las figuras (animales a-*.webp y personas
# p-*.webp) que lista juegos.json → figura (animales, personas). Se corre al
# cambiar esas listas, antes de armar el juego (armar.py figura --carpeta figura).
import json
d = json.load(open('/home/claude/ovejita-biblica/contenido/recursos/assets/juegos/juegos.json'))['figura']
v = ['assets/juegos/figura/a-' + k + '.webp' for k in d['animales']]
v += ['assets/juegos/figura/p-' + k + '.webp' for k in d['personas']]
r = json.load(open('recursos.json'))
r['dibujos'] = sorted(set(v))
json.dump(r, open('recursos.json', 'w'), ensure_ascii=False, indent=1)
print(len(r['dibujos']), 'dibujos')
