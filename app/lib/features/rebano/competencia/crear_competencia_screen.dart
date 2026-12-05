import '../../../core/guias/ayuda_al_entrar.dart';

import 'package:material_ui/material_ui.dart';

import '../../../core/app_scope.dart';
import '../../../core/errores/errores.dart';
import '../../../core/servidor/mensajes_servidor.dart';
import '../../../core/theme/app_style.dart';
import '../../../core/ui/app_background.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/game_dialog.dart';
import '../../../core/ui/nav_buttons.dart';
import '../../bible/bible_repository.dart';
import '../../desafio/insignia.dart';
import '../../../core/interfaz/interfaz.dart';

/// El pastor arma la competencia: capítulos, días, tamaño del equipo y a qué
/// rebaños invita (el servidor valida todo).
class CrearCompetenciaScreen extends StatefulWidget {
  const CrearCompetenciaScreen({super.key, required this.opciones});

  /// dias_min, dias_max, rebanos_max, equipo_min, miembros.
  final Map<String, dynamic> opciones;

  @override
  State<CrearCompetenciaScreen> createState() => _CrearCompetenciaScreenState();
}

class _CrearCompetenciaScreenState extends State<CrearCompetenciaScreen> {
  List<BibleBook> _libros = const [];
  BibleBook? _libro;
  int _desde = 1;
  int _hasta = 3;
  late int _dias = _op('dias_min', 3);
  late int _tamano = _op('equipo_min', 3);
  List<Map<String, dynamic>> _candidatos = const [];
  final _elegidos = <int>{};
  bool _creando = false;

