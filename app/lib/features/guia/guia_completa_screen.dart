import 'package:material_ui/material_ui.dart';

import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/guias/guias.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/nav_buttons.dart';
import '../desafio/insignia.dart';
import '../mascot/lista_con_ovejita.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// La guía completa del juego, paso a paso (Ajustes → Ver guía completa).
/// Los pasos salen del contenido (assets/guias/guias.json).
class GuiaCompletaScreen extends StatefulWidget {
  const GuiaCompletaScreen({super.key});

  @override
  State<GuiaCompletaScreen> createState() => _GuiaCompletaScreenState();
}

class _GuiaCompletaScreenState extends State<GuiaCompletaScreen> {
  final _paginas = PageController();
  late final Future<void> _carga = Guias.cargar();
  int _i = 0;

  @override
  void dispose() {
    _paginas.dispose();
    super.dispose();
  }

  void _ir(int i) => _paginas.animateToPage(
    i,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final playful = AppStyleData.of(context).isPlayful;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: FutureBuilder<void>(
            future: _carga,
            builder: (context, snap) {
              final pasos = Guias.completa;
              final ultimo = pasos.length - 1;
              return Column(
                children: [
                  GameTopBar(
                    title: Interfaz.t(
                      'guia.guia_completa_screen.guia_de_ovi',
                      'Guía de Ovi',
                    ),
                    trailing: pasos.isEmpty || _i == ultimo
                        ? null
                        : BotonServidor(
                            id: 'guia.guia_completa_screen.saltar',
                            child: TextButton(
                              onPressed: () => _ir(ultimo),
                              child: Text(
                                Interfaz.t(
                                  'guia.guia_completa_screen.saltar_2',
                                  'Saltar',
                                ),
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: e.texto,
                                ),
                              ),
                            ),
                          ),
                  ),
                  Expanded(
                    child: snap.connectionState != ConnectionState.done
                        ? const Center(child: CircularProgressIndicator())
                        : pasos.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(28),
                              child: Text(
                                Interfaz.t(
                                  'guia.guia_completa_screen.la_guia_se_descarga_con_internet',
                                  'La guía se descarga con internet. Vuelve a abrirla cuando tengas conexión.',
                                ),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 17,
                                  color: TextoFondo.fuerte(context),
                                ),
                              ),
                            ),
                          )
                        : PageView.builder(
                            controller: _paginas,
                            itemCount: pasos.length,
                            onPageChanged: (i) => setState(() => _i = i),
                            // Paso corto: abajo pasea la ovejita.
                            itemBuilder: (context, i) => ListaConOvejita(
                              padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
                              children: [VistaPasoGuia(paso: pasos[i])],
                            ),
                          ),
                  ),
                  if (pasos.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var j = 0; j < pasos.length; j++)
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  margin: const EdgeInsets.all(3),
                                  width: j == _i ? 22 : 9,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    color: j == _i
                                        ? (playful
                                              ? PlayfulColors.outline
                                              : AppColors.gold)
                                        : AppColors.apagado,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: Visibility.maintain(
                                  visible: _i > 0,
                                  child: AppButton(
                                    id: 'guia.guia_completa_screen.anterior',
                                    label: Interfaz.t(
                                      'guia.guia_completa_screen.anterior_2',
                                      'Anterior',
                                    ),
                                    color: Colors.white,
                                    compact: true,
                                    onPressed: () => _ir(_i - 1),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: AppButton(
                                  id: 'guia.guia_completa_screen.boton',
                                  label: _i == ultimo
                                      ? Interfaz.t(
                                          'guia.guia_completa_screen.a_jugar',
                                          '¡A jugar!',
                                        )
                                      : Interfaz.t(
                                          'guia.guia_completa_screen.siguiente',
                                          'Siguiente',
                                        ),
                                  color: PlayfulColors.yellow,
                                  compact: true,
                                  onPressed: () => _i == ultimo
                                      ? Navigator.of(context).pop()
                                      : _ir(_i + 1),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
