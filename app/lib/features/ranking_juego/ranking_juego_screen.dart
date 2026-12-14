import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_scope.dart';
import '../../core/app_state.dart';
import '../../core/errores/errores.dart';
import '../../core/offline/copia_local.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/numeros.dart';
import '../../core/ui/player_avatar.dart';
import '../desafio/perfil_jugador_screen.dart';
import '../mascot/mascot_avatar.dart';
import '../../core/ui/icono_juego.dart';

part 'widgets/piezas.dart';

/// Ranking de un minijuego en mi categoría (los niños tienen el suyo): por
/// récord (lo más alto en una sola partida) o por total acumulado. La lista
/// entera, de arriba abajo, por páginas. Sin conexión no carga nada: avisa
/// que hace falta internet (los puntos se suman igual al volver).
class RankingJuegoScreen extends StatefulWidget {
  const RankingJuegoScreen({
    super.key,
    required this.juego,
    required this.nombre,
    this.portada,
  });

  /// Id del juego (el mismo del servidor).
  final String juego;
  final String nombre;

  /// Dibujo de la tarjeta del juego (en assets/juegos).
  final String? portada;

  /// Jugadores por página (la primera queda guardada en el teléfono).
  static const porPagina = 50;

  /// Dónde se guarda la primera página del ranking de [juego] ([tipo]:
  /// 'record' o 'total').
  static String claveCopia(String juego, String tipo) =>
      'ranking_juego:$juego:$tipo';

  /// Pide al servidor una página del ranking.
  static Future<Object?> pedir(
    SupabaseClient client,
    String juego,
    String tipo, {
    int desde = 0,
  }) => client.rpc<dynamic>(
    'ranking_juego',
    params: {
      'p_juego': juego,
      'p_tipo': tipo,
      'p_desde': desde,
      'p_cuantos': porPagina,
    },
  );

  @override
  State<RankingJuegoScreen> createState() => _RankingJuegoScreenState();
}

class _Pagina {
  _Pagina(this.cuantos, this.filas, this.yo, {this.guardada = false});

  final int cuantos;
  final List<Map<String, dynamic>> filas;
  final Map<String, dynamic>? yo;

  /// Es la copia de la última vez (sin conexión).
  final bool guardada;
}

class _RankingJuegoScreenState extends State<RankingJuegoScreen> {
  /// 'record' o 'total'.
  String _tipo = 'record';
  final _datos = <String, _Pagina>{};
  bool _cargando = false;
  bool _sinConexion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_datos.isEmpty && !_cargando) unawaited(_cargar());
  }

  Future<void> _cargar({bool mas = false}) async {
    final app = AppScope.of(context);
    final tipo = _tipo;
    final antes = mas ? _datos[tipo] : null;
    setState(() {
      _cargando = true;
      _sinConexion = false;
    });
    // Si la app se cree sin conexión, primero se prueba de verdad.
    await app.enLinea();
    if (!mounted) return;
    Future<Object?> pedir() => RankingJuegoScreen.pedir(
      app.client,
      widget.juego,
      tipo,
      desde: antes?.filas.length ?? 0,
    );
    // La primera página queda guardada en el teléfono: sin conexión se ve
    // el ranking de la última vez (los puntos nuevos se suman al volver).
    final copia = antes == null
        ? await CopiaLocal.traer(
            app,
            RankingJuegoScreen.claveCopia(widget.juego, tipo),
            pedir,
          )
        : await _siguientePagina(pedir);
    if (!mounted) return;
    if (copia?.datos case final Map<dynamic, dynamic> m) {
      final filas = [
        for (final f in m['lista'] as List? ?? const [])
          Map<String, dynamic>.from(f as Map),
      ];
      _datos[tipo] = _Pagina(
        (m['cuantos'] as num?)?.toInt() ?? 0,
        [...?antes?.filas, ...filas],
        m['yo'] is Map ? Map<String, dynamic>.from(m['yo'] as Map) : null,
        guardada: copia!.guardada,
      );
    } else {
      _sinConexion = true;
    }
    setState(() => _cargando = false);
  }

  /// «Ver más» solo con conexión (lo guardado es la primera página).
  Future<Copia?> _siguientePagina(Future<Object?> Function() pedir) async {
    try {
      return Copia(await pedir(), guardada: false);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'ranking_juego.ver_mas');
      return null;
    }
  }

  void _cambiar(String tipo) {
    if (tipo == _tipo) return;
    setState(() => _tipo = tipo);
    if (!_datos.containsKey(tipo)) unawaited(_cargar());
  }

  Future<void> _reintentar() async {
    await AppScope.of(context).retryConnection();
    if (mounted) await _cargar();
  }

  void _perfil(List<Map<String, dynamic>> filas, Map<String, dynamic> f) {
    final ids = [for (final x in filas) '${x['pid']}'];
    final i = ids.indexOf('${f['pid']}');
    if (i < 0) return;
    unawaited(
      Navigator.of(context).push(
        RutaServidor<void>(
          builder: (_) => PerfilJugadorScreen(jugadores: ids, inicial: i),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final pagina = _datos[_tipo];
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              GameTopBar(title: Interfaz.t('ranking_juego.titulo', 'Ranking')),
              _Cabecera(
                nombre: widget.nombre,
                portada: widget.portada,
                characterId: app.mascot?.characterId ?? 'ovejita',
                yo: pagina?.yo,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: _Pestana(
                        id: 'ranking_juego.boton_record',
                        texto: Interfaz.t('ranking_juego.record', 'Récord'),
                        icono: const IconoJuego(IconoJuego.copa, size: 24),
                        elegida: _tipo == 'record',
                        onTap: () => _cambiar('record'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Pestana(
                        id: 'ranking_juego.boton_total',
                        texto: Interfaz.t('ranking_juego.total', 'Total'),
                        icono: const Icon(Icons.stacked_bar_chart_rounded),
                        elegida: _tipo == 'total',
                        onTap: () => _cambiar('total'),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: _lista(pagina)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lista(_Pagina? p) {
    if (_sinConexion && p == null) {
      return _SinConexion(onReintentar: _reintentar);
    }
    if (p == null) return const Center(child: CircularProgressIndicator());
    if (p.filas.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            Interfaz.t(
              'ranking_juego.vacio',
              'Todavía nadie tiene puntos en este juego. ¡Juega y sé el primero!',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
      children: [
        if (p.guardada)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              Interfaz.t(
                'ranking_juego.guardado',
                'Sin conexión: es el ranking de la última vez.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            _tipo == 'record'
                ? Interfaz.t(
                    'ranking_juego.explica_record',
                    'Lo más alto en una sola partida',
                  )
                : Interfaz.t(
                    'ranking_juego.explica_total',
                    'Todo lo sumado jugando',
                  ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        for (final f in p.filas)
          _Fila(fila: f, onPerfil: () => _perfil(p.filas, f)),
        if (p.filas.length < p.cuantos && !p.guardada)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: AppButton(
              id: 'ranking_juego.ver_mas',
              label: Interfaz.t('ranking_juego.ver_mas', 'Ver más'),
              compact: true,
              color: PlayfulColors.blue,
              busy: _cargando,
              onPressed: _cargando ? null : () => _cargar(mas: true),
            ),
          ),
      ],
    );
  }
}
