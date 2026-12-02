import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../resources/recursos.dart';
import '../theme/app_colors.dart';
import '../theme/app_style.dart';
import 'game_dialog.dart';
import '../servidor/mensajes_servidor.dart';

/// Dibujo de "sin conexión": nube tachada en un círculo suave. Usa solo lo
/// que trae el APK, así se ve aunque no haya nada descargado.
class SinConexionDibujo extends StatelessWidget {
  const SinConexionDibujo({super.key, this.size = 96});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFEAF4FF),
        border: Border.all(color: const Color(0xFFB9D7F5), width: 3),
      ),
      child: Icon(
        Icons.cloud_off_rounded,
        size: size * 0.55,
        color: PlayfulColors.blue,
      ),
    );
  }
}

/// Avisa, con el diseño del juego, que para seguir hace falta internet.
Future<void> mostrarAvisoConexion(
  BuildContext context, {
  String titulo = 'Necesitas conexión',
  String mensaje =
      'Para esto hace falta conectarse a internet y descargar lo que '
      'falta. Cuando tengas conexión, vuelve a intentarlo.',
}) => showGameDialog(
  context,
  title: titulo,
  message: mensaje,
  picture: const SinConexionDibujo(),
);

/// Desafiar pide conexión: sin internet avisa y devuelve false (el servidor
/// tampoco acepta un desafío que no llegue en el momento).
Future<bool> conConexionParaDesafiar(BuildContext context) async {
  if (!(AppScope.maybeOf(context)?.offline ?? false)) return true;
  await mostrarAvisoConexion(
    context,
    mensaje: MensajesServidor.de(
      'sin_conexion_desafio',
      'Necesitas conexión a internet para desafiar.',
    ),
  );
  return false;
}

/// Antes de abrir algo: se fija que estén en el teléfono todos sus recursos
/// ([claves]; si no se dan, todo lo básico del juego). Si falta algo y hay
/// conexión, lo descarga mostrando el avance; si no hay conexión, avisa.
/// Devuelve true si se puede abrir. Nunca se abre nada a medias.
Future<bool> asegurarRecursos(
  BuildContext context, {
  Iterable<String>? claves,
}) async {
  final r = Recursos.instance;
  bool listo() => claves == null ? r.completo : r.tiene(claves);
  if (listo()) return true;
  // Sin conexión no hay cómo bajar lo que falta: aviso directo.
  if (AppScope.maybeOf(context)?.offline ?? false) {
    await mostrarAvisoConexion(context);
    return false;
  }
  unawaited(r.actualizar());
  if (claves != null) {
    for (final c in claves) {
      unawaited(r.obtener(c));
    }
  }
  if (!context.mounted) return false;
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _Descargando(listo: listo),
  );
  if (ok == true) return true;
  if (context.mounted) await mostrarAvisoConexion(context);
  return false;
}

/// Ventana mientras se baja lo que falta: avanza sola y se cierra al
/// terminar; si en un rato no avanza (sin conexión), se cierra con false.
class _Descargando extends StatefulWidget {
  const _Descargando({required this.listo});

  final bool Function() listo;

  @override
  State<_Descargando> createState() => _DescargandoState();
}

class _DescargandoState extends State<_Descargando> {
  Timer? _timer;
  int _quieto = 0;
  int _ultimo = -1;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      final p = Recursos.instance.progreso.value;
      if (widget.listo()) {
        Navigator.of(context).pop(true);
        return;
      }
      _quieto = p.listos == _ultimo ? _quieto + 1 : 0;
      _ultimo = p.listos;
      // 12 segundos sin bajar nada: no hay conexión.
      if (_quieto >= 24) Navigator.of(context).pop(false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ValueListenableBuilder<RecursosProgreso>(
          valueListenable: Recursos.instance.progreso,
          builder: (context, p, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_download_rounded,
                size: 56,
                color: playful ? PlayfulColors.green : AppColors.textPrimary,
              ),
              const SizedBox(height: 12),
              const Text(
                'Preparando todo…',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: p.fraccion,
                  minHeight: 10,
                  color: PlayfulColors.green,
                  backgroundColor: const Color(0xFFE3DED3),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${(p.fraccion * 100).round()}%',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Aviso dentro de una pantalla de premios: se ganó, pero llega al volver
/// la conexión.
class PremioPendienteAviso extends StatelessWidget {
  const PremioPendienteAviso({super.key});

  @override
  Widget build(BuildContext context) {
    // Tarjeta clara propia: se lee igual sobre fondo blanco u oscuro.
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF5FAFF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFB9D7F5), width: 2.5),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SinConexionDibujo(size: 44),
          SizedBox(width: 12),
          Flexible(
            child: Text(
              '¡Lo lograste! Recibirás tu premio cuando vuelvas a tener '
              'conexión.',
              style: TextStyle(
                fontSize: 15.5,
                height: 1.3,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Aviso arriba de una pantalla que se abrió sin conexión: lo que se ve es
/// lo último guardado en el teléfono. Mismo dibujo y tarjeta que el aviso de
/// premio pendiente.
class CopiaGuardadaAviso extends StatelessWidget {
  const CopiaGuardadaAviso({
    super.key,
    this.texto =
        'Sin conexión: ves lo último guardado. Se actualiza solo cuando '
        'vuelva internet.',
  });

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF5FAFF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFB9D7F5), width: 2.5),
      ),
      child: Row(
        children: [
          const SinConexionDibujo(size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(
                fontSize: 15,
                height: 1.3,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pantalla que nunca se pudo traer (sin conexión y sin nada guardado):
/// el dibujo de sin conexión con su explicación, en vez de cargar sin fin.
class SinCopiaAviso extends StatelessWidget {
  const SinCopiaAviso({super.key, required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFFF5FAFF),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFB9D7F5), width: 2.5),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SinConexionDibujo(),
              const SizedBox(height: 14),
              Text(
                texto,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.3,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
