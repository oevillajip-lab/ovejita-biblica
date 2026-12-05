import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/app_scope.dart';
import '../../../core/errores/errores.dart';
import '../../../core/servidor/mensajes_servidor.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_style.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/aviso_conexion.dart';
import '../../../core/ui/game_dialog.dart';
import 'fondo_compartir.dart';
import '../../../core/interfaz/interfaz.dart';

/// Comparte un versículo como imagen (con el logo de Ovi repetido apenas
/// visible de fondo, armado desde el servidor: fondo_compartir.dart) y el mensaje con el enlace del juego. El servidor decide
/// si se puede (dos por día, el segundo 12 horas después) y lo cuenta.
Future<void> compartirVersiculo(
  BuildContext context, {
  required String libro,
  required String nombreLibro,
  required int capitulo,
  required int versiculo,
  required String texto,
  required String version,
}) async {
  final app = AppScope.of(context);
  Map<String, dynamic> estado;
  try {
    final r = await app.client.rpc<dynamic>('compartir_estado');
    estado = r is Map ? Map<String, dynamic>.from(r) : const {};
  } catch (fallo, pila) {
    Errores.anotar(fallo, pila, 'compartir.estado');
    if (context.mounted) await mostrarAvisoConexion(context);
    return;
  }
  if (!context.mounted) return;
  final libre = DateTime.tryParse('${estado['libre_desde']}')?.toLocal();
  if (libre != null) {
    await showGameDialog(
      context,
      title: Interfaz.t(
        'bible.compartir_versiculo.ya_compartiste_hace_poco',
        'Ya compartiste hace poco',
      ),
      message: Interfaz.f(
        'compartir.compartir_versiculo.podras_compartir_otro_versiculo',
        'Podrás compartir otro versículo {1}.',
        [_falta(libre)],
      ),
    );
    return;
  }
  final cita = '$nombreLibro $capitulo:$versiculo';
  final mensaje = ('${estado['mensaje'] ?? '«{texto}» — {cita}\n{enlace}'}')
      .replaceAll('{texto}', texto)
      .replaceAll('{cita}', cita)
      .replaceAll('{enlace}', '${estado['enlace'] ?? ''}');
  await showDialog<void>(
    context: context,
    builder: (_) => _Vista(
      ref: '$libro:$capitulo:$versiculo',
      cita: cita,
      texto: texto,
      version: version,
      mensaje: mensaje,
    ),
  );
}

String _falta(DateTime hora) {
  final m = hora.difference(DateTime.now()).inMinutes;
  if (m < 60) {
    return Interfaz.f('compartir.compartir_versiculo.en_min', 'en {1} min', [
      math.max(1, m),
    ]);
  }
  return Interfaz.f('compartir.compartir_versiculo.en_h', 'en {1} h', [
    (m / 60).ceil(),
  ]);
}

/// Vista previa: se elige cuadrado o historia y se comparte.
class _Vista extends StatefulWidget {
  const _Vista({
    required this.ref,
    required this.cita,
    required this.texto,
    required this.version,
    required this.mensaje,
  });

  final String ref;
  final String cita;
  final String texto;
  final String version;
  final String mensaje;

  @override
  State<_Vista> createState() => _VistaState();
}

class _VistaState extends State<_Vista> {
  final _llave = GlobalKey();
  bool _historia = false;
  bool _enviando = false;

  /// El fondo (servidor); hasta que llega no se comparte.
  FondoCompartir? _fondo;

  @override
  void initState() {
    super.initState();
    FondoCompartir.cargar().then((f) {
      if (mounted) setState(() => _fondo = f);
    });
  }

  Future<void> _compartir() async {
    setState(() => _enviando = true);
    final app = AppScope.of(context);
    try {
      final r = await app.client.rpc<dynamic>(
        'compartir_versiculo',
        params: {
          'p_ref': widget.ref,
          'p_version': widget.version,
          'p_formato': _historia ? 'historia' : 'cuadrado',
        },
      );
      if (r is Map && r['ok'] != true) {
        if (!mounted) return;
        setState(() => _enviando = false);
        await showGameDialog(
          context,
          title: Interfaz.t(
            'bible.compartir_versiculo.no_se_pudo_compartir',
            'No se pudo compartir',
          ),
          message: MensajesServidor.de(
            r['reason'] as String?,
            Interfaz.t(
              'compartir.compartir_versiculo.intenta_de_nuevo_mas_tarde',
              'Intenta de nuevo más tarde.',
            ),
          ),
        );
        return;
      }
      final boundary =
          _llave.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final imagen = await boundary.toImage(
        pixelRatio: 1080 / boundary.size.width,
      );
      final datos = await imagen.toByteData(format: ui.ImageByteFormat.png);
      if (datos == null) return;
      final dir = await getTemporaryDirectory();
      final archivo = File('${dir.path}/ovi_versiculo.png');
      await archivo.writeAsBytes(datos.buffer.asUint8List());
      await SharePlus.instance.share(
        ShareParams(text: widget.mensaje, files: [XFile(archivo.path)]),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'compartir.enviar');
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ninos = AppStyleData.of(context).isPlayful;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: Padding(
        padding: EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(
                    Interfaz.t(
                      'bible.compartir_versiculo.cuadrado',
                      'Cuadrado',
                    ),
                  ),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(
                    Interfaz.t(
                      'bible.compartir_versiculo.historia',
                      'Historia',
                    ),
                  ),
                ),
              ],
              selected: {_historia},
              onSelectionChanged: (s) => setState(() => _historia = s.first),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: FittedBox(
                child: RepaintBoundary(
                  key: _llave,
                  child: SizedBox(
                    width: 360,
                    height: _historia ? 640 : 360,
                    child: _Tarjeta(
                      fondo: _fondo ?? FondoCompartir(),
                      cita: widget.cita,
                      texto: widget.texto,
                      version: widget.version,
                      ninos: ninos,
                      semilla: widget.ref.hashCode,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppButton(
              id: 'bible.compartir_versiculo.compartir',
              label: Interfaz.t(
                'bible.compartir_versiculo.compartir_2',
                'Compartir',
              ),
              color: PlayfulColors.green,
              busy: _enviando || _fondo == null,
              icon: const Icon(Icons.share_rounded),
              onPressed: _enviando || _fondo == null ? null : _compartir,
            ),
          ],
        ),
      ),
    );
  }
}

/// La imagen: marca de fondo apenas visible, versículo, cita, versión y
/// logo.
class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.fondo,
    required this.cita,
    required this.texto,
    required this.version,
    required this.ninos,
    required this.semilla,
  });

  final FondoCompartir fondo;
  final String cita;
  final String texto;
  final String version;
  final bool ninos;
  final int semilla;

  @override
  Widget build(BuildContext context) {
    final acento = ninos ? PlayfulColors.orange : AppColors.gold;
    final largo = texto.length;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(
          color: ninos ? PlayfulColors.outline : AppColors.goldSoft,
          width: ninos ? 6 : 3,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: MosaicoMarca(fondo, semilla)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 26, 26, 18),
            child: Column(
              children: [
                const Spacer(),
                Text(
                  '«$texto»',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: largo > 260 ? 15 : (largo > 140 ? 18 : 22),
                    height: 1.35,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  cita,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: acento,
                  ),
                ),
                Text(
                  version,
                  style: TextStyle(
                    fontSize: 10,
                    color: AppColors.textSecondary,
                  ),
                ),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (fondo.marca case final marca?)
                      RawImage(image: marca, height: 28)
                    else
                      Image.asset(FondoCompartir.logoApp, height: 28),
                    if (fondo.textoAbajo.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        fondo.textoAbajo,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