  int _op(String k, int d) => (widget.opciones[k] as num?)?.toInt() ?? d;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargar());
  }

  Future<void> _cargar() async {
    try {
      final libros = await BibleRepository().books();
      if (!mounted) return;
      final c = await AppScope.of(context).client
          .rpc<dynamic>('competencia_candidatos');
      if (!mounted) return;
      setState(() {
        _libros = libros;
        _libro = libros.where((b) => b.id == 'JOH').firstOrNull ?? libros.first;
        _candidatos = [
          for (final x in (c as List? ?? const []))
            Map<String, dynamic>.from(x as Map),
        ];
      });
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'crear_competencia.cargar');
    }
  }

  Future<void> _crear() async {
    final l = _libro;
    if (l == null) return;
    setState(() => _creando = true);
    Map<String, dynamic> r;
    try {
      final x = await AppScope.of(context).client.rpc<dynamic>(
        'competencia_crear',
        params: {
          'p_capitulos': [for (var c = _desde; c <= _hasta; c++) '${l.id}:$c'],
          'p_dias': _dias,
          'p_tamano': _tamano,
          'p_rebanos': _elegidos.toList(),
        },
      );
      r = x is Map ? Map<String, dynamic>.from(x) : const {};
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'crear_competencia.crear');
      r = const {};
    }
    if (!mounted) return;
    setState(() => _creando = false);
    if (r['ok'] == true) {
      await showGameDialog(
        context,
        title: Interfaz.t(
          'competencia.crear_competencia_screen.invitaciones_enviadas',
          '¡Invitaciones enviadas!',
        ),
        message: Interfaz.t(
          'competencia.crear_competencia_screen.los_pastores_tienen_unas_hor',
          'Los pastores tienen unas horas para aceptar. Después empieza la lectura.',
        ),
        confirmLabel: Interfaz.t(
          'competencia.crear_competencia_screen.vamos',
          '¡Vamos!',
        ),
      );
      if (mounted) Navigator.of(context).pop();
      return;
    }
    await showGameDialog(
      context,
      title: Interfaz.t(
        'competencia.crear_competencia_screen.no_se_pudo_crear',
        'No se pudo crear',
      ),
      message: MensajesServidor.de(
        r['reason'] as String?,
        Interfaz.t(
          'competencia.crear_competencia_screen.revisa_tu_conexion_e_intenta_de',
          'Revisa tu conexión e intenta de nuevo.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final libro = _libro;
    final maxEquipo = _op('miembros', 3);
    final maxRebanos = _op('rebanos_max', 10) - 1;
    return AyudaAlEntrar(
      clave: 'crear_competencia',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t(
                    'competencia.crear_competencia_screen.competencia_de_rebanos',
                    'Competencia de rebaños',
                  ),
                ),
                Expanded(
                  child: libro == null
                      ? const Center(child: CircularProgressIndicator())
                      // El formulario va sobre una tarjeta blanca, así se lee
                      // igual de día y de noche.
                      : Container(
                          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                          decoration: e.tarjeta(),
                          child: ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Text(
                                Interfaz.t(
                                  'competencia.crear_competencia_screen.que_leen',
                                  'Qué leen',
                                ),
                                style: e.nombre,
                              ),
                              DropdownButton<BibleBook>(
                                value: libro,
                                isExpanded: true,
                                items: [
                                  for (final b in _libros)
                                    DropdownMenuItem(
                                      value: b,
                                      child: Text(b.name),
                                    ),
                                ],
                                onChanged: (b) => setState(() {
                                  _libro = b;
                                  _desde = 1;
                                  _hasta = (b?.chapters ?? 1).clamp(1, 3);
                                }),
                              ),
                              Row(
                                children: [
                                  Text(
                                    Interfaz.t(
                                      'competencia.crear_competencia_screen.capitulos',
                                      'Capítulos ',
                                    ),
                                  ),
                                  DropdownButton<int>(
                                    value: _desde,
                                    items: [
                                      for (var n = 1; n <= libro.chapters; n++)
                                        DropdownMenuItem(
                                          value: n,
                                          child: Text('$n'),
                                        ),
                                    ],
                                    onChanged: (n) => setState(() {
                                      _desde = n ?? 1;
                                      if (_hasta < _desde) _hasta = _desde;
                                    }),
                                  ),
                                  Text(
                                    Interfaz.t(
                                      'competencia.crear_competencia_screen.al',
                                      ' al ',
                                    ),
                                  ),
                                  DropdownButton<int>(
                                    value: _hasta,
                                    items: [
                                      for (var n = 1; n <= libro.chapters; n++)
                                        DropdownMenuItem(
                                          value: n,
                                          child: Text('$n'),
                                        ),
                                    ],
                                    onChanged: (n) => setState(() {
                                      _hasta = n ?? 1;
                                      if (_desde > _hasta) _desde = _hasta;
                                    }),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                Interfaz.t(
                                  'competencia.crear_competencia_screen.dias',
                                  'Días',
                                ),
                                style: e.nombre,
                              ),
                              Wrap(
                                spacing: 8,
                                children: [
                                  for (
                                    var n = _op('dias_min', 3);
                                    n <= _op('dias_max', 5);
                                    n++
                                  )
                                    ChoiceChip(
                                      label: Text('$n'),
                                      selected: _dias == n,
                                      onSelected: (_) =>
                                          setState(() => _dias = n),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                Interfaz.t(
                                  'competencia.crear_competencia_screen.jugadores_por_equipo',
                                  'Jugadores por equipo',
                                ),
                                style: e.nombre,
                              ),
                              Text(
                                Interfaz.t(
                                  'competencia.crear_competencia_screen.entran_los_que_mas_semillas',
                                  'Entran los que más semillas tienen este mes en cada rebaño.',
                                ),
                                style: e.suave,
                              ),
                              Wrap(
                                spacing: 8,
                                children: [
                                  for (
                                    var n = _op('equipo_min', 3);
                                    n <= maxEquipo;
                                    n++
                                  )
                                    ChoiceChip(
                                      label: Text('$n'),
                                      selected: _tamano == n,
                                      onSelected: (_) =>
                                          setState(() => _tamano = n),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                Interfaz.f(
                                  'competencia.crear_competencia_screen.rebanos_invitados',
                                  'Rebaños invitados ({1}/{2})',
                                  [_elegidos.length, maxRebanos],
                                ),
                                style: e.nombre,
                              ),
                              for (final r in _candidatos)
                                CheckboxListTile(
                                  value: _elegidos.contains(
                                    (r['id'] as num).toInt(),
                                  ),
                                  title: Text('${r['nombre']}'),
                                  subtitle: Text(
                                    Interfaz.f(
                                      'competencia.crear_competencia_screen.miembros',
                                      '{1} miembros · {2}',
                                      [
                                        r['miembros'],
                                        (r['titulo'] as Map?)?['nombre'] ?? '',
                                      ],
                                    ),
                                  ),
                                  onChanged:
                                      ((r['miembros'] as num?)?.toInt() ?? 0) <
                                          _tamano
                                      ? null
                                      : (v) => setState(() {
                                          final id = (r['id'] as num).toInt();
                                          if (v == true &&
                                              _elegidos.length < maxRebanos) {
                                            _elegidos.add(id);
                                          } else {
                                            _elegidos.remove(id);
                                          }
                                        }),
                                ),
                              const SizedBox(height: 16),
                              AppButton(
                                id: 'competencia.crear_competencia_screen.enviar_invitaciones',
                                label: Interfaz.t(
                                  'competencia.crear_competencia_screen.enviar_invitaciones_2',
                                  'Enviar invitaciones',
                                ),
                                color: PlayfulColors.purple,
                                busy: _creando,
                                onPressed:
                                    _elegidos.isEmpty ||
                                        _creando ||
                                        maxEquipo < _op('equipo_min', 3)
                                    ? null
                                    : _crear,
                              ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
