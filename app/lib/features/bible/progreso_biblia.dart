import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/errores/errores.dart';
import '../../core/offline/copia_local.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/aviso_conexion.dart';
import '../desafio/insignia.dart';
import 'bible_repository.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/boton_servidor.dart';

/// Barra de cuánto leyó de la Biblia un jugador. Del propio jugador se ve
/// siempre (con el interruptor Público / Privado); de otro, solo si lo hizo
/// público o si están juntos en un reto de lectura del rebaño. Tocándola se
/// ven los libros y capítulos leídos.
class ProgresoBiblia extends StatefulWidget {
  const ProgresoBiblia({super.key, required this.pid});

  final String pid;

  @override
  State<ProgresoBiblia> createState() => _ProgresoBibliaState();
}

class _ProgresoBibliaState extends State<ProgresoBiblia> {
  Future<Map<String, dynamic>?>? _datos;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _datos ??= _cargar();
  }

  bool get _esMio => AppScope.of(context).auth.currentUser?.id == widget.pid;

  /// Lo del servidor; sin conexión, la última copia y (si es el propio
  /// jugador) los capítulos leídos del teléfono, que incluyen los de sin
  /// conexión.
  Future<Map<String, dynamic>?> _cargar() async {
    final app = AppScope.of(context);
    final esMio = _esMio;
    final copia = await CopiaLocal.traer(
      app,
      'biblia_progreso:${widget.pid}',
      () => app.client.rpc<dynamic>(
        'biblia_progreso',
        params: {'p_user': widget.pid},
      ),
    );
    final r = copia?.datos;
    if (r is Map) {
      final d = Map<String, dynamic>.from(r);
      return copia!.guardada && esMio ? _conLoLeido(d, app.capitulosLeidos) : d;
    }
    // Sin copia todavía: lo propio sale igual de lo leído en el teléfono.
    return esMio ? _conLoLeido({'ok': true}, app.capitulosLeidos) : null;
  }

  /// [d] con los capítulos leídos del teléfono ('GEN:12') sumados.
  static Map<String, dynamic> _conLoLeido(
    Map<String, dynamic> d,
    Set<String> leidos,
  ) {
    final libros = <String, Set<int>>{
      for (final e in Map<String, dynamic>.from(
        d['libros'] as Map? ?? const {},
      ).entries)
        e.key: {for (final c in e.value as List) (c as num).toInt()},
    };
    for (final ref in leidos) {
      final partes = ref.split(':');
      final cap = int.tryParse(partes.last);
      if (partes.length == 2 && cap != null) {
        (libros[partes.first] ??= {}).add(cap);
      }
    }
    return {
      ...d,
      'libros': {for (final e in libros.entries) e.key: e.value.toList()},
      'leidos': libros.values.fold<int>(0, (n, c) => n + c.length),
    };
  }

  Future<void> _cambiar(bool publica) async {
    // Público / privado lo guarda el servidor: sin conexión, se avisa.
    if (AppScope.of(context).offline) {
      await mostrarAvisoConexion(context);
      return;
    }
    try {
      await AppScope.of(context).client.rpc<dynamic>(
        'biblia_publica_cambiar',
        params: {'p_publica': publica},
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'progreso_biblia.cambiar');
    }
    if (mounted) setState(() => _datos = _cargar());
  }

  Future<void> _detalle(Map<String, dynamic> d) async {
    final libros = await BibleRepository().books();
    if (!mounted) return;
    final leidos = Map<String, dynamic>.from(d['libros'] as Map? ?? const {});
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.75,
          ),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final b in libros)
                Builder(
                  builder: (context) {
                    final caps = {
                      for (final c in (leidos[b.id] as List? ?? const []))
                        (c as num).toInt(),
                    };
                    return ExpansionTile(
                      title: Text('${b.name} · ${caps.length}/${b.chapters}'),
                      leading: Icon(
                        caps.length >= b.chapters
                            ? Icons.check_circle
                            : Icons.menu_book_outlined,
                        color: caps.length >= b.chapters
                            ? Colors.green
                            : AppColors.gold,
                      ),
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (var c = 1; c <= b.chapters; c++)
                              CircleAvatar(
                                radius: 15,
                                backgroundColor: caps.contains(c)
                                    ? Colors.green
                                    : AppColors.apagado,
                                child: Text(
                                  '$c',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: caps.contains(c)
                                        ? Colors.white
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
    future: _datos,
    builder: (context, snap) {
      final d = snap.data;
      if (d == null) return const SizedBox.shrink();
      final e = EstiloDesafio.de(context);
      final esMio = _esMio;
      if (d['ok'] != true) {
        return esMio
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  Interfaz.t(
                    'bible.progreso_biblia.su_lectura_de_la_biblia_es_p',
                    'Su lectura de la Biblia es privada.',
                  ),
                  style: e.suave,
                ),
              );
      }
      final leidos = (d['leidos'] as num?)?.toInt() ?? 0;
      final total = (d['total'] as num?)?.toInt() ?? 1189;
      final pct = total == 0 ? 0.0 : leidos / total;
      return Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(12),
        decoration: e.tarjeta(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BotonServidor(
              id: 'bible.progreso_biblia.toque_biblia_leida_pct_100_tostrin',
              child: InkWell(
                onTap: () => _detalle(d),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      Interfaz.f(
                        'bible.progreso_biblia.biblia_leida',
                        'Biblia leída: {1} %',
                        [(pct * 100).toStringAsFixed(pct < 0.1 ? 1 : 0)],
                      ),
                      style: e.nombre,
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: pct,
                        minHeight: 10,
                        backgroundColor: AppColors.apagado,
                        color: e.acento,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      Interfaz.f(
                        'bible.progreso_biblia.de_capitulos_toca_para_ver_el',
                        '{1} de {2} capítulos · toca para ver el detalle',
                        [leidos, total],
                      ),
                      style: e.suave,
                    ),
                  ],
                ),
              ),
            ),
            if (esMio)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  Interfaz.t(
                    'bible.progreso_biblia.mostrar_mi_progreso_a_los_de',
                    'Mostrar mi progreso a los demás',
                  ),
                ),
                subtitle: Text(
                  d['publica'] == true
                      ? Interfaz.t(
                          'bible.progreso_biblia.publico_lo_ve_quien_entra_a',
                          'Público: lo ve quien entra a tu perfil.',
                        )
                      : Interfaz.t(
                          'bible.progreso_biblia.privado_solo_tu_y_tu_rebano',
                          'Privado: solo tú (y tu rebaño durante un reto).',
                        ),
                ),
                value: d['publica'] == true,
                onChanged: _cambiar,
              ),
          ],
        ),
      );
    },
  );
}
