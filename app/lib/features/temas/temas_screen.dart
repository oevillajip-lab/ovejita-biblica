import '../../core/guias/ayuda_al_entrar.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/theme/temas.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/diseno.dart';
import '../../core/ui/disposicion/pantalla_fija.dart';
import '../../core/ui/nav_buttons.dart';
import '../mascot/ovejita_paseando.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Ajustes → Temas: los temas del juego en tres columnas, cada uno con una
/// muestra de cómo se ve. Al tocar uno se pone enseguida, en todo el juego.
/// La lista viene del servidor (assets/temas/temas.json).
class TemasScreen extends StatelessWidget {
  const TemasScreen({super.key});

  static const _columnas = 3;
  static const _separacion = 10.0;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Temas.instancia,
    builder: (context, _) {
      final temas = Temas.instancia.lista;
      final actual = Temas.instancia.actual.id;
      return AyudaAlEntrar(
        clave: 'temas',
        child: Scaffold(
          body: AppBackground(
            showHills: false,
            child: PantallaFija(
              margen: EdgeInsets.zero,
              arriba: [
                GameTopBar(
                  title: Interfaz.t('temas.temas_screen.temas', 'Temas'),
                ),
              ],
              cuerpo: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final ancho =
                        (box.maxWidth - _separacion * (_columnas - 1)) /
                        _columnas;
                    final filas = (temas.length / _columnas).ceil();
                    // Las tarjetas llenan el alto, sin estirarse de más.
                    final libre =
                        (box.maxHeight - _separacion * (filas - 1)) / filas;
                    final alto = math.min(
                      math.max(libre, ancho * 1.2),
                      ancho * 1.7,
                    );
                    final ocupa = filas * alto + (filas - 1) * _separacion;
                    final entran = ocupa <= box.maxHeight;
                    final grilla = GridView.count(
                      crossAxisCount: _columnas,
                      mainAxisSpacing: _separacion,
                      crossAxisSpacing: _separacion,
                      childAspectRatio: ancho / alto,
                      shrinkWrap: entran,
                      physics: entran
                          ? const NeverScrollableScrollPhysics()
                          : null,
                      padding: EdgeInsets.zero,
                      children: [
                        for (final t in temas)
                          _Muestra(
                            tema: t,
                            elegido: t.id == actual,
                            onTap: () => Temas.instancia.elegir(t.id),
                          ),
                      ],
                    );
                    if (!entran) return grilla;
                    return Column(
                      children: [
                        grilla,
                        const Expanded(child: OvejitaPaseando()),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Muestra de un tema: su fondo, una tarjetita, un botón y el nombre.
class _Muestra extends StatelessWidget {
  const _Muestra({
    required this.tema,
    required this.elegido,
    required this.onTap,
  });

  final Tema tema;
  final bool elegido;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorido = tema.colorido;
    final borde = colorido ? PlayfulColors.outline : tema.borde;
    final marco = elegido
        ? (AppStyleData.of(context).isPlayful
              ? PlayfulColors.green
              : AppColors.gold)
        : Colors.transparent;
    return Semantics(
      button: true,
      selected: elegido,
      label: Interfaz.f('temas.temas_screen.tema', 'Tema {1}', [tema.nombre]),
      child: BotonServidor(
        id: 'temas.temas_screen.toque_toque',
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: marco, width: 3),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: colorido
                      ? const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            PlayfulColors.skyTop,
                            PlayfulColors.skyBottom,
                            PlayfulColors.grass,
                          ],
                          stops: [0, 0.7, 0.7],
                        )
                      : null,
                  color: colorido ? null : tema.fondo,
                  border: Border.all(color: borde, width: colorido ? 3 : 1.5),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Una tarjetita con dos renglones.
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: colorido ? Colors.white : tema.superficie,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: borde,
                              width: colorido ? 2.5 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _Renglon(
                                color: colorido
                                    ? PlayfulColors.outline
                                    : tema.texto,
                                ancho: 0.8,
                              ),
                              const SizedBox(height: 4),
                              _Renglon(
                                color: colorido
                                    ? PlayfulColors.blue
                                    : tema.textoSuave,
                                ancho: 0.55,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      // El botón.
                      Container(
                        height: 16,
                        decoration: BoxDecoration(
                          color: colorido ? PlayfulColors.orange : tema.detalle,
                          borderRadius: BorderRadius.circular(8),
                          border: colorido
                              ? Border.all(
                                  color: PlayfulColors.outline,
                                  width: 2,
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        decoration: BoxDecoration(
                          color: colorido
                              ? Colors.white
                              : tema.superficie.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (elegido) ...[
                              Icon(
                                Icons.check_circle_rounded,
                                size: 16,
                                color: colorido
                                    ? PlayfulColors.green
                                    : tema.detalle,
                              ),
                              const SizedBox(width: 4),
                            ],
                            Flexible(
                              child: TextoUnaLinea(
                                tema.nombre,
                                estilo: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: colorido
                                      ? PlayfulColors.outline
                                      : tema.texto,
                                ),
                              ),
                            ),
                          ],
                        ),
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

class _Renglon extends StatelessWidget {
  const _Renglon({required this.color, required this.ancho});

  final Color color;
  final double ancho;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    widthFactor: ancho,
    child: Container(
      height: 6,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
      ),
    ),
  );
}
