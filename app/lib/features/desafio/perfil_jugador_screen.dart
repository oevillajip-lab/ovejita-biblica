import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/errores/errores.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/offline/copia_local.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/numeros.dart';
import '../../core/ui/scene_text.dart';
import '../mascot/ovejita_escena.dart';
import '../niveles/niveles.dart';
import 'boton_desafiar.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import '../liga/liga_screen.dart';
import 'boton_amistad.dart';
import 'desafio_repository.dart';
import '../bible/progreso_biblia.dart';
import 'insignia.dart';
import 'liga.dart';
import 'perla.dart';
import '../rebano/rebano_ficha_screen.dart';
import 'portada_juego.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/accessories/accessory_catalog.dart';
import '../../core/resources/recursos.dart';

part 'partes/perfil_piezas.dart';

/// Perfil de un jugador (de cualquiera, sea o no amigo): su ovejita con
/// accesorios, pasos, liga del modo desafío y victorias por juego. Con las
/// flechas se pasa al anterior o al siguiente de la lista.
class PerfilJugadorScreen extends StatefulWidget {
  const PerfilJugadorScreen({
    super.key,
    required this.jugadores,
    this.inicial = 0,
  });

  /// Ids de los jugadores de la lista, en orden.
  final List<String> jugadores;
  final int inicial;

  @override
  State<PerfilJugadorScreen> createState() => _PerfilJugadorScreenState();
}

class _PerfilJugadorScreenState extends State<PerfilJugadorScreen> {
  late final PageController _paginas = PageController(
    initialPage: widget.inicial,
  );
  late int _actual = widget.inicial;

  @override
  void dispose() {
    _paginas.dispose();
    super.dispose();
  }

