import '../../core/guias/ayuda_al_entrar.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/errores/errores.dart';
import '../../core/servidor/eventos.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/diseno.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/numeros.dart';
import '../../core/ui/player_avatar.dart';
import '../desafio/insignia.dart';
import '../../core/interfaz/interfaz.dart';

/// Maratón: cuánto falta, los premios, los 10 primeros y mi puesto.
class MaratonScreen extends StatefulWidget {
  const MaratonScreen({super.key, required this.evento});

  final Evento evento;

  @override
  State<MaratonScreen> createState() => _MaratonScreenState();
}

class _MaratonScreenState extends State<MaratonScreen> {
  Future<Map<String, dynamic>>? _datos;
  Timer? _reloj;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _datos ??= _cargar();
    _reloj ??= Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  Future<Map<String, dynamic>> _cargar() =>
      EventosServidor.ranking(AppScope.of(context).client, widget.evento.id);

  String get _falta {
    final f = widget.evento.hasta.difference(DateTime.now());
    if (f.isNegative) {
      return Interfaz.t('eventos.maraton_screen.termino', 'Terminó');
    }
    if (f.inHours >= 1) {
      return Interfaz.f(
        'eventos.maraton_screen.termina_en_h_min',
        'Termina en {1} h {2} min',
        [f.inHours, f.inMinutes % 60],
      );
    }
    return Interfaz.f(
      'eventos.maraton_screen.termina_en_min',
      'Termina en {1} min',
      [f.inMinutes.clamp(1, 59)],
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final ev = widget.evento;
    return AyudaAlEntrar(
      clave: 'maraton',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(title: ev.titulo),
                Expanded(
                  child: FutureBuilder<Map<String, dynamic>>(
                    future: _datos,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snap.hasError) {
                        Errores.anotar(
                          snap.error!,
                          snap.stackTrace,
                          'maraton.cargar',
                        );
                        return SinCopiaAviso(
                          texto: Interfaz.t(
                            'eventos.maraton_screen.para_ver_el_ranking_hace_fal',
                            'Para ver el ranking hace falta conexión.',
                          ),
                        );
                      }
                      final d = snap.data ?? const {};
                      final primeros = (d['primeros'] as List?) ?? const [];
                      final yo = d['yo'] as Map?;
                      final premios = (d['premios'] as List?) ?? const [];
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: e.tarjeta(destacar: true),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (ev.mensaje.isNotEmpty)
                                  Text(ev.mensaje, style: e.nombre),
                                const SizedBox(height: 4),
                                TextoUnaLinea(
                                  _falta,
                                  estilo: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: e.acento,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextoUnaLinea(
                                  yo == null
                                      ? Interfaz.t(
                                          'eventos.maraton_screen.todavia_no_sumaste_puntos_juega',
                                          'Todavía no sumaste puntos: ¡juega!',
                                        )
                                      : Interfaz.f(
                                          'eventos.maraton_screen.vas_en_el_puesto_con_puntos',
                                          'Vas en el puesto {1} con {2} puntos',
                                          [
                                            yo['puesto'],
                                            numeroCorto(
                                              (yo['puntos'] as num).toInt(),
                                            ),
                                          ],
                                        ),
                                  estilo: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: e.texto,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (premios.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: e.tarjeta(),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    Interfaz.t(
                                      'eventos.maraton_screen.premios',
                                      'Premios',
                                    ),
                                    style: e.nombre,
                                  ),
                                  for (final p in premios)
                                    Text(
                                      _premioTexto(
                                        Map<String, dynamic>.from(p as Map),
                                      ),
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          for (final f in primeros)
                            _Fila(
                              datos: Map<String, dynamic>.from(f as Map),
                              e: e,
                            ),
                          if (primeros.isEmpty)
                            Text(
                              Interfaz.t(
                                'eventos.maraton_screen.nadie_sumo_puntos_todavia_se',
                                'Nadie sumó puntos todavía. ¡Sé el primero!',
                              ),
                              style: e.nombre.copyWith(
                                color: TextoFondo.fuerte(context),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _premioTexto(Map<String, dynamic> p) {
    final partes = [
      if ((p['talentos'] as num?) != null)
        Interfaz.f('eventos.maraton_screen.talentos', '{1} talentos', [
          p['talentos'],
        ]),
      if ((p['espigas'] as num?) != null)
        Interfaz.f('eventos.maraton_screen.espigas', '{1} espigas', [
          p['espigas'],
        ]),
      if ((p['lamparas'] as num?) != null)
        Interfaz.f('eventos.maraton_screen.lamparitas', '{1} lamparitas', [
          p['lamparas'],
        ]),
    ];
    return Interfaz.f('eventos.maraton_screen.puesto', 'Puesto {1}: {2}', [
      p['puesto'],
      partes.join(', '),
    ]);
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.datos, required this.e});

  final Map<String, dynamic> datos;
  final EstiloDesafio e;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: e.tarjeta(destacar: datos['es_yo'] == true),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '${datos['puesto']}',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: e.acento,
              ),
            ),
          ),
          PlayerAvatar(
            characterId: (datos['personaje'] as String?) ?? 'ovejita',
            colorId: datos['color'] as String?,
            size: 38,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextoUnaLinea('${datos['nombre']}', estilo: e.nombre),
          ),
          Text(
            numeroCorto((datos['puntos'] as num).toInt()),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: e.texto,
            ),
          ),
        ],
      ),
    ),
  );
}
