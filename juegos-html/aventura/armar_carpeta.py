# La gran aventura para subir al servidor: contenido/recursos/assets/juegos_web/viajera/
# Dibujos de la app en app/<ruta> (los copia la app, ver «usa»); los sonidos los toca la app.
import json, os
r = json.load(open('recursos.json'))
claves = sorted(r['img'].keys())
icono = 'assets/juegos/lado/ovejita-cabeza.png'
carpeta = {'img': {k: 'app/' + k for k in claves}, 'snd': {}, 'tam': r['tam'], 'rig': r['rig'], 'aventura': r['aventura']}
html = (open('plantilla.html').read()
        .replace('/*ICONO*/', 'app/' + icono)
        .replace('/*CRUCETA*/', open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'base', 'cruceta.js')).read()).replace('/*JUEGO*/', open('juego.js').read())
        .replace('/*RECURSOS*/', json.dumps(carpeta, ensure_ascii=False).replace('</', '<\\/')))
d = '/home/claude/ovejita-biblica/contenido/recursos/assets/juegos_web/viajera'
os.makedirs(d, exist_ok=True)
open(d + '/index.html', 'w').write(html)
json.dump(sorted(set(claves + [icono])), open('usa.json', 'w'), ensure_ascii=False)
print(d + '/index.html', os.path.getsize(d + '/index.html') // 1024, 'KB', len(claves), 'dibujos')
