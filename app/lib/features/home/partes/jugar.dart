// Inicio → «¡Jugar!»: los modos de juego y los minijuegos en una pantalla
// propia, que entra entera sin scroll del marco.
part of '../home_screen.dart';

extension _HomeJugar on _HomeScreenState {
  /// Abre la pantalla de juegos (se redibuja si algo cambia en el inicio,
  /// por ejemplo al desbloquear un juego).
  Future<void> _abrirJugar() async {
    _despertar(conCara: false);
    await Navigator.of(context).push(
      RutaServidor<void>(
        builder: (_) => ValueListenableBuilder(
          valueListenable: _refrescoJugar,
          builder: (context, _, _) => _pantallaJugar(context),
        ),
      ),
    );
    if (mounted) unawaited(_loadMissions());
  }

  Widget _pantallaJugar(BuildContext context) {
    final state = widget.state;
    final mascot = state.mascot!;
    final config = state.config;
    final playful = AppStyleData.of(context).isPlayful;
    final allGames = GameRegistry.available(
      config: config,
      ageGroup: state.ageGroup,
    );
    final trivia = allGames.where((g) => g.id == 'trivia').firstOrNull;
    final games = allGames.where((g) => g.id != 'trivia').toList();
    final tarjetas = _tarjetasMinijuegos(state, mascot, games);
    return Scaffold(
      body: AppBackground(
        child: PantallaFija(
          arriba: [
            Row(
              children: [
                _RoundButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: Interfaz.t('home.jugar.volver', 'Volver'),
                  onTap: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SceneText(
                    playful
                        ? Interfaz.t('home.jugar.a_jugar', '¡A JUGAR!')
                        : Interfaz.t('home.jugar.jugar', 'Jugar'),
                    fontSize: playful ? 30 : 22,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          cuerpo: LayoutBuilder(
            builder: (context, box) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Los modos arriba: si el teléfono es chico se achican, para
                // dejar siempre lugar a los minijuegos.
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: box.maxHeight * 0.55),
                  child: AjustarAlto(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _modosDeJuego(
                        state,
                        _modos(state, trivia),
                        playful,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (tarjetas.isNotEmpty)
                  SceneText(
                    playful
                        ? 'MINIJUEGOS'
                        : Interfaz.t('home.jugar.minijuegos', 'Minijuegos'),
                    fontSize: playful ? 24 : 18,
                    letterSpacing: playful ? 1.5 : 0.3,
                    textAlign: playful ? TextAlign.center : TextAlign.start,
                  ),
                const SizedBox(height: 8),
                Expanded(child: _grillaMinijuegos(tarjetas)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Los minijuegos llenan el lugar que queda: si entran todos, lo que
  /// sobra abajo lo ocupa la ovejita paseando; si no entran, se mueven solo
  /// dentro de su recuadro (el resto de la pantalla queda quieto).
  Widget _grillaMinijuegos(List<Widget> tarjetas) {
    const separacion = 10.0;
    const proporcion = 0.92;
    final columnas = tarjetas.length > 4 ? 3 : 2;
    return LayoutBuilder(
      builder: (context, box) {
        final ancho = (box.maxWidth - separacion * (columnas - 1)) / columnas;
        final filas = (tarjetas.length / columnas).ceil();
        final alto = filas * ancho / proporcion + (filas - 1) * separacion;
        final entran = alto <= box.maxHeight;
        final grilla = GridView.count(
          crossAxisCount: columnas,
          shrinkWrap: entran,
          physics: entran ? const NeverScrollableScrollPhysics() : null,
          padding: const EdgeInsets.only(bottom: 16),
          mainAxisSpacing: separacion,
          crossAxisSpacing: separacion,
          childAspectRatio: proporcion,
          children: tarjetas,
        );
        if (!entran) return grilla;
        return Column(
          children: [
            grilla,
            const Expanded(child: OvejitaPaseando()),
          ],
        );
      },
    );
  }

  /// La misión «Juega partidas» lleva directo a los juegos.
  Future<void> _irAMinijuegos() => _abrirJugar();
}
