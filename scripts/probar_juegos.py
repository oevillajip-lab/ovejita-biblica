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


def firma(ruta):
    """Miniatura en COLOR de 32x32, con el fondo transparente en blanco.

    En color a propósito: la oveja crema y la oveja gris son el mismo dibujo
    pintado distinto, y en gris darían iguales.
    """
    from PIL import Image
    im = Image.open(ruta)
    if im.mode in ('RGBA', 'LA', 'P'):
        im = im.convert('RGBA')
        fondo = Image.new('RGBA', im.size, (255, 255, 255, 255))
        im = Image.alpha_composite(fondo, im)
    return im.convert('RGB').resize((32, 32)).tobytes()


# Cuánto pueden diferir dos dibujos para considerarlos el mismo. Medido sobre
# los que hay: el duplicado de verdad (el maná, que está guardado como dibujo
# del juego y como ícono, en dos tamaños) da 0,04. Los parecidos legítimos
# —la oveja crema contra la gris, la ovejita con distintas caras, el arca en
# etapas, el bloque entero contra el agrietado— van de 9,5 a 13. El corte va
# en el medio, bien lejos de los dos.
TOPE_IGUALES = 2.0


def dibujos_repetidos(propios):
    """El mismo dibujo dos veces en el mazo de un juego que ELIGE.

    Pasó en memoria: el maná está guardado como dibujo del juego y como ícono
    de la app, en dos tamaños. Mientras memoria elegía sobre R.img, que trae
    los íconos, podían salir los dos: cuatro cartas iguales repartidas en dos
    parejas, así que dos cartas iguales no se aceptaban como pareja.

    Devuelve los pares repetidos y los dibujos declarados que no están.
    """
    firmas = {}
    faltan = []
    iguales = []
    # La misma ruta anotada dos veces: el dibujo saldría dos veces aunque no
    # haya dos archivos. Va aparte porque más abajo se compara por ruta y una
    # repetida se pisaría a sí misma.
    vistas = set()
    for k in propios:
        if k in vistas:
            iguales.append((k, k))
        vistas.add(k)
    for k in propios:
        ruta = os.path.join(RAIZ, k)
        if not os.path.exists(ruta):
            # No se saltea en silencio: un dibujo declarado que no está es un
            # error, y además quedaría sin comparar.
            faltan.append(k)
            continue
        firmas[k] = firma(ruta)
    claves = list(firmas)
    for i, a in enumerate(claves):
        for b in claves[i + 1:]:
            dif = sum(abs(x - y) for x, y in zip(firmas[a], firmas[b])) / len(firmas[a])
            if dif < TOPE_IGUALES:
                iguales.append((a, b))
    return iguales, faltan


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
            # Solo para los que ELIGEN un dibujo sobre esa lista (memoria
            # reparte cartas, el rompecabezas arma una escena): ahí dos
            # dibujos iguales rompen el juego. Los demás la usan para cargar
            # y listo, y tener el mismo dibujo en dos carpetas no les cambia
            # nada: Atrapar, por ejemplo, saca lo bueno y lo malo del
            # servidor, no de acá.
            # Solo donde el jugador tiene que distinguir un dibujo de otro.
            # Cada juego lo declara en su recursos.json con
            # «dibujos_distintos», y además se toma por dado en los que
            # eligen sobre R.propios. Los demás no entran: Atrapar tiene el
            # maná en dos carpetas, pero saca lo bueno y lo malo del
            # servidor, y eso no se mezcla.
            declara_distintos = False
            f_conf = os.path.join(FUENTES, fuente or '', 'recursos.json')
            if fuente and os.path.exists(f_conf):
                declara_distintos = bool(
                    json.load(open(f_conf, encoding='utf-8')).get('dibujos_distintos'))
            iguales, sin_archivo = (dibujos_repetidos(propios)
                                    if declara_distintos or '= R.propios' in html
                                    else ([], []))
            for a_k, b_k in iguales:
                fallos.append('tiene el mismo dibujo dos veces: '
                              + a_k.split('/')[-1] + ' y ' + b_k.split('/')[-1]
                              + ' (' + a_k + ' / ' + b_k + ')')
            if sin_archivo:
                fallos.append('declara dibujos que no están: ' + ', '.join(sin_archivo[:3]))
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
