import 'package:material_ui/material_ui.dart';

import '../../../core/app_scope.dart';
import '../../../core/errores/errores.dart';
import '../../../core/servidor/mensajes_servidor.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_style.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/game_dialog.dart';
import '../../bible/bible_repository.dart';
import '../../bible/lectura_lampara_screen.dart';
import '../../desafio/insignia.dart';
import 'crear_competencia_screen.dart';
import '../../../core/interfaz/interfaz.dart';
import '../../../core/interfaz/pantalla_servidor.dart';

/// Competencia entre rebaños (dentro de «Mi rebaño»): invitar, aceptar, leer
/// y ver la tabla. Todo lo decide el servidor.
class CompetenciaTarjeta extends StatefulWidget {
  const CompetenciaTarjeta({super.key});

  @override
  State<CompetenciaTarjeta> createState() => _CompetenciaTarjetaState();
}

class _CompetenciaTarjetaState extends State<CompetenciaTarjeta> {
  Future<Map<String, dynamic>?>? _datos;
  Map<String, String> _libros = const {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _datos ??= _cargar();
  }

  Future<Map<String, dynamic>?> _cargar() async {
    try {
      final libros = await BibleRepository().books();
      _libros = {for (final b in libros) b.id: b.name};
      if (!mounted) return null;
      final r = await AppScope.of(context).client
          .rpc<dynamic>('competencia_ver');
      return r is Map ? Map<String, dynamic>.from(r) : null;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'competencia.cargar');
      return null;
    }
  }

  void _recargar() {
    if (mounted) setState(() => _datos = _cargar());
  }

  String _nombre(String ref) {
    final p = ref.split(':');
    return '${_libros[p.first] ?? p.first} ${p.last}';
  }

  Future<void> _responder(int id, bool aceptar) async {
    try {
      final r = await AppScope.of(context).client.rpc<dynamic>(
        'competencia_responder',
        params: {'p_id': id, 'p_aceptar': aceptar},
      );
      if (r is Map && r['ok'] != true && mounted) {
        await showGameDialog(
          context,
          title: Interfaz.t(
            'competencia.competencia_tarjeta.no_se_pudo',
            'No se pudo',
          ),
          message: MensajesServidor.de(
            r['reason'] as String?,
            Interfaz.t(
              'competencia.competencia_tarjeta.intenta_de_nuevo',
              'Intenta de nuevo.',
            ),
          ),
        );
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'competencia.responder');
    }
    _recargar();
  }

  Future<void> _leer(List<String> capitulos, Set<String> leidos) async {
    final ref = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            for (final c in capitulos)
              ListTile(
                leading: Icon(
                  leidos.contains(c)
                      ? Icons.check_circle
                      : Icons.menu_book_outlined,
                  color: leidos.contains(c)
                      ? PlayfulColors.green
                      : AppColors.gold,
                ),
                title: Text(_nombre(c)),
                onTap: () => Navigator.pop(context, c),
              ),
          ],
        ),
      ),
    );
    if (ref == null || !mounted) return;
    await Navigator.of(
      context,
    ).push(RutaServidor<void>(builder: (_) => LecturaLamparaScreen(ref: ref)));
    _recargar();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
    future: _datos,
    builder: (context, snap) {
      final d = snap.data;
      if (d == null || d['ok'] != true) return const SizedBox.shrink();
      final e = EstiloDesafio.de(context);
      final c = d['competencia'] as Map?;
      final pastor = d['soy_pastor'] == true;
      return Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(14),
        decoration: e.tarjeta(destacar: c != null),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              Interfaz.t(
                'competencia.competencia_tarjeta.competencia_entre_rebanos',
                'Competencia entre rebaños',
              ),
              style: e.nombre,
            ),
            if (c == null) ...[
              Text(
                pastor
                    ? Interfaz.t(
                        'competencia.competencia_tarjeta.desafia_a_otros_rebanos_a_leer',
                        'Desafía a otros rebaños a leer lo mismo. Gana el que más lee.',
                      )
                    : Interfaz.t(
                        'competencia.competencia_tarjeta.cuando_tu_pastor_acepte_o_cree',
                        'Cuando tu pastor acepte o cree una competencia, aparece aquí.',
                      ),
                style: e.suave,
              ),
              if (pastor) ...[
                const SizedBox(height: 10),
                AppButton(
                  id: 'competencia.competencia_tarjeta.desafiar_a_otros_rebanos',
                  label: Interfaz.t(
                    'competencia.competencia_tarjeta.desafiar_a_otros_rebanos_2',
                    'Desafiar a otros rebaños',
                  ),
                  color: PlayfulColors.purple,
                  onPressed: () async {
                    await Navigator.of(context).push(
                      RutaServidor<void>(
                        builder: (_) => CrearCompetenciaScreen(
                          opciones: Map<String, dynamic>.from(
                            d['opciones'] as Map? ?? const {},
                          ),
                        ),
                      ),
                    );
                    _recargar();
                  },
                ),
              ],
            ] else
              ..._competencia(Map<String, dynamic>.from(c), e, pastor),
          ],
        ),
      );
    },
  );

  List<Widget> _competencia(
    Map<String, dynamic> c,
    EstiloDesafio e,
    bool pastor,
  ) {
    final estado = '${c['estado']}';
    final capitulos = [
      for (final x in (c['capitulos'] as List? ?? const [])) '$x',
    ];
    final leidos = {
      for (final x in (c['mis_leidos'] as List? ?? const [])) '$x',
    };
    final desde = DateTime.tryParse('${c['desde']}')?.toLocal();
    final hasta = DateTime.tryParse('${c['hasta']}')?.toLocal();
    final rebanos = (c['rebanos'] as List? ?? const []).cast<Map>();
    return [
      Text(switch (estado) {
        'invitando' => Interfaz.f(
          'competencia.competencia_tarjeta.empieza_capitulos_equipos_de',
          'Empieza {1} · {2} capítulos · equipos de {3}',
          [
            desde == null ? 'pronto' : _falta(desde),
            capitulos.length,
            c['tamano'],
          ],
        ),
        'en_curso' => Interfaz.f(
          'competencia.competencia_tarjeta.termina_capitulos',
          'Termina {1} · {2} capítulos',
          [hasta == null ? 'pronto' : _falta(hasta), capitulos.length],
        ),
        _ => Interfaz.t(
          'competencia.competencia_tarjeta.termino_mira_como_quedaron',
          'Terminó. ¡Mira cómo quedaron!',
        ),
      }, style: e.suave),
      const SizedBox(height: 8),
      for (final r in rebanos)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${r['puesto'] != null ? '${r['puesto']}. ' : ''}${r['nombre']}'
                  '${r['estado'] == 'invitado' ? ' (invitado)' : ''}',
                  style: TextStyle(
                    fontWeight: r['es_mio'] == true
                        ? FontWeight.w900
                        : FontWeight.w600,
                    color: e.texto,
                  ),
                ),
              ),
              Text(
                Interfaz.f('competencia.competencia_tarjeta.pts', '{1} pts', [
                  r['puntos'],
                ]),
                style: TextStyle(fontWeight: FontWeight.w800, color: e.texto),
              ),
            ],
          ),
        ),
      const SizedBox(height: 8),
      if (estado == 'invitando' && c['mi_estado'] == 'invitado' && pastor)
        Row(
          children: [
            Expanded(
              child: AppButton(
                id: 'competencia.competencia_tarjeta.aceptar',
                label: Interfaz.t(
                  'competencia.competencia_tarjeta.aceptar_2',
                  'Aceptar',
                ),
                color: PlayfulColors.green,
                compact: true,
                onPressed: () => _responder((c['id'] as num).toInt(), true),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                id: 'competencia.competencia_tarjeta.rechazar',
                label: Interfaz.t(
                  'competencia.competencia_tarjeta.rechazar_2',
                  'Rechazar',
                ),
                color: PlayfulColors.red,
                compact: true,
                onPressed: () => _responder((c['id'] as num).toInt(), false),
              ),
            ),
          ],
        )
      else if (estado == 'en_curso' && c['en_equipo'] == true)
        AppButton(
          id: 'competencia.competencia_tarjeta.boton',
          label: Interfaz.f(
            'competencia.competencia_tarjeta.leer_para_mi_rebano',
            'Leer para mi rebaño ({1}/{2})',
            [leidos.length, capitulos.length],
          ),
          color: PlayfulColors.green,
          onPressed: leidos.length >= capitulos.length
              ? null
              : () => _leer(capitulos, leidos),
        )
      else if (estado == 'en_curso')
        Text(
          Interfaz.f(
            'competencia.competencia_tarjeta.compiten_los_que_mas_semillas_tienen',
            'Compiten los {1} que más semillas tienen este mes. ¡Anímalos!',
            [c['tamano']],
          ),
          style: e.suave,
        ),
    ];
  }
}

/// «en 2 d», «en 5 h» o «en 30 min».
String _falta(DateTime hora) {
  final m = hora.difference(DateTime.now()).inMinutes;
  if (m <= 0) return 'ya';
  if (m < 60) {
    return Interfaz.f('competencia.competencia_tarjeta.en_min', 'en {1} min', [
      m,
    ]);
  }
  if (m < 48 * 60) {
    return Interfaz.f('competencia.competencia_tarjeta.en_h', 'en {1} h', [
      (m / 60).ceil(),
    ]);
  }
  return Interfaz.f('competencia.competencia_tarjeta.en_d', 'en {1} d', [
    (m / 1440).ceil(),
  ]);
}
