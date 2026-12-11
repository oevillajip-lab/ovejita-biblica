# Junta los dibujos y sonidos de la aventura en recursos.json (data URIs).
import base64, io, json, os, sys
from PIL import Image
R = '/home/claude/ovejita-biblica/contenido/recursos/'
A = '/home/claude/ovejita-biblica/app/'
jj = json.load(open(R + 'assets/juegos/juegos.json'))
av = jj['aventura']
imgs = set()
for o in av['objetos'].values():
    d = o.get('dibujo', '')
    if d and not d.startswith(('icono:', 'codigo:')):
        imgs.add(f'assets/juegos/{d}.png')
for n in av['niveles']:
    for k in ('fondo', 'franja'):
        if n.get(k):
            imgs.add(n[k])
lado = 'assets/juegos/lado/'
for f in os.listdir(R + lado):
    if f.endswith('.png'):
        imgs.add(lado + f)
# Íconos del tablero: los mismos dibujos de la app que usan todos los juegos.
for k in ('corazon', 'espiga', 'puntos', 'reloj'):
    imgs.add(json.load(open('/home/claude/phaser_ovi/base/iconos.json'))[k])
out = {'img': {}, 'snd': {}, 'tam': {}}
# Ícono de la pantalla de carga (va aparte, liviano, para mostrarse enseguida).
ic = Image.open(R + 'assets/juegos/carrera/ovejita/saltar.png').convert('RGBA')
ic.thumbnail((160, 160))
bi = io.BytesIO(); ic.save(bi, 'WEBP', quality=85)
open('icono.txt', 'w').write('data:image/webp;base64,' + base64.b64encode(bi.getvalue()).decode())
for k in sorted(imgs):
    im = Image.open(R + k)
    im = im.convert('RGBA')
    w, h = im.size
    out['tam'][k] = [w, h]
    grande = '/fondos/' in k or '/viaje/' in k or 'fondo-' in k
    # Los objetos se recortan al dibujo (sin margen transparente): así se
    # apoyan justo sobre el suelo.
    if not grande and '/lado/' not in k:
        caja = im.getchannel('A').point(lambda v: 255 if v > 24 else 0).getbbox()
        if caja:
            im = im.crop(caja)
            w, h = im.size
    tope = 720 if grande else 360
    if max(w, h) > tope:
        s = tope / max(w, h)
        im = im.resize((max(1, round(w * s)), max(1, round(h * s))), Image.LANCZOS)
    b = io.BytesIO()
    im.save(b, 'WEBP', quality=78 if grande else 85, method=4)
    out['img'][k] = 'data:image/webp;base64,' + base64.b64encode(b.getvalue()).decode()
snd = json.load(open(R + 'assets/sonidos/sonidos.json'))['eventos']
for e in ['salto', 'pasos', 'rebote', 'herida', 'tuf', 'ganar', 'perder', 'estrella', 'comer', 'perfecto', 'espiga', 'moneda']:
    v = snd[e]
    a = v['archivo']
    p = next(x for x in (R + 'assets/sonidos/' + a, A + 'assets/sonidos/' + a) if os.path.exists(x))
    out['snd'][e] = {'vol': v.get('volumen', 1), 'vel': v.get('velocidad', 1),
                     'src': 'data:audio/ogg;base64,' + base64.b64encode(open(p, 'rb').read()).decode()}
out['rig'] = json.load(open(R + lado + 'rig.json'))
out['aventura'] = av
json.dump(out, open('recursos.json', 'w'), ensure_ascii=False)
print(len(out['img']), 'dibujos', len(out['snd']), 'sonidos', os.path.getsize('recursos.json') // 1024, 'KB')
