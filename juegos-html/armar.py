# Arma un juego Phaser de Ovi en un solo HTML para probar suelto:
#   python3 armar.py pesca
# Junta la plantilla de la base, Phaser, ovi.js, el juego y sus recursos
# (dibujos recortados en WebP y sonidos de Ovi), todo adentro del archivo.
import base64, io, json, os, sys
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
R = '/home/claude/ovejita-biblica/contenido/recursos/'
APP = '/home/claude/ovejita-biblica/app/'
juego = sys.argv[1]
# --carpeta ID: arma el index.html para contenido/recursos/assets/juegos_web/ID/
# (Phaser compartido y dibujos de la app en app/<ruta>; los sonidos los toca la app).
CARPETA = sys.argv[3] if len(sys.argv) > 3 and sys.argv[2] == '--carpeta' else None
conf = json.load(open(os.path.join(AQUI, juego, 'recursos.json')))

# Íconos del tablero y los consejos: dibujos de la app (base/iconos.json),
# los mismos en todos los juegos.
ICONOS = json.load(open(os.path.join(AQUI, 'base', 'iconos.json')))
conf['dibujos'] = list(dict.fromkeys(conf['dibujos'] + list(ICONOS.values())))

out = {'img': {}, 'snd': {}}
for k in conf['dibujos']:
    im = Image.open(R + k if os.path.exists(R + k) else APP + k).convert('RGBA')
    fondo = '/fondos/' in k or '/fondo-' in k
    if not fondo:  # sin margen transparente: se apoyan bien
        caja = im.getchannel('A').point(lambda v: 255 if v > 24 else 0).getbbox()
        if caja:
            im = im.crop(caja)
    tope = conf.get('tope_fondo', 900) if fondo else conf.get('tope', 360)
    if k.startswith(('assets/iconos/boton-', 'assets/iconos/joy-')):
        tope = min(tope, 220)  # se ven a ~90 px: no hace falta más
    if max(im.size) > tope:
        s = tope / max(im.size)
        im = im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS)
    b = io.BytesIO()
    im.save(b, 'WEBP', quality=80 if fondo else 86, method=4)
    out['img'][k] = 'data:image/webp;base64,' + base64.b64encode(b.getvalue()).decode()

eventos = json.load(open(R + 'assets/sonidos/sonidos.json'))['eventos']
for e in conf['sonidos']:
    v = eventos[e]
    a = v['archivo']
    p = next(x for x in (R + 'assets/sonidos/' + a, APP + 'assets/sonidos/' + a) if os.path.exists(x))
    out['snd'][e] = {'vol': v.get('volumen', 1), 'vel': v.get('velocidad', 1),
                     'src': 'data:audio/ogg;base64,' + base64.b64encode(open(p, 'rb').read()).decode()}

# Datos del juego (juegos.json) y muñecos armados por partes (rig.json).
extra = {'iconos': ICONOS}
if conf.get('datos'):
    jj = json.load(open(R + 'assets/juegos/juegos.json'))
    extra['datos'] = {k: jj.get(k) for k in conf['datos']}
if conf.get('extra'):
    extra.update(conf['extra'])
if conf.get('rig'):
    extra['rig'] = json.load(open(R + conf['rig']))
out.update(extra)

ic = Image.open(R + conf['icono'] if os.path.exists(R + conf['icono']) else APP + conf['icono']).convert('RGBA')
ic.thumbnail((200, 200))
bi = io.BytesIO()
ic.save(bi, 'WEBP', quality=86)
icono = 'data:image/webp;base64,' + base64.b64encode(bi.getvalue()).decode()

if CARPETA:
    out = {'img': {k: 'app/' + k for k in conf['dibujos']}, 'snd': {}, **extra}
    icono = 'app/' + conf['icono']
html = open(os.path.join(AQUI, 'base', 'plantilla.html')).read()
# La letra de la app (Fredoka) para todo el juego, también el texto de Phaser.
FUENTE = 'assets/juegos_web/_comun/fredoka.woff'
fuente_url = ('app/' + FUENTE) if CARPETA else (
    'data:font/woff;base64,' + base64.b64encode(open(R + FUENTE, 'rb').read()).decode())
html = html.replace('/*FUENTE*/', "@font-face { font-family: 'Fredoka'; src: url('" + fuente_url
                    + "') format('woff'); font-weight: 300 700; font-display: block; }")
if CARPETA:
    html = html.replace('<script>/*PHASER*/</script>', '<script src="app/assets/juegos_web/_comun/phaser.min.js"></script>')
html = (html.replace('/*TITULO*/', conf['titulo'])
            .replace('/*ORIENTACION*/', 'acostado' if conf.get('acostado', True) else '')
            .replace('/*ICONO*/', icono)
            .replace('/*PHASER*/', '' if CARPETA else open(os.path.join(AQUI, 'package', 'dist', 'phaser-arcade-physics.min.js')).read().replace('</script', '<\\/script'))
            .replace('/*BASE*/', open(os.path.join(AQUI, 'base', 'cruceta.js')).read() + '\n' + open(os.path.join(AQUI, 'base', 'ovi.js')).read())
            .replace('/*JUEGO*/', open(os.path.join(AQUI, juego, 'juego.js')).read())
            .replace('/*RECURSOS*/', json.dumps(out, ensure_ascii=False).replace('</', '<\\/')))
dest = os.path.join(AQUI, juego, juego + '.html')
if CARPETA:
    d = R + 'assets/juegos_web/' + CARPETA
    os.makedirs(d, exist_ok=True)
    dest = d + '/index.html'
    usa = ['assets/juegos_web/_comun/phaser.min.js', 'assets/juegos_web/_comun/fredoka.woff'] + sorted(set(conf['dibujos'] + [conf['icono']]))
    json.dump(usa, open(os.path.join(AQUI, juego, 'usa.json'), 'w'), ensure_ascii=False)
    # Junto al juego: Contenido la copia a games.config.web.usa (lo que el
    # teléfono baja para este juego), así nunca falta un dibujo.
    json.dump(usa, open(d + '/usa.json', 'w'), ensure_ascii=False)
open(dest, 'w').write(html)
print(dest, os.path.getsize(dest) // 1024, 'KB')
