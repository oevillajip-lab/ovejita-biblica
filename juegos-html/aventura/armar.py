import json, os
r = open('recursos.json').read()
js = open('juego.js').read()
html = open('plantilla.html').read().replace('/*ICONO*/', open('icono.txt').read()).replace('/*JUEGO*/', js).replace('/*RECURSOS*/', r.replace('</', '<\\/'))
open('aventura.html', 'w').write(html)
print('aventura.html', os.path.getsize('aventura.html') // 1024, 'KB')
