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
import 'reto_datos.dart';
import 'reto_examen_screen.dart';
import 'titulo_brillante.dart';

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
      title: 'No se pudo',
      message: MensajesServidor.de(r['reason'] as String?, porDefecto),
    );
  }

  Future<void> _leer(String ref, {String tipo = 'capitulo'}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LecturaLamparaScreen(ref: ref, tipo: tipo),
      ),
    );
    _recargar();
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
              const Text(
                '¿Qué capítulo lees?',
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
                      ? const Text('Ya leído')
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
                'Ánimo para ${p.nombre}',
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
        showGameToast(context, 'Le mandaste ánimo a ${p.nombre}');
        _recargar();
      } else {
        await _avisar(r, 'No se pudo mandar.');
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
      if (mounted) showGameToast(context, 'No hay conexión. Intenta de nuevo.');
    }
    _recargar();
  }

  Future<void> _cambiarDias(Reto r, DatosReto d) async {
    final dias = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('¿Cuántos días dura el reto?'),
        children: [
          for (var n = d.diasMin; n <= d.diasMax; n++)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, n),
              child: Text('$n días', style: const TextStyle(fontSize: 18)),
            ),
        ],
      ),
    );
    if (dias == null || !mounted) return;
    await _accion(() => _repo.editar(r.id, dias), 'No se pudo cambiar.');
  }

  Future<void> _cancelar(Reto r) async {
    final si = await showGameDialog(
      context,
      title: '¿Cancelar el reto?',
      message:
          'Nadie gana semillas nuevas en este reto. El próximo se puede crear '
          'una semana después de que empezó este.',
      confirmLabel: 'Cancelar reto',
      cancelLabel: 'Volver',
    );
    if (si && mounted) {
      await _accion(() => _repo.cancelar(r.id), 'No se pudo cancelar.');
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
              _retoDia(e, dia),
              const SizedBox(height: 10),
              _reto(e, reto),
            ],
          );
        },
      );

  Widget _semillas(EstiloDesafio e, SemillasRebano s) {
    final miembros = [...s.miembros]
      ..sort(
        (a, b) => ((b['mes'] as num?) ?? 0).compareTo((a['mes'] as num?) ?? 0),
      );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: e.tarjeta(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TituloBrillante(
                nombre: s.tituloNombre,
                color: s.tituloColor,
                tamano: 18,
              ),
              const Spacer(),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const LigaSabiduriaScreen(),
                  ),
                ),
                child: const Text('Liga de Sabiduría'),
              ),
            ],
          ),
          Text(
            '${s.mes} semillas este mes · ${s.total} en total',
            style: e.suave,
          ),
          const SizedBox(height: 6),
          for (final m in miembros.take(5))
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${m['nombre']}${m['es_yo'] == true ? ' (tú)' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: m['es_yo'] == true
                          ? FontWeight.w900
                          : FontWeight.w600,
                      color: e.texto,
                    ),
                  ),
                ),
                Text(
                  '${m['mes']} 🌱',
                  style: TextStyle(fontWeight: FontWeight.w800, color: e.texto),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _retoDia(EstiloDesafio e, RetoDia d) => Container(
    padding: const EdgeInsets.all(14),
    decoration: e.tarjeta(destacar: !d.hecho),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Reto del día', style: e.nombre),
              Text(
                '${_nombre(d.ref)} · ${d.segundos} s · +${d.semillas} semillas',
                style: e.suave,
              ),
            ],
          ),
        ),
        SizedBox(
          width: 110,
          child: AppButton(
            label: d.hecho ? '¡Hecho!' : 'Leer',
            color: PlayfulColors.green,
            compact: true,
            onPressed: d.hecho ? null : () => _leer(d.ref, tipo: 'dia'),
          ),
        ),
      ],
    ),
  );

  Widget _reto(EstiloDesafio e, DatosReto d) {
    final r = d.reto;
    if (r == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: e.tarjeta(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Reto de lectura', style: e.nombre),
            const SizedBox(height: 4),
            Text(
              d.puedeCrear
                  ? 'Elige capítulos y días: tu rebaño lee, gana semillas y al '
                        'final hay un examen.'
                  : d.soyPastor && d.proximoDesde != null
                  ? 'Podrás crear el próximo reto ${faltaPara(d.proximoDesde!)}.'
                  : 'Cuando el pastor cree un reto, aparece aquí.',
              style: e.suave,
            ),
            if (d.puedeCrear) ...[
              const SizedBox(height: 10),
              AppButton(
                label: 'Crear reto de lectura',
                color: PlayfulColors.orange,
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CrearRetoScreen(
                        diasMin: d.diasMin,
                        diasMax: d.diasMax,
                      ),
                    ),
                  );
                  _recargar();
                },
              ),
            ],
          ],
        ),
      );
    }
    final total = r.capitulos.length;
    final mios = r.misLeidos.length;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: e.tarjeta(destacar: r.estado != 'cerrado'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Reto de lectura', style: e.nombre),
          Text(switch (r.estado) {
            'lectura' => '$total capítulos · termina ${faltaPara(r.hasta)}',
            'examen' => 'Examen final · cierra ${faltaPara(r.examenHasta)}',
            _ =>
              r.ganador == null
                  ? 'Terminó el reto.'
                  : '¡Terminó! Ganó ${r.ganador}.',
          }, style: e.suave),
          if (r.unido) ...[
            const SizedBox(height: 8),
            Text('Tu lectura: $mios de $total', style: e.suave),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : mios / total,
                minHeight: 10,
                backgroundColor: AppColors.apagado,
                color: e.acento,
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (r.estado == 'lectura' && !r.unido)
            AppButton(
              label: 'Unirme al reto',
              color: PlayfulColors.green,
              onPressed: () =>
                  _accion(() => _repo.unirse(r.id), 'No se pudo unir.'),
            )
          else if (r.estado == 'lectura')
            AppButton(
              label: mios >= total ? '¡Leíste todo!' : 'Leer un capítulo',
              color: PlayfulColors.green,
              onPressed: mios >= total ? null : () => _elegirCapitulo(r),
            )
          else if (r.estado == 'examen' &&
              r.unido &&
              !r.examenHecho &&
              r.preguntas > 0)
            AppButton(
              label: 'Hacer el examen',
              color: PlayfulColors.orange,
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RetoExamenScreen(retoId: r.id),
                  ),
                );
                _recargar();
              },
            ),
          const SizedBox(height: 8),
          for (final p in r.participantes)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${p.nombre}${p.esYo ? ' (tú)' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: e.texto,
                          ),
                        ),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: total == 0 ? 0 : p.leidos / total,
                            minHeight: 6,
                            backgroundColor: AppColors.apagado,
                            color: e.acento,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    r.estado == 'lectura'
                        ? '${p.leidos}/$total'
                        : '${p.leidos} · ${p.aciertos}✓',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: e.texto,
                    ),
                  ),
                  if (r.estado == 'lectura' && r.unido && !p.esYo)
                    IconButton(
                      tooltip: p.toqueHoy
                          ? 'Ya le mandaste ánimo hoy'
                          : 'Ánimo',
                      onPressed: p.toqueHoy ? null : () => _toque(p, d.toques),
                      icon: Icon(
                        Icons.waving_hand,
                        color: p.toqueHoy
                            ? AppColors.textSecondary
                            : PlayfulColors.orange,
                      ),
                    ),
                ],
              ),
            ),
          if (d.soyPastor && r.estado == 'lectura')
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => _cambiarDias(r, d),
                    child: const Text('Cambiar días'),
                  ),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: () => _cancelar(r),
                    child: const Text(
                      'Cancelar reto',
                      style: TextStyle(color: AppColors.error),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
