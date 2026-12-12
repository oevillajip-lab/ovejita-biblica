part of '../minigame_shell.dart';

/// La entrada del juego: qué hay que hacer, la mascota, el nivel, la tienda,
/// el botón de jugar y el del ranking.
extension _Entrada on _MinigameShellState {
  /// Cómo se gana cada estrella (del servidor: games.config.web.estrellas, o
  /// games.config.estrellas en los juegos del teléfono): primero ★★★.
  List<String> _estrellas(AppState app) {
    final id = widget.gameId;
    final config = id == null ? null : app.config.games[id]?.config;
    final web = config?['web'];
    final lista =
        (web is Map ? web['estrellas'] : null) ?? config?['estrellas'];
    return [
      if (lista is List)
        for (final t in lista.take(3))
          if (t is String && t.trim().isNotEmpty) t.trim(),
    ];
  }

  Widget _entrada(String characterId, bool playful) {
    final app = AppScope.of(context);
    final estrellas = _estrellas(app);
    final descripcion = _Card(
      playful: playful,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.description,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 19,
              height: 1.35,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          // Cómo se gana cada estrella: una fila por cantidad, de 3 a 1.
          if (estrellas.isNotEmpty) const SizedBox(height: 10),
          for (var i = 0; i < estrellas.length; i++)
            _FilaEstrellas(cuantas: 3 - i, texto: estrellas[i]),
        ],
      ),
    );
    final botones = <Widget>[
      _fichas(app),
      if (widget.shop != null) widget.shop!,
      SizedBox(height: app.config.entrada.espacio),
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
          // Solo los juegos que se juegan acostados lo abren parado.
          vertical:
              app.config.entrada.rankingVertical && widget.pantallaCompleta,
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

  /// Las fichas de la entrada (nivel, lámpara, récord), como diga el
  /// servidor: cuáles, en qué orden, de qué tamaño y si van en una fila.
  Widget _fichas(AppState app) {
    final e = app.config.entrada;
    final fichas = <Widget>[
      for (final k in e.fichas)
        if (k == 'nivel' && widget.gameId != null)
          GamePill(
            letra: e.letra,
            text: Interfaz.f('comun.minigame_shell.nivel', 'Nivel {1}', [
              app.minigameLevel(widget.gameId!),
            ]),
          )
        else if (k == 'lampara')
          GamePill(
            letra: e.letra,
            text: Interfaz.t('comun.minigame_shell.usa_1', 'Usa 1'),
            trailing: LamparaIcon(size: e.letra * 1.4),
          )
        else if (k == 'record' && _record > 0 && widget.runBuilder != null)
          GamePill(
            letra: e.letra,
            text: Interfaz.f(
              'comun.minigame_shell.tu_record',
              'Tu récord: {1}',
              [numeroCompleto(_record)],
            ),
          ),
    ];
    if (fichas.isEmpty) return const SizedBox.shrink();
    if (e.enFila) {
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: fichas,
      );
    }
    return Column(
      children: [
        for (final f in fichas)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Center(child: f),
          ),
      ],
    );
  }
}

/// Una fila de «cómo se gana»: las estrellas (las que no, apagadas) y la
/// frase corta al lado.
class _FilaEstrellas extends StatelessWidget {
  const _FilaEstrellas({required this.cuantas, required this.texto});

  final int cuantas;
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        for (var i = 0; i < 3; i++)
          Icon(
            i < cuantas ? Icons.star_rounded : Icons.star_outline_rounded,
            size: 26,
            color: i < cuantas
                ? const Color(0xFFFFC93C)
                : const Color(0xFFD8CFC6),
          ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            texto,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );
}
