import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/errores/errores.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/navegacion/ir_a.dart';
import '../../core/premios/premio.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/scene_text.dart';

/// Un reto del servidor (tabla `retos`): qué hay que hacer, cuánto lleva,
/// hasta cuándo y qué gana. Contar y pagar lo hace el servidor.
class Reto {
  const Reto({
    required this.id,
    required this.titulo,
    required this.texto,
    required this.meta,
    required this.avance,
    required this.premio,
    required this.hasta,
    required this.cumplido,
    this.imagen,
    this.ir,
  });

  final int id;
  final String titulo;
  final String texto;
  final int meta;
  final int avance;
  final Premio premio;
  final DateTime hasta;
  final bool cumplido;
  final String? imagen;

  /// A dónde lleva «¡Jugar!» (null: sin botón).
  final String? ir;

  factory Reto.desdeJson(Map<String, dynamic> j) => Reto(
    id: (j['id'] as num?)?.toInt() ?? 0,
    titulo: (j['titulo'] as String?) ?? '',
    texto: (j['texto'] as String?) ?? '',
    meta: ((j['meta'] as num?)?.toInt() ?? 1).clamp(1, 1 << 30),
    avance: (j['avance'] as num?)?.toInt() ?? 0,
    premio: Premio.desdeJson(j['premio']),
    hasta: DateTime.tryParse('${j['hasta']}')?.toLocal() ?? DateTime.now(),
    cumplido: j['cumplido'] == true,
    imagen: j['imagen'] is String && (j['imagen'] as String).isNotEmpty
        ? j['imagen'] as String
        : null,
    ir: j['ir'] is String && (j['ir'] as String).isNotEmpty
        ? j['ir'] as String
        : null,
  );
}

/// Retos: los que están vigentes, con su avance y su premio.
class RetosScreen extends StatefulWidget {
  const RetosScreen({super.key});

  @override
  State<RetosScreen> createState() => _RetosScreenState();
}

class _RetosScreenState extends State<RetosScreen> {
  Future<List<Reto>?>? _retos;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _retos ??= _cargar();
  }

  Future<List<Reto>?> _cargar() async {
    final app = AppScope.of(context);
    try {
      final r = await app.client.rpc<dynamic>('retos_estado');
      final datos = r is Map ? r : const {};
      final nuevos = retosCumplidos(datos['nuevos']);
      if (nuevos.isNotEmpty && mounted) {
        unawaited(app.loadMapProgress());
        unawaited(festejarPremios(context, nuevos));
      }
      final lista = datos['retos'];
      return [
        if (lista is List)
          for (final x in lista)
            if (x is Map) Reto.desdeJson(Map<String, dynamic>.from(x)),
      ];
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'retos.cargar');
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: AppBackground(
      showHills: false,
      child: SafeArea(
        child: Column(
          children: [
            GameTopBar(
              title: Interfaz.t('retos.retos_screen.retos', 'Retos'),
              showHome: false,
            ),
            Expanded(
              child: FutureBuilder<List<Reto>?>(
                future: _retos,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final retos = snap.data;
                  if (retos == null || retos.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: SceneText(
                          retos == null
                              ? Interfaz.t(
                                  'retos.retos_screen.sin_conexion',
                                  'Los retos necesitan internet. Vuelve cuando tengas conexión.',
                                )
                              : Interfaz.t(
                                  'retos.retos_screen.no_hay_retos',
                                  'Hoy no hay retos. ¡Vuelve pronto!',
                                ),
                          fontSize: 18,
                        ),
                      ),
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    children: [
                      for (final r in retos)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _TarjetaReto(reto: r),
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
  );
}

class _TarjetaReto extends StatelessWidget {
  const _TarjetaReto({required this.reto});

  final Reto reto;

  /// «Quedan 5 h», «Quedan 2 días».
  String _queda() {
    final falta = reto.hasta.difference(DateTime.now());
    final dias = falta.inDays;
    final horas = falta.inHours;
    final minutos = falta.inMinutes.clamp(1, 59);
    if (dias >= 1) {
      return Interfaz.f(
        'retos.retos_screen.quedan_dias',
        'Quedan {1} días',
        [dias],
      );
    }
    if (horas >= 1) {
      return Interfaz.f(
        'retos.retos_screen.quedan_horas',
        'Quedan {1} h',
        [horas],
      );
    }
    return Interfaz.f(
      'retos.retos_screen.quedan_minutos',
      'Quedan {1} min',
      [minutos],
    );
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final imagen = reto.imagen;
    final ir = reto.ir;
    final avance = (reto.avance / reto.meta).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: gameCardDecoration(playful),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (imagen != null) ...[
                SizedBox.square(dimension: 56, child: GameImage(imagen)),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reto.titulo,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: playful ? AppColors.textPrimary : AppColors.gold,
                      ),
                    ),
                    if (reto.texto.isNotEmpty)
                      Text(
                        reto.texto,
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: avance,
              minHeight: 12,
              backgroundColor: const Color(0xFFEDE6D6),
              color: reto.cumplido ? PlayfulColors.green : PlayfulColors.orange,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                '${reto.avance}/${reto.meta}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              Text(
                reto.cumplido
                    ? Interfaz.t('retos.retos_screen.cumplido', '¡Cumplido!')
                    : _queda(),
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          PremioVista(premio: reto.premio),
          if (ir != null && !reto.cumplido) ...[
            const SizedBox(height: 10),
            AppButton(
              id: 'retos.retos_screen.jugar',
              label: Interfaz.t('retos.retos_screen.jugar_2', '¡Jugar!'),
              color: PlayfulColors.green,
              compact: true,
              onPressed: () => unawaited(IrA.ir(ir)),
            ),
          ],
        ],
      ),
    );
  }
}
