// Versión web de app/lib/games/web/juego_web.dart (ver web_app/LEEME.md).
import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;

import 'package:web/web.dart' as web;

import '../../core/app_scope.dart';
import '../../core/config/remote_config.dart';
import '../../core/errores/errores.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/modules/game_module.dart';
import '../../core/resources/recursos.dart';
import '../../core/sound/sonidos.dart';
import '../../core/sound/vibrar.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../comun/game_kit.dart';
import '../comun/juntables.dart';
import '../comun/marcador.dart';
import '../comun/partida.dart';
import '../mas_juegos.dart';

part 'partes/puente.dart';

/// Los juegos web del servidor: cada fila de `games` con `config.web` es un
/// minijuego más, con su tarjeta, niveles, puntaje, ranking y premios, sin
/// compilar. Sus archivos viven en `contenido/recursos/assets/juegos_web/<id>/`
/// (index.html y lo que use). Ver docs/juegos-web.md.
List<GameModule> juegosWeb(RemoteConfig config) => [
  for (final e in config.games.values)
    if (e.config['web'] case final Map<String, dynamic> web)
      LevelGameModule(
        id: e.id,
        displayName: _texto(web['nombre']) ?? e.nombre ?? e.id,
        description: _texto(web['descripcion']) ?? '',
        cover: _texto(web['portada']) ?? e.portada,
        horizontal: web['horizontal'] == true,
        // Tienda de mejoras en la entrada (por ahora, la piedra de la honda).
        shop: web['tienda'] == 'piedra',
        // Se abre por el catálogo, como en todos lados.
      ),
];

/// Las direcciones del servidor de todo lo que usa el juego web [id] (sus
/// archivos y los dibujos de la app). null si el juego no está publicado.
Map<String, String>? _mapaJuego(
  String id,
  Map<String, dynamic> web, {
  List<String> extras = const [],
}) {
  final r = Recursos.instance;
  final base = 'assets/juegos_web/$id/';
  final propias = r.clavesDe('juego-$id');
  if (!propias.contains('${base}index.html')) return null;
  return {
    for (final c in [
      ...propias,
      for (final c in (web['usa'] as List? ?? const []))
        if (c is String) c,
      ...extras,
    ])
      c: ?r.url(c),
  };
}

/// En la web el juego se pide al servidor al abrirlo: listo si está
/// publicado.
Future<bool> prepararJuegoWeb(
  RemoteConfig config,
  String id, {
  List<String> extras = const [],
}) async {
  final web = config.games[id]?.config['web'];
  if (web is! Map<String, dynamic>) return false;
  return _mapaJuego(id, web, extras: extras) != null;
}

/// En la web no se bajan por adelantado (lo guarda el navegador al jugar).
Future<void> prepararJuegosWeb(RemoteConfig config) async {}

/// El ayudante del navegador que entrega los archivos de los juegos
/// (web/juegos/sw.js), registrado una vez.
Future<web.ServiceWorker?>? _ayudante;

