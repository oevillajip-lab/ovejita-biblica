// Aventura: lo que va encima del juego a pantalla completa (salir,
// corazones, espigas, puntos y tiempo) y los botones, medio transparentes.
part of '../aventura_game.dart';

extension _AventuraHud on _AventuraGameState {
  Widget _hud() {
    final m = Marcador.instancia;
    return Positioned(
      left: 8,
      top: 6,
      right: 8,
      child: Row(
        children: [
          BotonServidor(
            id: 'aventura.salir',
            child: _Redondo(
              onTap: () => Navigator.of(context).maybePop(),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 8),
          for (var i = 0; i < _maxCorazones; i++)
            Icon(
              i < _corazones
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: const Color(0xFFE53935),
              size: 24,
            ),
          const SizedBox(width: 10),
          Juntables.icono(Juntable.espiga, 22),
          Text(' $_espigas', style: _AventuraHud._letra),
          const SizedBox(width: 14),
          const Icon(
            Icons.emoji_events_rounded,
            color: Color(0xFFFFC93C),
            size: 22,
          ),
          Text(' ${numeroCompleto(m.puntos)}', style: _AventuraHud._letra),
          const SizedBox(width: 14),
          const Icon(Icons.timer_rounded, color: Colors.white, size: 20),
          Text(' ${relojDe(m.tiempo)}', style: _AventuraHud._letra),
        ],
      ),
    );
  }

  static const _letra = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w900,
    color: Colors.white,
    shadows: [Shadow(blurRadius: 3)],
    fontFeatures: [FontFeature.tabularFigures()],
  );

  Widget _controles() {
    final opacidad = _datos.f('botones_opacidad', 0.75).clamp(0.2, 1.0);
    return Positioned(
      left: 16,
      right: 16,
      bottom: 12,
      child: Opacity(
        opacity: opacidad,
        child: Row(
          children: [
            HoldButton(
              icon: Icons.arrow_back_rounded,
              size: 62,
              onDown: () => _mover = -1,
              onUp: () {
                if (_mover == -1) _mover = 0;
              },
            ),
            const SizedBox(width: 14),
            HoldButton(
              icon: Icons.arrow_forward_rounded,
              size: 62,
              onDown: () => _mover = 1,
              onUp: () {
                if (_mover == 1) _mover = 0;
              },
            ),
            const Spacer(),
            HoldButton(
              icon: Icons.arrow_upward_rounded,
              color: const Color(0xFF43A047),
              size: 76,
              onDown: _saltar,
              onUp: _soltarSalto,
            ),
          ],
        ),
      ),
    );
  }
}

/// Botón redondo chico y oscuro, para que se vea sobre cualquier cielo.
class _Redondo extends StatelessWidget {
  const _Redondo({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
      alignment: Alignment.center,
      child: child,
    ),
  );
}
