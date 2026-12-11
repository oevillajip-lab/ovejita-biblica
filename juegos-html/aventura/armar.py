import json, os
r = open('recursos.json').read()
js = open('juego.js').read()
html = open('plantilla.html').read().replace('/*ICONO*/', open('icono.txt').read()).replace('/*CRUCETA*/', open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'base', 'cruceta.js')).read()).replace('/*JUEGO*/', js).replace('/*RECURSOS*/', r.replace('</', '<\\/'))
open('aventura.html', 'w').write(html)
print('aventura.html', os.path.getsize('aventura.html') // 1024, 'KB')
