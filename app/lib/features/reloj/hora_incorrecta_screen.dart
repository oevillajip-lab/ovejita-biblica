import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/guias/guias.dart';
import '../../core/servidor/mensajes_servidor.dart';
import '../../core/servidor/reloj.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/interfaz/interfaz.dart';

/// La hora del teléfono no coincide con la del servidor: no se puede jugar
/// hasta corregirla (no se sale con «atrás»).
class HoraIncorrectaScreen extends StatefulWidget {
  const HoraIncorrectaScreen({super.key});

  @override
  State<HoraIncorrectaScreen> createState() => _HoraIncorrectaScreenState();
}

class _HoraIncorrectaScreenState extends State<HoraIncorrectaScreen> {
  bool _revisando = false;
  bool _sigueMal = false;

  Future<void> _revisar() async {
    setState(() => _revisando = true);
    final bien = await RelojServidor.horaCorrecta(AppScope.of(context).client);
    if (!mounted) return;
    if (bien) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _revisando = false;
      _sigueMal = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final paso = PasoGuia(
      titulo: MensajesServidor.de(
        'hora_titulo',
        Interfaz.t(
          'reloj.hora_incorrecta_screen.la_hora_de_tu_telefono_no',
          'La hora de tu teléfono no es correcta',
        ),
      ),
      texto: MensajesServidor.de(
        'hora_texto',
        Interfaz.t(
          'reloj.hora_incorrecta_screen.para_jugar_pon_la_fecha_y',
          'Para jugar, pon la fecha y la hora automáticas en los ajustes de tu teléfono.',
        ),
      ),
      textoNinos: null,
      imagenes: const [],
      gesto: 'thinking',
      version: 1,
    );
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: AppBackground(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: VistaPasoGuia(
                  paso: paso,
                  pie: Column(
                    children: [
                      if (_sigueMal)
                        Padding(
                          padding: EdgeInsets.only(bottom: 10),
                          child: Text(
                            Interfaz.t(
                              'reloj.hora_incorrecta_screen.todavia_no_coincide_revisa_l',
                              'Todavía no coincide. Revisa la fecha y la hora.',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.error,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      AppButton(
                        id: 'reloj.hora_incorrecta_screen.boton',
                        label: _revisando
                            ? 'Revisando…'
                            : Interfaz.t(
                                'reloj.hora_incorrecta_screen.ya_la_corregi',
                                'Ya la corregí',
                              ),
                        color: PlayfulColors.green,
                        onPressed: _revisando ? null : _revisar,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
