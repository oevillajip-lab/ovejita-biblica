import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/mascot/mascot.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/game_dialog.dart';
import 'mascot_avatar.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Ventana de gestos: arriba tu ovejita y abajo los gestos. Cada uno que
/// tocas, ella lo hace ahí mismo, sin cerrar. Con la X (o atrás) se cierra
/// y todo vuelve a lo normal.
Future<void> mostrarGestos(BuildContext context, Mascot mascot) =>
    showDialog<void>(
      context: context,
      builder: (_) => _VentanaGestos(mascot: mascot),
    );

class _VentanaGestos extends StatefulWidget {
  const _VentanaGestos({required this.mascot});

  final Mascot mascot;

  @override
  State<_VentanaGestos> createState() => _VentanaGestosState();
}

class _VentanaGestosState extends State<_VentanaGestos> {
  MascotMood _mood = MascotMood.greeting;
  String? _elegido;
  bool _hablando = false;
  Timer? _vuelta;

  @override
  void dispose() {
    _vuelta?.cancel();
    super.dispose();
  }

  /// Hace el gesto un rato y vuelve a quedarse tranquila.
  void _probar(String id, {MascotMood? mood, bool hablar = false}) {
    _vuelta?.cancel();
    setState(() {
      _elegido = id;
      _mood = mood ?? MascotMood.idle;
      _hablando = hablar;
    });
    _vuelta = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      setState(() {
        _elegido = null;
        _mood = MascotMood.idle;
        _hablando = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final ninos = AppStyleData.of(context).isPlayful;
    final texto = ninos ? PlayfulColors.outline : AppColors.textPrimary;
    Widget boton(String id, String nombre, VoidCallback onTap, int i) {
      final elegido = _elegido == id;
      final color = ninos
          ? PlayfulColors.cycle[i % PlayfulColors.cycle.length]
          : AppColors.gold;
      return Material(
        color: elegido ? color : (ninos ? Colors.white : AppColors.surface),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: ninos
                ? PlayfulColors.outline
                : (elegido ? AppColors.gold : AppColors.goldSoft),
            width: ninos ? 2.5 : 1.5,
          ),
        ),
        child: BotonServidor(
          id: 'mascot.gestos_ventana.toque_toque',
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Text(
                nombre,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  // Dorado: letra blanca; colores de niños: letra oscura.
                  color: elegido && !ninos ? Colors.white : texto,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final gestos = [
      for (final m in MascotMood.values)
        if (m != MascotMood.idle) m,
    ];
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 30),
      child: Container(
        decoration: gameCardDecoration(ninos),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      Interfaz.f(
                        'mascot.gestos_ventana.gestos_de',
                        'Gestos de {1}',
                        [widget.mascot.name],
                      ),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: texto,
                      ),
                    ),
                  ),
                  BotonServidor(
                    id: 'mascot.gestos_ventana.close_rounded',
                    child: IconButton.filled(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                      style: IconButton.styleFrom(
                        backgroundColor: ninos
                            ? PlayfulColors.red
                            : AppColors.gold,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 230,
              child: Center(
                child: MascotAvatar(
                  characterId: widget.mascot.characterId,
                  mood: _mood,
                  talking: _hablando,
                  accessories: widget.mascot.equippedAccessories,
                  size: 200,
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final (i, m) in gestos.indexed)
                      boton(m.name, m.label, () => _probar(m.name, mood: m), i),
                    boton(
                      'hablar',
                      Interfaz.t('mascot.gestos_ventana.hablar', 'Hablar'),
                      () => _probar('hablar', hablar: true),
                      gestos.length,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
