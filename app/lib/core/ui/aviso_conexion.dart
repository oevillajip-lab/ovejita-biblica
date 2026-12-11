import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../resources/recursos.dart';
import '../theme/app_colors.dart';
import '../theme/app_style.dart';
import 'game_dialog.dart';
import '../servidor/mensajes_servidor.dart';
import '../interfaz/boton_servidor.dart';
import '../interfaz/interfaz.dart';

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
  String? titulo,
  String? mensaje,
}) {
  mensaje ??= Interfaz.t(
    'ui.aviso_conexion.para_esto_hace_falta_conectarse_a',
    'Para esto hace falta conectarse a internet y descargar lo que falta. Cuando tengas conexión, vuelve a intentarlo.',
  );
  titulo ??= Interfaz.t(
    'ui.aviso_conexion.necesitas_conexion',
    'Necesitas conexión',
  );
  return showGameDialog(
    context,
    title: titulo,
    message: mensaje,
    picture: const SinConexionDibujo(),
  );
}

/// Desafiar pide conexión: sin internet avisa y devuelve false (el servidor
/// tampoco acepta un desafío que no llegue en el momento).
Future<bool> conConexionParaDesafiar(BuildContext context) async {
  if (!(AppScope.maybeOf(context)?.offline ?? false)) return true;
  await mostrarAvisoConexion(
    context,
    mensaje: MensajesServidor.de(
      'sin_conexion_desafio',
      Interfaz.t(
        'ui.aviso_conexion.necesitas_conexion_a_internet_para_desafiar',
        'Necesitas conexión a internet para desafiar.',
      ),
    ),
  );
  return false;
}

/// Antes de abrir algo. Nunca se espera a tener todo el juego: lo que ya
/// está se ve y lo que falta aparece solo al llegar (con un circulito
/// mientras tanto), y la descarga sigue de fondo.
///
/// Solo con [claves] (los dibujos de una historia o de un juego, que no se
/// pueden mostrar a medias) espera a que lleguen esos pocos archivos, con un
/// botón para salir. Devuelve true si se puede abrir. Si ya hay una copia
/// en el teléfono (aunque el servidor tenga una versión más nueva), abre al
/// instante y la nueva baja por detrás. [mensaje]: el aviso si falta
/// internet.
Future<bool> asegurarRecursos(
  BuildContext context, {
  Iterable<String>? claves,
  String? mensaje,
}) async {
  final r = Recursos.instance..seguir();
  if (claves == null) return true;
  final lista = claves.toList();
  bool listo() => r.hayCopia(lista);
  if (listo()) {
    // Lo que no está al día baja por detrás (se verá la próxima vez).
    for (final c in lista) {
      if (!r.tiene([c])) unawaited(r.obtener(c));
    }
    return true;
  }
  // Sin conexión no hay cómo bajar lo que falta: aviso directo.
  if (AppScope.maybeOf(context)?.offline ?? false) {
    await mostrarAvisoConexion(context, mensaje: mensaje);
    return false;
  }
  for (final c in lista) {
    unawaited(r.obtener(c));
  }
  if (!context.mounted) return false;
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _Descargando(listo: listo, claves: lista),
  );
  if (ok == true) return true;
  if (ok == false && context.mounted) {
    showGameToast(
      context,
      Interfaz.t(
        'ui.aviso_conexion.no_se_pudo_bajar_todo_todavi',
        'No se pudo bajar todo todavía. Prueba de nuevo en un ratito.',
      ),
    );
  }
  return false;
}

/// Ventana mientras se bajan los pocos dibujos que faltan: avanza sola, se
/// cierra al terminar y tiene un botón para salir. Si en un rato no llega
/// nada, se cierra con false.
class _Descargando extends StatefulWidget {
  const _Descargando({required this.listo, required this.claves});

  final bool Function() listo;
  final List<String> claves;

  @override
  State<_Descargando> createState() => _DescargandoState();
}

class _DescargandoState extends State<_Descargando> {
  Timer? _timer;
  int _quieto = 0;
  int _ultimo = -1;
  int _reintentos = 0;

  int get _hechos =>
      widget.claves.where((c) => Recursos.instance.hayCopia([c])).length;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!mounted) return;
      if (widget.listo()) {
        Navigator.of(context).pop(true);
        return;
      }
      final hechos = _hechos;
      _quieto = hechos == _ultimo ? _quieto + 1 : 0;
      _ultimo = hechos;
      setState(() {});
      // Cada 10 segundos sin avance se vuelve a pedir lo que falta; a los
      // 30, se da por perdido por ahora.
      if (_quieto > 0 && _quieto % 20 == 0) {
        _reintentos++;
        for (final c in widget.claves) {
          unawaited(Recursos.instance.obtener(c));
        }
      }
      if (_reintentos >= 3) Navigator.of(context).pop(false);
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
    final total = widget.claves.length;
    final hechos = _hechos;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_download_rounded,
              size: 56,
              color: playful ? PlayfulColors.green : AppColors.textPrimary,
            ),
            const SizedBox(height: 12),
            Text(
              Interfaz.t(
                'ui.aviso_conexion.preparando_los_dibujos',
                'Preparando los dibujos…',
              ),
              textAlign: TextAlign.center,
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
                value: total == 0 ? null : hechos / total,
                minHeight: 10,
                color: PlayfulColors.green,
                backgroundColor: const Color(0xFFE3DED3),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              Interfaz.f('ui.aviso_conexion.de', '{1} de {2}', [hechos, total]),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            BotonServidor(
              id: 'ui.aviso_conexion.salir',
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(Interfaz.t('ui.aviso_conexion.salir_2', 'Salir')),
              ),
            ),
          ],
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
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SinConexionDibujo(size: 44),
          SizedBox(width: 12),
          Flexible(
            child: Text(
              Interfaz.t(
                'ui.aviso_conexion.lo_lograste_recibiras_tu_premio_cuando',
                '¡Lo lograste! Recibirás tu premio cuando vuelvas a tener conexión.',
              ),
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
  CopiaGuardadaAviso({super.key, String? texto})
    : texto =
          texto ??
          Interfaz.t(
            'ui.aviso_conexion.sin_conexion_ves_lo_ultimo_guardado',
            'Sin conexión: ves lo último guardado. Se actualiza solo cuando vuelva internet.',
          );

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
              style: TextStyle(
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
                style: TextStyle(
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
