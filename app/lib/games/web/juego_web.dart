import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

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
import 'servidor_local.dart';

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

/// Baja y arma la carpeta del juego web [id] (la página y los dibujos de la
/// app que usa). null si el juego nunca se pudo bajar. Con [esperar] espera
/// las versiones nuevas (preparar por detrás); si no, abre con lo que haya.
Future<String?> _armarJuego(
  String id,
  Map<String, dynamic> web, {
  List<String> extras = const [],
  void Function(double avance)? alAvanzar,
  bool esperar = false,
}) async {
  final base = 'assets/juegos_web/$id/';
  if (!Recursos.instance.clavesDe('juego-$id').contains('${base}index.html')) {
    return null;
  }
  return Recursos.instance.armarCarpeta(
    'juego-$id',
    base: base,
    extras: [
      for (final c in (web['usa'] as List? ?? const []))
        if (c is String) c,
      ...extras,
    ],
    alAvanzar: alAvanzar,
    esperar: esperar,
  );
}

/// Deja lista la carpeta del juego web [id] (con los dibujos [extras]) antes
/// de abrirlo: un desafío la prepara antes de que corra el reloj. false si
/// no se pudo (sin conexión y nunca bajado).
Future<bool> prepararJuegoWeb(
  RemoteConfig config,
  String id, {
  List<String> extras = const [],
}) async {
  final web = config.games[id]?.config['web'];
  if (web is! Map<String, dynamic>) return false;
  return await _armarJuego(id, web, extras: extras) != null;
}

/// Deja bajados todos los juegos web, de a uno y por detrás, apenas hay
/// conexión: después se juegan sin internet.
Future<void> prepararJuegosWeb(RemoteConfig config) async {
  for (final e in config.games.values) {
    if (e.config['web'] case final Map<String, dynamic> web) {
      await _armarJuego(e.id, web, esperar: true);
    }
  }
}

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
  WebViewController? _web;
  bool _iniciado = false;
  bool _termino = false;

  @override
  void initState() {
    super.initState();
    unawaited(_abrir());
  }

  Future<void> _abrir() async {
    setState(() {
      _etapa = _Etapa.bajando;
      _avance = 0;
    });
    final carpeta = await _armarJuego(
      widget.id,
      widget.ajustes,
      extras: widget.partida.extras,
      alAvanzar: (a) {
        if (mounted) setState(() => _avance = a);
      },
    );
    if (!mounted) return;
    if (carpeta == null) {
      setState(() => _etapa = _Etapa.fallo);
      return;
    }
    final web = WebViewController();
    await web.setJavaScriptMode(JavaScriptMode.unrestricted);
    await web.setBackgroundColor(Colors.transparent);
    await web.addJavaScriptChannel(
      'OviApp',
      onMessageReceived: (m) => _recibir(m.message),
    );
    await web.setNavigationDelegate(
      NavigationDelegate(
        // Todo corre adentro, desde los archivos del teléfono: ningún enlace
        // abre una página de afuera.
        onNavigationRequest: (pedido) =>
            pedido.url.startsWith('file:') ||
                pedido.url.startsWith('about:') ||
                ServidorJuegos.instancia.esPropia(pedido.url)
            ? NavigationDecision.navigate
            : NavigationDecision.prevent,
        onPageFinished: (_) => _iniciar(),
        onWebResourceError: (e) => Errores.anotar(
          'juego web ${widget.id}: ${e.errorCode} ${e.description}',
          StackTrace.current,
          'juego_web.recurso',
        ),
      ),
    );
    // Servido desde el mismo teléfono (así dibuja con la placa de video); si
    // el servidor no abrió, como archivo.
    final url = await ServidorJuegos.instancia.direccion(widget.id, carpeta);
    if (url != null) {
      await web.loadRequest(url);
    } else {
      await web.loadFile('$carpeta/index.html');
    }
    if (!mounted) return;
    setState(() {
      _web = web;
      _etapa = _Etapa.jugando;
    });
  }

  @override
  Widget build(BuildContext context) => switch (_etapa) {
    _Etapa.jugando =>
      widget.pantallaCompleta
          ? Stack(
              children: [
                Positioned.fill(child: WebViewWidget(controller: _web!)),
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
          : WebViewWidget(controller: _web!),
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