Future<web.ServiceWorker?> _registrarAyudante() async {
  final sw = web.window.navigator.serviceWorker;
  final reg = await sw
      .register('juegos/sw.js'.toJS, web.RegistrationOptions(scope: 'juegos/'))
      .toDart;
  for (var i = 0; i < 100; i++) {
    final activo = reg.active;
    if (activo != null) return activo;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  return null;
}

/// Le pasa al ayudante la lista de direcciones y espera que la guarde.
Future<bool> _pasarMapa(Map<String, String> mapa) async {
  final sw = await (_ayudante ??= _registrarAyudante());
  if (sw == null) return false;
  final canal = web.MessageChannel();
  final listo = Completer<bool>();
  canal.port1.onmessage = ((web.MessageEvent _) {
    if (!listo.isCompleted) listo.complete(true);
  }).toJS;
  sw.postMessage({'mapa': mapa}.jsify(), [canal.port2].toJS);
  return listo.future.timeout(
    const Duration(seconds: 5),
    onTimeout: () => false,
  );
}

/// El juego adentro de la página: lo que la app le dice se corre en él.
class _Marco {
  _Marco(this.iframe);

  final web.HTMLIFrameElement iframe;

  Future<void> runJavaScript(String js) async {
    final ventana = iframe.contentWindow;
    if (ventana == null) return;
    (ventana as JSObject).callMethod('eval'.toJS, js.toJS);
  }
}

int _marcos = 0;

String? _texto(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

/// Un juego web dentro de la app: lo baja (la primera vez), lo abre y lo
/// conecta con la app (puntos, sonidos, fin de la partida).
class JuegoWeb extends StatefulWidget {
  const JuegoWeb({
    super.key,
    required this.id,
    required this.ajustes,
    required this.partida,
    this.pantallaCompleta = false,
  });

  final String id;

  /// Ocupa toda la pantalla (sin la barra de arriba): lleva su botón de
  /// salir.
  final bool pantallaCompleta;

  /// `games.config.web` del servidor.
  final Map<String, dynamic> ajustes;

  /// Modo, edad, nivel y cómo termina (minijuego, desafío o parada).
  final Partida partida;

  @override
  State<JuegoWeb> createState() => _JuegoWebState();
}

enum _Etapa { bajando, jugando, fallo }

class _JuegoWebState extends State<JuegoWeb> {
  _Etapa _etapa = _Etapa.bajando;
  double _avance = 0;
  _Marco? _web;
  String? _vista;
  bool _iniciado = false;
  bool _termino = false;
  JSFunction? _oyente;

  @override
  void initState() {
    super.initState();
    unawaited(_abrir());
  }

  @override
  void dispose() {
    final oyente = _oyente;
    if (oyente != null) {
      web.window.removeEventListener('message', oyente);
    }
    super.dispose();
  }

  Future<void> _abrir() async {
    setState(() {
      _etapa = _Etapa.bajando;
      _avance = 0;
    });
    await Recursos.instance.iniciar();
    final mapa = _mapaJuego(
      widget.id,
      widget.ajustes,
      extras: widget.partida.extras,
    );
    var listo = false;
    if (mapa != null) {
      try {
        listo = await _pasarMapa(mapa);
      } catch (fallo, pila) {
        Errores.anotar(fallo, pila, 'juego_web.ayudante');
      }
    }
    if (!mounted) return;
    if (!listo) {
      setState(() => _etapa = _Etapa.fallo);
      return;
    }
    final iframe = web.HTMLIFrameElement()
      ..src =
          'juegos/${widget.id}/index.html?v=${DateTime.now().millisecondsSinceEpoch}'
      ..allow = 'autoplay; fullscreen'
      ..style.border = 'none'
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.background = 'transparent';
    iframe.onload = ((web.Event _) => _iniciar()).toJS;
    final vista = 'ovi-juego-${widget.id}-${_marcos++}';
    ui_web.platformViewRegistry.registerViewFactory(vista, (int _) => iframe);
    final oyente = ((web.MessageEvent e) {
      if (e.source != iframe.contentWindow) return;
      final datos = e.data.dartify();
      if (datos is Map && datos['oviApp'] is String) {
        _recibir(datos['oviApp'] as String);
      }
    }).toJS;
    _oyente = oyente;
    web.window.addEventListener('message', oyente);
    setState(() {
      _web = _Marco(iframe);
      _vista = vista;
      _avance = 1;
      _etapa = _Etapa.jugando;
    });
  }

  Widget _juego() => HtmlElementView(viewType: _vista!);

  @override
  Widget build(BuildContext context) => switch (_etapa) {
    _Etapa.jugando =>
      widget.pantallaCompleta
          ? Stack(
              children: [
                Positioned.fill(child: _juego()),
                Positioned(
                  right: 10,
                  top: 8,
                  child: BotonServidor(
                    id: 'juego_web.salir',
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.35),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            )
          : _juego(),
    _Etapa.bajando => Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 240,
              child: LinearProgressIndicator(
                value: _avance > 0 ? _avance : null,
                minHeight: 10,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              Interfaz.t('juego_web.preparando', 'Preparando el juego…'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: TextoFondo.fuerte(context),
              ),
            ),
          ],
        ),
      ),
    ),
    _Etapa.fallo => Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              Interfaz.t(
                'juego_web.sin_bajar',
                'No se pudo bajar el juego. Conéctate a internet y vuelve a '
                    'intentarlo: después queda guardado para jugar sin '
                    'conexión.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: TextoFondo.fuerte(context),
              ),
            ),
            const SizedBox(height: 16),
            AppButton(
              id: 'juego_web.reintentar',
              label: Interfaz.t('juego_web.reintentar', 'Reintentar'),
              color: PlayfulColors.green,
              compact: true,
              onPressed: _abrir,
            ),
          ],
        ),
      ),
    ),
  };
}