  void _ir(int i) => _paginas.animateToPage(
    i,
    duration: const Duration(milliseconds: 280),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    final total = widget.jugadores.length;
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              GameTopBar(
                title: Interfaz.t(
                  'desafio.perfil_jugador_screen.perfil',
                  'Perfil',
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _paginas,
                  itemCount: total,
                  onPageChanged: (i) => setState(() => _actual = i),
                  itemBuilder: (_, i) => _Perfil(pid: widget.jugadores[i]),
                ),
              ),
              if (total > 1)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                  child: Row(
                    children: [
                      Opacity(
                        opacity: _actual > 0 ? 1 : 0.35,
                        child: RoundIconButton(
                          icon: Icons.arrow_back_rounded,
                          tooltip: Interfaz.t(
                            'desafio.perfil_jugador_screen.anterior',
                            'Anterior',
                          ),
                          color: PlayfulColors.orange,
                          onPressed: () {
                            if (_actual > 0) _ir(_actual - 1);
                          },
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: SceneText(
                            Interfaz.f(
                              'desafio.perfil_jugador_screen.de',
                              '{1} de {2}',
                              [_actual + 1, total],
                            ),
                            fontSize: 16,
                          ),
                        ),
                      ),
                      Opacity(
                        opacity: _actual < total - 1 ? 1 : 0.35,
                        child: RoundIconButton(
                          icon: Icons.arrow_forward_rounded,
                          tooltip: Interfaz.t(
                            'desafio.perfil_jugador_screen.siguiente',
                            'Siguiente',
                          ),
                          color: PlayfulColors.orange,
                          onPressed: () {
                            if (_actual < total - 1) _ir(_actual + 1);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Perfil extends StatefulWidget {
  const _Perfil({required this.pid});

  final String pid;

  @override
  State<_Perfil> createState() => _PerfilState();
}

class _PerfilState extends State<_Perfil> {
  Future<Copia?>? _datos;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    _datos ??= CopiaLocal.traer(
      app,
      'perfil:${widget.pid}',
      () => app.client.rpc<dynamic>(
        'perfil_jugador',
        params: {'p_user': widget.pid},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Copia?>(
      future: _datos,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final datos = snap.data?.datos;
        // El servidor respondió pero no lo deja ver (es de la otra edad:
        // niños y mayores no se ven los perfiles).
        if (snap.data != null && !snap.data!.guardada && datos == null) {
          return SinCopiaAviso(
            texto: Interfaz.t(
              'desafio.perfil_jugador_screen.este_perfil_no_se_puede_ver',
              'Este perfil no se puede ver: es de un jugador de otra edad.',
            ),
          );
        }
        if (datos is! Map) {
          return SinCopiaAviso(
            texto: Interfaz.t(
              'desafio.perfil_jugador_screen.este_perfil_se_descarga_la_p',
              'Este perfil se descarga la primera vez que lo abres con conexión.',
            ),
          );
        }
        return _Contenido(
          pid: widget.pid,
          p: Map<String, dynamic>.from(datos),
          guardada: snap.data!.guardada,
        );
      },
    );
  }
}

class _Contenido extends StatelessWidget {
  const _Contenido({
    required this.pid,
    required this.p,
    required this.guardada,
  });

  final String pid;
  final Map<String, dynamic> p;
  final bool guardada;

  int _n(Object? v) => (v as num?)?.toInt() ?? 0;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final names = AppScope.of(context).config.economy;
    final accesorios = (p['accesorios'] as Map?)?.map(
      (k, v) => MapEntry('$k', '$v'),
    );
    // Las medallas las manda el servidor: no se visten, se ganan.
    final medallas = <Accessory>[];
    if (p['medallas'] case final List lista) {
      for (final m in lista) {
        if (m is! Map) continue;
        try {
          medallas.add(Accessory.fromJson(Map<String, dynamic>.from(m)));
        } catch (fallo, pila) {
          Errores.anotar(fallo, pila, 'perfil_jugador.medallas');
        }
      }
    }
    final liga = Liga.dePerlas(_n(p['perlas']));
    final victorias = p['victorias'] is Map
        ? Map<String, dynamic>.from(p['victorias'] as Map)
        : const <String, dynamic>{};
    final derrotas = p['derrotas'] is Map
        ? Map<String, dynamic>.from(p['derrotas'] as Map)
        : null;
    // Donde más gana: el juego con más victorias (si no hay empate arriba).
    final orden = [...JuegoDesafio.values]
      ..sort((a, b) => _n(victorias[b.id]).compareTo(_n(victorias[a.id])));
    final favorito =
        _n(victorias[orden[0].id]) > 0 &&
            _n(victorias[orden[0].id]) > _n(victorias[orden[1].id])
        ? orden[0].nombre
        : null;
    // Cada parte con su nombre: el servidor puede cambiarles el orden u
    // ocultarlas (interfaz.json → pantallas.PerfilJugadorScreen).
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      children: seccionesServidor('PerfilJugadorScreen', [
        (
          'aviso',
          [
            if (guardada) ...[CopiaGuardadaAviso(), const SizedBox(height: 10)],
          ],
        ),
        (
          'ovejita',
          [
            // Espacio arriba: sombreros y coronas sobresalen de la cabeza.
            Padding(
              padding: const EdgeInsets.only(top: 56),
              child: Center(
                // Con su estante, sus tesoros y sus medallas a la vista.
                child: OvejitaEscena(
                  characterId: (p['personaje'] as String?) ?? 'ovejita',
                  mood: MascotMood.happy,
                  accessories: accesorios ?? const {},
                  size: 190,
                  editable: p['es_yo'] == true,
                  medallas: medallas,
                  nombreDueno: p['es_yo'] == true
                      ? null
                      : p['nombre'] as String?,
                ),
              ),
            ),
            if (accesorios != null && accesorios.isNotEmpty) ...[
              const SizedBox(height: 10),
              _LoQueLleva(puestos: accesorios),
            ],
          ],
        ),
        (
          'nombre',
          [
            SceneText(
              p['es_yo'] == true
                  ? Interfaz.f('desafio.perfil_jugador_screen.tu', '{1} (tú)', [
                      p['nombre'],
                    ])
                  : '${p['nombre']}',
              fontSize: 26,
            ),
            if (p['ovejita'] != null)
              SceneText(
                Interfaz.f(
                  'desafio.perfil_jugador_screen.su_ovejita',
                  'Su ovejita: {1}',
                  [p['ovejita']],
                ),
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
          ],
        ),
        (
          'desafiar',
          [
            if (p['es_yo'] != true && p['pid'] is String) ...[
              BotonDesafiar(pid: p['pid'] as String),
              BotonAmistad(
                pid: p['pid'] as String,
                estado: p['amistad'] as String?,
              ),
            ],
          ],
        ),
        (
          'codigo',
          [
            if (p['codigo'] is String) ...[
              const SizedBox(height: 10),
              _Codigo(codigo: p['codigo'] as String, e: e),
            ],
          ],
        ),
        (
          'rebano',
          [
            if (p['rebano'] is Map) ...[
              const SizedBox(height: 10),
              _SuRebano(
                datos: Map<String, dynamic>.from(p['rebano'] as Map),
                e: e,
              ),
            ],
          ],
        ),
        (
          'datos',
          [
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: e.tarjeta(),
              child: Row(
                children: [
                  Expanded(
                    child: _Dato(
                      titulo: names.steps,
                      valor: numeroCorto(_n(p['pasos'])),
                      e: e,
                    ),
                  ),
                  // Su sello de nivel con el nombre (como en el inicio).
                  Expanded(
                    child: Row(
                      children: [
                        SelloNivel(
                          nivel: _n(p['nivel']).clamp(1, 999),
                          size: 40,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _Dato(
                            titulo: Interfaz.f(
                              'desafio.perfil_jugador_screen.nivel',
                              'Nivel {1}',
                              [_n(p['nivel'])],
                            ),
                            valor: names.levelName(
                              _n(p['nivel']).clamp(1, 999),
                            ),
                            e: e,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        (
          'liga',
          [
            const SizedBox(height: 12),
            // Tocar el escudo lleva a «Mi liga» (rangos y ranking).
            BotonServidor(
              id: 'desafio.perfil_jugador_screen.toque_liga',
              child: GestureDetector(
                onTap: () => unawaited(
                  Navigator.of(context).push(
                    RutaServidor<void>(builder: (_) => const LigaScreen()),
                  ),
                ),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: e.tarjeta(destacar: true),
                  child: Row(
                    children: [
                      Insignia(liga, size: 96),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p['liga'] == 'ninos'
                                  ? GrupoLiga.corderitos.nombre
                                  : GrupoLiga.valientes.nombre,
                              style: e.suave,
                            ),
                            Text(liga.nombre, style: e.nombre),
                            const SizedBox(height: 4),
                            PerlaCuenta(liga.perlas, size: 26, color: e.texto),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        (
          'juegos',
          [
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: e.tarjeta(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    Interfaz.t(
                      'desafio.perfil_jugador_screen.desafios_ganados',
                      'Desafíos ganados',
                    ),
                    style: e.nombre,
                  ),
                  const SizedBox(height: 8),
                  _PorJuego(cuenta: victorias, e: e),
                  if (favorito != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      Interfaz.f(
                        'desafio.perfil_jugador_screen.donde_mas_gana',
                        'Donde más gana: {1}',
                        [favorito],
                      ),
                      style: e.suave,
                    ),
                  ],
                  // Las derrotas solo las ve el mismo jugador.
                  if (derrotas != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      Interfaz.t(
                        'desafio.perfil_jugador_screen.desafios_perdidos_solo_los_v',
                        'Desafíos perdidos (solo los ves tú)',
                      ),
                      style: e.suave,
                    ),
                    const SizedBox(height: 4),
                    _PorJuego(cuenta: derrotas, e: e),
                  ],
                  // Lectura de la Biblia (si es pública, o la propia).
                  if (!guardada) ProgresoBiblia(pid: pid),
                ],
              ),
            ),
          ],
        ),
      ]),
    );
  }
}
