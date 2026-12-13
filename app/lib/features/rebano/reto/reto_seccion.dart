import 'semilla.dart';

import 'dart:async';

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
import 'crear_reto_screen.dart';
import 'liga_sabiduria_screen.dart';
import '../pendientes.dart';
import 'reto_datos.dart';
import 'reto_examen_screen.dart';
import 'titulo_brillante.dart';
import '../../../core/interfaz/boton_servidor.dart';
import '../../../core/interfaz/interfaz.dart';
import '../../../core/interfaz/pantalla_servidor.dart';

part 'partes/tarjetas.dart';

/// Semillas, reto del día y reto de lectura del rebaño (dentro de «Mi
/// rebaño»). Todo lo decide el servidor: aquí solo se muestra.
class RetoSeccion extends StatefulWidget {
  const RetoSeccion({super.key});

  @override
  State<RetoSeccion> createState() => _RetoSeccionState();
}

class _RetoSeccionState extends State<RetoSeccion> {
  Future<(DatosReto, RetoDia, SemillasRebano)?>? _datos;

  /// Nombres de los libros ('JOH' → 'Juan').
  Map<String, String> _libros = const {};

  RetoRepositorio get _repo => RetoRepositorio(AppScope.of(context).client);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _datos ??= _cargar();
  }

  Future<(DatosReto, RetoDia, SemillasRebano)?> _cargar() async {
    try {
      final repo = _repo;
      final libros = await BibleRepository().books();
      _libros = {for (final b in libros) b.id: b.name};
      return (await repo.ver(), await repo.dia(), await repo.semillas());
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'reto_seccion.cargar');
      return null;
    }
  }

  void _recargar() {
    if (mounted) setState(() => _datos = _cargar());
  }

  /// 'JOH:3' → 'Juan 3'; 'PSA:23:1-6' → 'Salmos 23:1-6'.
  String _nombre(String ref) {
    final p = ref.split(':');
    final libro = _libros[p.first] ?? p.first;
    return p.length > 2 ? '$libro ${p[1]}:${p[2]}' : '$libro ${p[1]}';
  }

  Future<void> _avisar(Map<String, dynamic> r, String porDefecto) async {
    if (r['ok'] == true || !mounted) return;
    await showGameDialog(
      context,
      title: Interfaz.t('reto.reto_seccion.no_se_pudo', 'No se pudo'),
      message: MensajesServidor.de(r['reason'] as String?, porDefecto),
    );
  }

  Future<void> _leer(String ref, {String tipo = 'capitulo'}) async {
    final leyo = await Navigator.of(context).push<bool>(
      RutaServidor<bool>(
        builder: (_) => LecturaLamparaScreen(ref: ref, tipo: tipo),
      ),
    );
    // Leído: el reto del día queda hecho ya, en esta pantalla y en toda la
    // app; lo demás se pone al día por detrás, sin vaciar la pantalla.
    if (leyo == true && tipo == 'dia') {
      Pendientes.instancia.retoDiaHecho();
      final d = await _datos;
      if (d != null && mounted) {
        d.$2.hecho = true;
        setState(() {});
      }
    }
    _recargarCallado();
  }

  /// Trae lo nuevo sin vaciar lo que se ve mientras tanto.
  void _recargarCallado() {
    unawaited(
      _cargar().then((d) {
        if (mounted && d != null) setState(() => _datos = Future.value(d));
      }),
    );
  }

  Future<void> _elegirCapitulo(Reto r) async {
    final ref = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            children: [
              Text(
                Interfaz.t(
                  'reto.reto_seccion.que_capitulo_lees',
                  '¿Qué capítulo lees?',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              for (final c in r.capitulos)
                ListTile(
                  leading: Icon(
                    r.misLeidos.contains(c)
                        ? Icons.check_circle
                        : Icons.menu_book_outlined,
                    color: r.misLeidos.contains(c)
                        ? PlayfulColors.green
                        : AppColors.gold,
                  ),
                  title: Text(_nombre(c)),
                  subtitle: r.misLeidos.contains(c)
                      ? Text(
                          Interfaz.t('reto.reto_seccion.ya_leido', 'Ya leído'),
                        )
                      : null,
                  onTap: () => Navigator.pop(context, c),
                ),
            ],
          ),
        ),
      ),
    );
    if (ref != null && mounted) await _leer(ref);
  }

  Future<void> _toque(ParticipanteReto p, List<String> mensajes) async {
    final i = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                Interfaz.f('reto.reto_seccion.animo_para', 'Ánimo para {1}', [
                  p.nombre,
                ]),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            for (var j = 0; j < mensajes.length; j++)
              ListTile(
                leading: const Icon(Icons.favorite, color: PlayfulColors.red),
                title: Text(mensajes[j]),
                onTap: () => Navigator.pop(context, j),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (i == null || !mounted) return;
    try {
      final r = await _repo.toque(p.pid, i);
      if (!mounted) return;
      if (r['ok'] == true) {
        showGameToast(
          context,
          Interfaz.f(
            'reto.reto_seccion.le_mandaste_animo_a',
            'Le mandaste ánimo a {1}',
            [p.nombre],
          ),
        );
        _recargar();
      } else {
        await _avisar(
          r,
          Interfaz.t(
            'reto.reto_seccion.no_se_pudo_mandar',
            'No se pudo mandar.',
          ),
        );
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'reto_seccion.toque');
    }
  }

  Future<void> _accion(
    Future<Map<String, dynamic>> Function() llamada,
    String porDefecto,
  ) async {
    try {
      final r = await llamada();
      await _avisar(r, porDefecto);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'reto_seccion.accion');
      if (mounted) {
        showGameToast(
          context,
          Interfaz.t(
            'reto.reto_seccion.no_hay_conexion_intenta_de_n',
            'No hay conexión. Intenta de nuevo.',
          ),
        );
      }
    }
    _recargar();
  }

  Future<void> _cambiarDias(Reto r, DatosReto d) async {
    final dias = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(
          Interfaz.t(
            'reto.reto_seccion.cuantos_dias_dura_el_reto',
            '¿Cuántos días dura el reto?',
          ),
        ),
        children: [
          for (var n = d.diasMin; n <= d.diasMax; n++)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, n),
              child: Text(
                Interfaz.f('reto.reto_seccion.dias', '{1} días', [n]),
                style: const TextStyle(fontSize: 18),
              ),
            ),
        ],
      ),
    );
    if (dias == null || !mounted) return;
    await _accion(
      () => _repo.editar(r.id, dias),
      Interfaz.t('reto.reto_seccion.no_se_pudo_cambiar', 'No se pudo cambiar.'),
    );
  }

  /// El pastor elige el pasaje del reto del día de su rebaño (solo hoy).
  Future<void> _elegirPasaje() async {
    final libros = await BibleRepository().books();
    if (!mounted) return;
    var libro = libros.where((b) => b.id == 'PSA').firstOrNull ?? libros.first;
    var capitulo = 1;
    var desde = 1;
    var hasta = 5;
    // Arranca con lo que menos leyó el rebaño (y que no propuso antes).
    var sugerido = false;
    try {
      final s = await RetoRepositorio(AppScope.of(context).client)
          .pasajeSugerido();
      final b = libros.where((x) => x.id == s['libro']).firstOrNull;
      if (b != null) {
        libro = b;
        capitulo = (s['capitulo'] as num?)?.toInt() ?? 1;
        desde = (s['desde'] as num?)?.toInt() ?? 1;
        hasta = (s['hasta'] as num?)?.toInt() ?? desde;
        sugerido = true;
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'reto_seccion.pasaje_sugerido');
    }
    if (!mounted) return;
    final si = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, cambiar) {
          DropdownButton<int> numero(int valor, int max, ValueChanged<int> f) =>
              DropdownButton<int>(
                value: valor.clamp(1, max),
                items: [
                  for (var n = 1; n <= max; n++)
                    DropdownMenuItem(value: n, child: Text('$n')),
                ],
                onChanged: (n) => cambiar(() => f(n ?? 1)),
              );
          return AlertDialog(
            title: Text(
              Interfaz.t('reto.reto_seccion.pasaje_de_hoy', 'Pasaje de hoy'),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (sugerido)
                  Text(
                    Interfaz.t(
                      'reto.reto_seccion.te_sugerimos_lo_que_menos_leyo',
                      'Te sugerimos lo que menos leyó tu rebaño (unos 30 segundos). Podés cambiarlo.',
                    ),
                  ),
                DropdownButton<BibleBook>(
                  value: libro,
                  isExpanded: true,
                  items: [
                    for (final b in libros)
                      DropdownMenuItem(value: b, child: Text(b.name)),
                  ],
                  onChanged: (b) => cambiar(() {
                    libro = b ?? libro;
                    capitulo = 1;
                  }),
                ),
                Row(
                  children: [
                    Text(Interfaz.t('reto.reto_seccion.capitulo', 'Capítulo ')),
                    numero(capitulo, libro.chapters, (n) => capitulo = n),
                  ],
                ),
                Row(
                  children: [
                    Text(
                      Interfaz.t('reto.reto_seccion.versiculos', 'Versículos '),
                    ),
                    numero(desde, 176, (n) {
                      desde = n;
                      if (hasta < n) hasta = n;
                    }),
                    Text(Interfaz.t('reto.reto_seccion.al', ' al ')),
                    numero(hasta, 176, (n) {
                      hasta = n;
                      if (desde > n) desde = n;
                    }),
                  ],
                ),
              ],
            ),
            actions: [
              BotonServidor(
                id: 'reto.reto_seccion.cancelar',
                child: TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(
                    Interfaz.t('reto.reto_seccion.cancelar_2', 'Cancelar'),
                  ),
                ),
              ),
              BotonServidor(
                id: 'reto.reto_seccion.elegir',
                child: TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(
                    Interfaz.t('reto.reto_seccion.elegir_2', 'Elegir'),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
    if (si != true || !mounted) return;
    await _accion(
      () async {
        final r = await AppScope.of(context).client.rpc<dynamic>(
          'reto_dia_fijar',
          params: {
            'p_libro': libro.id,
            'p_capitulo': capitulo,
            'p_desde': desde,
            'p_hasta': hasta,
          },
        );
        return r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
      },
      Interfaz.t(
        'reto.reto_seccion.no_se_pudo_elegir_el_pasaje',
        'No se pudo elegir el pasaje.',
      ),
    );
  }

  Future<void> _cancelar(Reto r) async {
    final si = await showGameDialog(
      context,
      title: Interfaz.t(
        'reto.reto_seccion.cancelar_el_reto',
        '¿Cancelar el reto?',
      ),
      message: Interfaz.t(
        'reto.reto_seccion.nadie_gana_semillas_nuevas_e',
        'Nadie gana semillas nuevas en este reto. El próximo se puede crear una semana después de que empezó este.',
      ),
      confirmLabel: Interfaz.t(
        'reto.reto_seccion.cancelar_reto',
        'Cancelar reto',
      ),
      cancelLabel: Interfaz.t('reto.reto_seccion.volver', 'Volver'),
    );
    if (si && mounted) {
      await _accion(
        () => _repo.cancelar(r.id),
        Interfaz.t(
          'reto.reto_seccion.no_se_pudo_cancelar',
          'No se pudo cancelar.',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<(DatosReto, RetoDia, SemillasRebano)?>(
        future: _datos,
        builder: (context, snap) {
          final d = snap.data;
          if (d == null) return const SizedBox.shrink();
          final (reto, dia, semillas) = d;
          final e = EstiloDesafio.de(context);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              _semillas(e, semillas),
              const SizedBox(height: 10),
              _retoDia(e, dia, reto.soyPastor),
              const SizedBox(height: 10),
              _reto(e, reto),
            ],
          );
        },
      );
}
