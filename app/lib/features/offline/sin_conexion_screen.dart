import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/interfaz/interfaz.dart';

/// Primera vez sin conexión: todavía no se descargaron los dibujos ni los
/// datos del juego. En lugar de un error, un aviso con el diseño del juego
/// y un botón para reintentar (también reintenta solo cada tanto).
class SinConexionScreen extends StatefulWidget {
  const SinConexionScreen({super.key, required this.state});

  final AppState state;

  @override
  State<SinConexionScreen> createState() => _SinConexionScreenState();
}

class _SinConexionScreenState extends State<SinConexionScreen> {
  bool _probando = false;

  Future<void> _reintentar() async {
    setState(() => _probando = true);
    await widget.state.retryConnection();
    if (mounted) setState(() => _probando = false);
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => ListView(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
              children: [
                Image.asset(
                  'assets/branding/logo.png',
                  height: box.maxHeight * 0.22,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: playful
                          ? const Color(0xFF3B2A1E)
                          : const Color(0xFFE3C77A),
                      width: playful ? 3 : 1.5,
                    ),
                  ),
                  child: Column(
                    children: [
                      SinConexionDibujo(size: 110),
                      SizedBox(height: 18),
                      Text(
                        Interfaz.t(
                          'offline.sin_conexion_screen.falta_un_pasito',
                          '¡Falta un pasito!',
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 10),
                      Text(
                        Interfaz.t(
                          'offline.sin_conexion_screen.para_jugar_ovi_necesita_conectarse_a',
                          'Para jugar, Ovi necesita conectarse a internet una vez y descargar sus dibujos y aventuras. Después vas a poder jugar aunque no tengas conexión.',
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 17,
                          height: 1.4,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                AppButton(
                  id: 'offline.sin_conexion_screen.boton',
                  label: _probando
                      ? 'Probando…'
                      : Interfaz.t(
                          'offline.sin_conexion_screen.ya_me_conecte',
                          'Ya me conecté',
                        ),
                  color: PlayfulColors.green,
                  busy: _probando,
                  onPressed: _probando ? null : _reintentar,
                ),
                const SizedBox(height: 12),
                AppButton(
                  id: 'offline.sin_conexion_screen.volver',
                  label: Interfaz.t(
                    'offline.sin_conexion_screen.volver_2',
                    'Volver',
                  ),
                  compact: true,
                  color: PlayfulColors.blue,
                  onPressed: widget.state.backToCover,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
