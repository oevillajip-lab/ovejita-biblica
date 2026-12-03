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
import 'lectura_rebano.dart';
import 'reto_datos.dart';

/// El pastor arma el reto: un libro, desde qué capítulo hasta cuál, y
/// cuántos días dura (el servidor valida todo).
class CrearRetoScreen extends StatefulWidget {
  const CrearRetoScreen({
    super.key,
    required this.diasMin,
    required this.diasMax,
  });

  final int diasMin;
  final int diasMax;

  @override
  State<CrearRetoScreen> createState() => _CrearRetoScreenState();
}

class _CrearRetoScreenState extends State<CrearRetoScreen> {
  List<BibleBook> _libros = const [];
  BibleBook? _libro;
  int _desde = 1;
  int _hasta = 1;
  late int _dias = widget.diasMin;
  bool _creando = false;

  /// Qué leyó el rebaño del libro elegido.
  List<CapituloRebano> _lectura = const [];
  int _miembros = 0;

  static const _maximo = 60;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final libros = await BibleRepository().books();
      if (!mounted) return;
      setState(() {
        _libros = libros;
        _libro = libros.where((b) => b.id == 'JOH').firstOrNull ?? libros.first;
        _hasta = 3;
      });
      await _cargarLectura();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'crear_reto.cargar');
    }
  }

  Future<void> _cargarLectura() async {
    final libro = _libro;
    if (libro == null) return;
    try {
      final r = await RetoRepositorio(AppScope.of(context).client)
          .lectura(libro.id);
      if (!mounted || _libro != libro) return;
      setState(() {
        _miembros = (r['miembros'] as num?)?.toInt() ?? 0;
        _lectura = [
          for (final c in (r['capitulos'] as List?) ?? const [])
            CapituloRebano(Map<String, dynamic>.from(c as Map)),
        ];
      });
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'crear_reto.lectura');
    }
  }

  void _menosLeido() {
    final tramo = loMenosLeido(_lectura, _hasta - _desde + 1);
    if (tramo == null) return;
    setState(() {
      _desde = tramo.$1;
      _hasta = tramo.$2;
    });
  }

  List<String> get _capitulos {
    final l = _libro;
    if (l == null || _hasta < _desde) return const [];
    return [for (var c = _desde; c <= _hasta; c++) '${l.id}:$c'];
  }

  Future<void> _crear() async {
    final caps = _capitulos;
    if (caps.isEmpty) return;
    setState(() => _creando = true);
    Map<String, dynamic> r;
    try {
      r = await RetoRepositorio(AppScope.of(context).client).crear(caps, _dias);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'crear_reto.crear');
      r = const {'ok': false};
    }
    if (!mounted) return;
    setState(() => _creando = false);
    if (r['ok'] == true) {
      await showGameDialog(
        context,
        title: '¡Reto creado!',
        message: 'Les avisamos a todos los del rebaño. ¡A leer!',
        confirmLabel: '¡Vamos!',
      );
      if (mounted) Navigator.of(context).pop();
      return;
    }
    await showGameDialog(
      context,
      title: 'No se pudo crear',
      message: MensajesServidor.de(
        r['reason'] as String?,
        'Revisa tu conexión e intenta de nuevo.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final libro = _libro;
    final caps = _capitulos;
    return AyudaAlEntrar(
      clave: 'crear_reto',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                const GameTopBar(title: 'Nuevo reto de lectura'),
                Expanded(
                  child: libro == null
                      ? const Center(child: CircularProgressIndicator())
                      : ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: e.tarjeta(),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text('Libro', style: e.nombre),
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
                                    onChanged: (b) {
                                      setState(() {
                                        _libro = b;
                                        _desde = 1;
                                        _hasta = (b?.chapters ?? 1).clamp(1, 3);
                                        _lectura = const [];
                                      });
                                      _cargarLectura();
                                    },
                                  ),
                                  const SizedBox(height: 10),
                                  Text('Capítulos', style: e.nombre),
                                  Row(
                                    children: [
                                      const Text('Desde '),
                                      _numero(
                                        _desde,
                                        libro.chapters,
                                        (n) => setState(() {
                                          _desde = n;
                                          if (_hasta < n) _hasta = n;
                                        }),
                                      ),
                                      const Text('  hasta '),
                                      _numero(
                                        _hasta,
                                        libro.chapters,
                                        (n) => setState(() {
                                          _hasta = n;
                                          if (_desde > n) _desde = n;
                                        }),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    caps.length > _maximo
                                        ? 'Máximo $_maximo capítulos por reto.'
                                        : '${caps.length} capítulos',
                                    style: e.suave,
                                  ),
                                  if (_lectura.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    LecturaRebanoGrilla(
                                      capitulos: _lectura,
                                      miembros: _miembros,
                                      desde: _desde,
                                      hasta: _hasta,
                                      onElegir: (c) => setState(() {
                                        final largo = _hasta - _desde;
                                        _desde = c;
                                        _hasta = (c + largo).clamp(
                                          c,
                                          libro.chapters,
                                        );
                                      }),
                                    ),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: TextButton.icon(
                                        onPressed: _menosLeido,
                                        icon: const Icon(Icons.auto_awesome),
                                        label: const Text(
                                          'Elegir lo que menos leyeron',
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 10),
                                  Text('Días', style: e.nombre),
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      for (
                                        var n = widget.diasMin;
                                        n <= widget.diasMax;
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
                                  const SizedBox(height: 6),
                                  Text(
                                    'Al terminar los días se abre el examen '
                                    'final con preguntas de ese libro.',
                                    style: e.suave,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            AppButton(
                              label: 'Crear reto',
                              color: PlayfulColors.orange,
                              busy: _creando,
                              onPressed:
                                  caps.isEmpty ||
                                      caps.length > _maximo ||
                                      _creando
                                  ? null
                                  : _crear,
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _numero(int valor, int maximo, ValueChanged<int> cambio) =>
      DropdownButton<int>(
        value: valor,
        items: [
          for (var n = 1; n <= maximo; n++)
            DropdownMenuItem(value: n, child: Text('$n')),
        ],
        onChanged: (n) {
          if (n != null) cambio(n);
        },
      );
}
