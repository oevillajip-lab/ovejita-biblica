part of '../minigame_shell.dart';

/// La entrada del juego: qué hay que hacer, la mascota, el nivel, la tienda,
/// el botón de jugar y el del ranking.
extension _Entrada on _MinigameShellState {
  Widget _entrada(String characterId, bool playful) {
    final app = AppScope.of(context);
    final descripcion = _Card(
      playful: playful,
      child: Text(
        widget.description,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 19,
          height: 1.35,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
    );
    final botones = <Widget>[
      if (widget.gameId != null)
        Center(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GamePill(
              text: Interfaz.f('comun.minigame_shell.nivel', 'Nivel {1}', [
                app.minigameLevel(widget.gameId!),
              ]),
            ),
          ),
        ),
      if (widget.shop != null) widget.shop!,
      Center(
        child: GamePill(
          text: Interfaz.t('comun.minigame_shell.usa_1', 'Usa 1'),
          trailing: LamparaIcon(size: 22),
        ),
      ),
      const SizedBox(height: 8),
      AppButton(
        id: 'comun.minigame_shell.boton',
        label: _stage == _Stage.starting
            ? Interfaz.t('comun.minigame_shell.encendiendo', 'Encendiendo…')
            : Interfaz.t('comun.minigame_shell.jugar', '¡Jugar!'),
        color: PlayfulColors.green,
        icon: const Icon(Icons.play_arrow_rounded),
        onPressed: _stage == _Stage.starting ? null : _start,
      ),
      if (widget.gameId != null && widget.runBuilder != null) ...[
        const SizedBox(height: 10),
        _BotonRanking(
          juego: widget.gameId!,
          nombre: widget.title,
          portada: widget.portada,
          record: _record,
        ),
      ],
    ];
    return LayoutBuilder(
      builder: (context, box) {
        // Acostado: la mascota a la izquierda y los botones a la derecha,
        // así todo entra sin tener que bajar.
        if (_acostado(box)) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      descripcion,
                      Expanded(
                        child: Center(
                          child: MascotAvatar(
                            characterId: characterId,
                            mood: MascotMood.playing,
                            size: box.maxHeight * 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Encoger(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: botones,
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        // Parado: entra entero; la mascota toma lo que sobra.
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: Column(
            children: [
              Flexible(child: Encoger(child: descripcion)),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: MascotAvatar(
                    characterId: characterId,
                    mood: MascotMood.playing,
                    size: _medidaMascota(box, 0.45),
                  ),
                ),
              ),
              Flexible(
                child: Encoger(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: botones,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
