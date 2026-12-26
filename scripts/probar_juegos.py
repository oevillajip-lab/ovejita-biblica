#!/usr/bin/env python3
"""Abre cada juego HTML en un navegador de verdad y corta si algo está mal.

Esto existe porque los juegos fallaban en silencio: el rompecabezas repartía
candados y espigas en vez de escenas, y la sopa se quedaba colgada en la
carga. Ninguna de las dos cosas tira un error: el juego arranca, no se rompe
nada, y el único que se entera es el que está jugando.

Por cada juego arma la carpeta como la sirve la app (app/<ruta> apunta a la
raíz del contenido), lo abre, lo hace empezar y mira:

  · que no haya errores de JavaScript ni archivos que falten (404);
  · que los dibujos propios del juego sean suyos, sin íconos de la app
    colados adentro (fue justo lo que pasó);
  · que llegue a la portada y se pueda empezar;
  · que lo que se ve no esté en blanco ni congelado.

Uso:  python3 -I scripts/probar_juegos.py [juego ...]
"""
import http.server
import json
import os
import re
import socketserver
import sys
import threading

AQUI = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAIZ = os.path.join(AQUI, 'contenido', 'recursos')
WEB = os.path.join(RAIZ, 'assets', 'juegos_web')
FUENTES = os.path.join(AQUI, 'juegos-html')

# Se le da tiempo a la carga: en el celular es más lento, pero si no llegó
# acá es que no llega nunca.
ESPERA_CARGA = 2500
ESPERA_JUEGO = 2500


class Mano(http.server.SimpleHTTPRequestHandler):
    """Sirve el contenido como la app: app/<ruta> es la raíz del contenido."""

    def translate_path(self, path):
        p = path.split('?')[0].split('#')[0]
        p = re.sub(r'^/assets/juegos_web/[^/]+/app/', '/', p)
        return os.path.join(RAIZ, p.lstrip('/'))

    def log_message(self, *a):
        pass


def servidor():
    socketserver.TCPServer.allow_reuse_address = True
    s = socketserver.TCPServer(('127.0.0.1', 0), Mano)
    threading.Thread(target=s.serve_forever, daemon=True).start()
    return s, s.server_address[1]


def pantalla_viva(pagina):
    """True si lo que se ve tiene dibujo: no es un color plano ni está vacío.

    Una pantalla congelada o en blanco es un fallo que no tira error, así que
    se mira la imagen misma.
    """
    import io

    from PIL import Image
    im = Image.open(io.BytesIO(pagina.screenshot())).convert('RGB')
    chicos = im.resize((40, 80))
    colores = {chicos.getpixel((x, y)) for x in range(40) for y in range(80)}
    return len(colores) > 12


def mirar(nav, juego, puerto):
    """Devuelve la lista de fallos del juego (vacía si está todo bien)."""
    # Se abre parado; si el juego es acostado lo dice él mismo (body.acostado)
    # y se gira la pantalla. Así no hay que saber de antemano cuál es cuál.
    pagina = nav.new_page(viewport={'width': 412, 'height': 915})
    fallos, consola, faltan = [], [], []
    pagina.on('pageerror', lambda e: consola.append(str(e)))
    pagina.on('console', lambda m: consola.append(m.text) if m.type == 'error' else None)
    pagina.on('response', lambda r: faltan.append(r.url) if r.status >= 400 else None)
    try:
        pagina.goto(f'http://127.0.0.1:{puerto}/assets/juegos_web/{juego}/index.html',
                    wait_until='load', timeout=20000)
