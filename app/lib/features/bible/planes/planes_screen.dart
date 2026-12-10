import '../../../core/guias/ayuda_al_entrar.dart';

import 'package:material_ui/material_ui.dart';

import '../../../core/app_scope.dart';
import '../../../core/app_state.dart';
import '../../../core/errores/errores.dart';
import '../../../core/offline/copia_local.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_style.dart';
import '../../../core/ui/app_background.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/aviso_conexion.dart';
import '../../../core/ui/game_dialog.dart';
import '../../../core/ui/nav_buttons.dart';
import '../../desafio/insignia.dart';
import '../bible_repository.dart';
import '../lectura_lampara_screen.dart';
import '../../../core/interfaz/interfaz.dart';
import '../../../core/interfaz/pantalla_servidor.dart';

/// Planes de lectura (servidor: planes_lista): «Juan en 21 días»… Cada
/// capítulo se lee con su reloj y, al terminar el plan, hay premio.
class PlanesScreen extends StatefulWidget {
  const PlanesScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  State<PlanesScreen> createState() => _PlanesScreenState();
}

class _PlanesScreenState extends State<PlanesScreen> {
  Future<List<Map<String, dynamic>>?>? _planes;
  Map<String, String> _libros = const {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _planes ??= _cargar();
  }

  /// Los planes del servidor; sin conexión, la última copia con lo leído
  /// en el teléfono. Con conexión, cobra los que se terminaron sin ella.
  Future<List<Map<String, dynamic>>?> _cargar() async {
    try {
      final libros = await widget.repository.books();
      _libros = {for (final b in libros) b.id: b.name};
      if (!mounted) return null;
      final app = AppScope.of(context);
      final copia = await CopiaLocal.traer(
        app,
        'planes',
        () => app.client.rpc<dynamic>('planes_lista'),
      );
      if (copia == null) return null;
      final leidos = app.capitulosLeidos;
      final planes = [
        for (final p in (copia.datos as List? ?? const []))
          Map<String, dynamic>.from(p as Map),
      ];
      if (copia.guardada) {
        for (final p in planes) {
          final caps = [for (final c in p['capitulos'] as List? ?? []) '$c'];
          p['leidos'] = caps.where(leidos.contains).length;
        }
      } else if (mounted) {
        await _cobrarTerminados(planes);
      }
      return planes;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'planes.cargar');
      return null;
    }
  }

  /// Planes empezados con todos sus capítulos leídos (sin conexión) que el
  /// servidor todavía no dio por terminados: se revisan y se festejan.
  Future<void> _cobrarTerminados(List<Map<String, dynamic>> planes) async {
    final leidos = AppScope.of(context).capitulosLeidos;
    for (final p in planes) {
      final caps = [for (final c in p['capitulos'] as List? ?? []) '$c'];
      if (p['empezado'] == null || p['terminado'] != null || caps.isEmpty) {
        continue;
      }
      if (!caps.every(leidos.contains) || !mounted) continue;
      await _revisar(p);
    }
  }

  Future<void> _seguir(Map<String, dynamic> plan) async {
    final app = AppScope.of(context);
    final client = app.client;
    final id = '${plan['id']}';
    // Empezar un plan lo anota el servidor; uno ya empezado se sigue leyendo
    // sin conexión.
    if (plan['empezado'] == null && app.offline) {
      await mostrarAvisoConexion(context);
      return;
    }
    try {
      if (plan['empezado'] == null) {
        await client.rpc<dynamic>('plan_empezar', params: {'p_id': id});
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'planes.empezar');
      if (mounted) await mostrarAvisoConexion(context);
      return;
    }
    final leidos = app.capitulosLeidos;
    final capitulos = [
      for (final c in (plan['capitulos'] as List? ?? const [])) '$c',
    ];
    final siguiente = capitulos.where((c) => !leidos.contains(c)).firstOrNull;
    if (siguiente != null && mounted) {
      await Navigator.of(context).push(
        RutaServidor<void>(
          builder: (_) => LecturaLamparaScreen(ref: siguiente),
        ),
      );
    }
    // Sin conexión, el premio se cobra al volver (al abrir los planes).
    if (!app.offline && mounted) await _revisar(plan);
    if (mounted) setState(() => _planes = _cargar());
  }

  /// Pregunta al servidor si el plan quedó terminado y festeja el premio.
  Future<void> _revisar(Map<String, dynamic> plan) async {
    final app = AppScope.of(context);
    try {
      final r = await app.client.rpc<dynamic>(
        'plan_revisar',
        params: {'p_id': '${plan['id']}'},
      );
      if (r is Map && r['terminado'] == true && mounted) {
        app.applyTotals(Map<String, dynamic>.from(r));
        await showGameDialog(
          context,
          title: Interfaz.f(
            'planes.planes_screen.terminaste',
            '¡Terminaste {1}!',
            [plan['nombre']],
          ),
          message: Interfaz.f(
            'planes.planes_screen.ganaste_que_bien',
            'Ganaste {1} {2}. ¡Qué bien!',
            [r['premio'], app.config.economy.coins],
          ),
          confirmLabel: Interfaz.t('planes.planes_screen.gracias', '¡Gracias!'),
        );
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'planes.revisar');
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    return AyudaAlEntrar(
      clave: 'planes',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t(
                    'planes.planes_screen.planes_de_lectura',
                    'Planes de lectura',
                  ),
                  showHome: false,
                ),
                Expanded(
                  child: FutureBuilder<List<Map<String, dynamic>>?>(
                    future: _planes,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final planes = snap.data;
                      if (planes == null) {
                        return Center(
                          child: Text(
                            Interfaz.t(
                              'planes.planes_screen.necesitas_conexion_para_ver',
                              'Necesitas conexión para ver los planes.',
                            ),
                            style: TextStyle(color: TextoFondo.suave(context)),
                          ),
                        );
                      }
                      return ListView(
                        padding: const EdgeInsets.all(16),
                        children: [for (final p in planes) _plan(p, e)],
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

  Widget _plan(Map<String, dynamic> p, EstiloDesafio e) {
    final caps = [for (final c in (p['capitulos'] as List? ?? const [])) '$c'];
    final leidos = (p['leidos'] as num?)?.toInt() ?? 0;
    final terminado = p['terminado'] != null;
    final siguiente = caps
        .where((c) => !AppScope.of(context).capitulosLeidos.contains(c))
        .firstOrNull;
    final nombreSiguiente = siguiente == null
        ? ''
        : '${_libros[siguiente.split(':').first] ?? ''} ${siguiente.split(':').last}';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: e.tarjeta(destacar: p['empezado'] != null && !terminado),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${p['nombre']}', style: e.nombre),
          Text(
            Interfaz.f(
              'planes.planes_screen.premio_talentos',
              '{1} · premio {2} talentos',
              [p['descripcion'], p['premio']],
            ),
            style: e.suave,
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: caps.isEmpty ? 0 : leidos / caps.length,
              minHeight: 10,
              backgroundColor: AppColors.apagado,
              color: e.acento,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            Interfaz.f(
              'planes.planes_screen.de_capitulos',
              '{1} de {2} capítulos',
              [leidos, caps.length],
            ),
            style: e.suave,
          ),
          const SizedBox(height: 8),
          AppButton(
            id: 'planes.planes_screen.boton',
            label: terminado
                ? Interfaz.t(
                    'planes.planes_screen.plan_terminado',
                    '¡Plan terminado!',
                  )
                : p['empezado'] == null
                ? Interfaz.t('planes.planes_screen.empezar', 'Empezar')
                : Interfaz.f('planes.planes_screen.leer', 'Leer {1}', [
                    nombreSiguiente,
                  ]),
            color: terminado ? Colors.white : PlayfulColors.green,
            compact: true,
            onPressed: terminado ? null : () => _seguir(p),
          ),
        ],
      ),
    );
  }
}
