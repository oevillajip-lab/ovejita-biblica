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
          // Se desliza todo junto (modos, título y juegos): no es un juego,
          // no hay nada que apretar para seguir, y un recuadro que se mueve
          // adentro de una pantalla quieta corta los juegos (docs/diseno.md).
          cuerpo: ListaConOvejita(
            children: [
              ..._modosDeJuego(state, _modos(state, trivia), playful),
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
              _grillaMinijuegos(tarjetas),
            ],
          ),
        ),
      ),
    );
  }

  /// Los minijuegos, todos a su tamaño: no tienen scroll propio, se mueven
  /// con la pantalla entera (de lo que sobra abajo se ocupa
  /// [ListaConOvejita]).
  Widget _grillaMinijuegos(List<Widget> tarjetas) => GridView.count(
    crossAxisCount: tarjetas.length > 4 ? 3 : 2,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.only(bottom: 16),
    mainAxisSpacing: 10,
    crossAxisSpacing: 10,
    childAspectRatio: 0.92,
    children: tarjetas,
  );

  /// La misión «Juega partidas» lleva directo a los juegos.
  Future<void> _irAMinijuegos() => _abrirJugar();
}