# Un juego acostado en una pantalla parada tapa todo con un «girá el
        # teléfono». Cada plantilla lo marca a su manera (body.acostado en la
        # base, una capa #girar en La gran aventura), así que se miran las dos.
        acostado = pagina.evaluate("""() => document.body.classList.contains('acostado')
            || [...document.querySelectorAll('[id*=girar]')].some(
                 (e) => e.getBoundingClientRect().width > 0
                        && getComputedStyle(e).display !== 'none')""")
        if acostado:
            pagina.set_viewport_size({'width': 915, 'height': 412})
            pagina.wait_for_timeout(400)
        pagina.wait_for_timeout(ESPERA_CARGA)

        # Los dibujos del juego son suyos: R.img trae además los íconos de la
        # app para dibujarlos, y un juego que ELIGE no puede elegir ahí.
        # Se mira el HTML PUBLICADO, no cómo se armó: La gran aventura se arma
        # por otro camino y así igual queda cubierta.
        html = open(os.path.join(WEB, juego, 'index.html'), encoding='utf-8').read()
        lineas = html.split('\n')
        for i, linea in enumerate(lineas):
            if not re.search(r'Object\.(keys|values)\(R\.img\)(?!\.length)', linea):
                continue
            # «recorre-todo:» en la línea o justo arriba lo declara a propósito
            # (la base ajusta la nitidez de todas las texturas).
            if any('recorre-todo:' in x for x in lineas[max(0, i - 3):i + 1]):
                continue
            fallos.append('elige dibujos sobre R.img, que trae los íconos '
                          'de la app; para elegir va R.propios')
            break
        # Los que eligen llevan sus dibujos aparte: que sean suyos de verdad.
        propios = pagina.evaluate(
            "() => (typeof Ovi !== 'undefined' && Ovi.R && Ovi.R.propios) || null")
        fuente = pagina.evaluate(
            "() => (typeof Ovi !== 'undefined' && Ovi.R && Ovi.R.juego) || null")
        if propios is not None:
            if not propios:
                fallos.append('se quedó sin dibujos propios')
            # Exacto: lo publicado tiene que ser lo que el juego declara, ni
            # uno más. Así se ve enseguida si algo le agregó dibujos solo.
            f_conf = os.path.join(FUENTES, fuente or '', 'recursos.json')
            if fuente and os.path.exists(f_conf):
                declara = json.load(open(f_conf, encoding='utf-8')).get('dibujos', [])
                de_mas = [k for k in propios if k not in declara]
                if de_mas:
                    fallos.append(f'le metieron dibujos que no declara: {de_mas[:3]}')

        if not pantalla_viva(pagina):
            fallos.append('la portada se ve vacía o en un solo color')

        # Empezar: el botón dice «¡A jugar!» en todos.
        empezo = False
        for donde in ('#jugar', 'text=/a jugar/i'):
            try:
                pagina.locator(donde).first.click(timeout=4000)
            except Exception:
                continue
            empezo = True
            break
        if not empezo:
            fallos.append('no se encontró el botón para empezar')
        else:
            pagina.wait_for_timeout(ESPERA_JUEGO)
            if not pantalla_viva(pagina):
                fallos.append('empezó pero la pantalla quedó vacía o congelada')

        if consola:
            fallos.append('errores de JavaScript: ' + ' · '.join(dict.fromkeys(consola))[:300])
        if faltan:
            cortos = [u.split('/')[-1] for u in dict.fromkeys(faltan)]
            fallos.append(f'archivos que no están ({len(cortos)}): {cortos[:4]}')
    except Exception as e:
        fallos.append(f'no se pudo abrir: {type(e).__name__}: {e}')
    finally:
        pagina.close()
    return fallos


def main():
    from playwright.sync_api import sync_playwright
    pedidos = sys.argv[1:]
    juegos = sorted(d for d in os.listdir(WEB)
                    if os.path.isdir(os.path.join(WEB, d)) and not d.startswith('_')
                    and os.path.exists(os.path.join(WEB, d, 'index.html')))
    if pedidos:
        falta = [j for j in pedidos if j not in juegos]
        if falta:
            sys.exit(f'No están armados: {", ".join(falta)}')
        juegos = pedidos

    s, puerto = servidor()
    malos = {}
    try:
        with sync_playwright() as pw:
            nav = pw.chromium.launch()
            for j in juegos:
                fallos = mirar(nav, j, puerto)
                print(('  BIEN  ' if not fallos else '  MAL   ') + j, flush=True)
                for f in fallos:
                    print('          ' + f, flush=True)
                if fallos:
                    malos[j] = fallos
            nav.close()
    finally:
        s.shutdown()

    print(f'\n{len(juegos) - len(malos)} de {len(juegos)} juegos andan.')
    if malos:
        sys.exit(f'JUEGOS CON FALLAS: {", ".join(sorted(malos))}')
    print('Todos los juegos abren, empiezan y usan sus propios dibujos.')


if __name__ == '__main__':
    main()
