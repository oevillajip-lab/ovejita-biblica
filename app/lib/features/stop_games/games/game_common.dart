import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_style.dart';
import '../../../core/ui/glifo.dart';

/// Ruta de un dibujo de los juegos: "animales/leon" → assets/juegos/animales/leon.png.
String gameAsset(String key) =>
    key.startsWith('assets/') ? key : 'assets/juegos/$key.png';

/// Se llama al terminar un juego con las estrellas ganadas (1 a 3).
typedef GameFinished = void Function(int stars);

/// Cartel con la consigna del juego, arriba de la pantalla.
class GamePrompt extends StatelessWidget {
  const GamePrompt(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Fila de corazones (vidas).
class HeartsRow extends StatelessWidget {
  const HeartsRow({super.key, required this.left, this.total = 3});

  final int left;
  final int total;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < total; i++)
        GlifoIcon(
          i < left ? Glifo.corazon : Glifo.corazonVacio,
          color: const Color(0xFFE53935),
          size: 24,
        ),
    ],
  );
}

/// Reloj de cuenta regresiva con barra. Llama a [onEnd] una sola vez al
/// llegar a cero. [running] en false lo pausa.
class GameClock extends StatefulWidget {
  const GameClock({
    super.key,
    required this.seconds,
    required this.onEnd,
    this.running = true,
    this.onTick,
  });

  final int seconds;
  final VoidCallback onEnd;
  final bool running;

  /// Segundos que quedan, cada vez que cambian.
  final ValueChanged<int>? onTick;

  @override
  State<GameClock> createState() => _GameClockState();
}

class _GameClockState extends State<GameClock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(seconds: widget.seconds),
  );
  int _lastShown = -1;

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      final left = (widget.seconds * (1 - _c.value)).ceil();
      if (left != _lastShown) {
        _lastShown = left;
        widget.onTick?.call(left);
        setState(() {});
      }
    });
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onEnd();
    });
    if (widget.running) _c.forward();
  }

  @override
  void didUpdateWidget(GameClock old) {
    super.didUpdateWidget(old);
    if (widget.running && !_c.isAnimating && !_c.isCompleted) _c.forward();
    if (!widget.running && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = (widget.seconds * (1 - _c.value)).ceil();
    final urgent = left <= 5;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Row(
        children: [
          GlifoIcon(
            Glifo.reloj,
            color: urgent ? const Color(0xFFC62828) : AppColors.textPrimary,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: 1 - _c.value,
                minHeight: 12,
                backgroundColor: const Color(0xE6FFFFFF),
                color: urgent ? const Color(0xFFE53935) : PlayfulColors.green,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: urgent ? const Color(0xFFC62828) : AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
