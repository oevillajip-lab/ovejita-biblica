part of '../minigame_shell.dart';

/// El final de la partida: la mascota, las estrellas, el puntaje, lo ganado
/// y los botones. Acostado, en dos columnas para que entre sin bajar.
extension _Resultado on _MinigameShellState {
  /// Lo extra por tener a la ovejita bien alimentada (app_config 'hambre').
  int get _extraOvejita => (_reward?['pasos_ovejita'] as num?)?.toInt() ?? 0;

  Widget _resultado(String characterId, bool playful) => LayoutBuilder(
    builder: (context, box) {
      final acostado = _acostado(box);
      final arriba = <Widget>[
        Center(
          child: MascotAvatar(
            characterId: characterId,
            mood: Reacciones.porEstrellas(_stars),
            size: acostado ? box.maxHeight * 0.3 : _medidaMascota(box, 0.42),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: EstrellaIcon(
                  size: acostado ? 40 : 56,
                  ganada: i < _stars,
                ),
              ),
          ],
        ),
        if (widget.runBuilder != null)
          _PuntajeResultado(
            puntos: _puntos,
            record: _record,
            nuevo: _nuevoRecord,
          ),
      ];
      final abajo = <Widget>[
        const SizedBox(height: 8),
        _Card(
          playful: playful,
          child: _saving
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    Text(
                      _stars >= 2
                          ? Interfaz.t(
                              'comun.minigame_shell.muy_bien',
                              '¡Muy bien!',
                            )
                          : Interfaz.t(
                              'comun.minigame_shell.buen_intento',
                              '¡Buen intento!',
                            ),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (_reward?['level'] != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: GamePill(
                          text: Interfaz.f(
                            'comun.minigame_shell.ahora_vas_en_el_nivel',
                            'Ahora vas en el nivel {1}',
                            [_reward!['level']],
                          ),
                        ),
                      ),
                    if (_extraOvejita > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: GamePill(
                          text: Interfaz.f(
                            'comun.minigame_shell.ovejita_bien_alimentada',
                            '{1} está bien alimentada: +{2} {3}',
                            [
                              AppScope.of(context).mascot?.name ?? '',
                              _extraOvejita,
                              AppScope.of(context).config.economy.steps,
                            ],
                          ),
                        ),
                      ),
                    if (_reward?['pending'] == true)
                      const PremioPendienteAviso()
                    else
                      RewardRow(
                        // Con lo extra de la ovejita bien alimentada.
                        steps:
                            ((_reward?['steps_awarded'] as num?)?.toInt() ??
                                0) +
                            _extraOvejita,
                        espigas:
                            (_reward?['espigas_awarded'] as num?)?.toInt() ?? 0,
                        talentos:
                            (_reward?['talentos_awarded'] as num?)?.toInt() ??
                            0,
                        lamps:
                            (_reward?['lamps_awarded'] as num?)?.toInt() ?? 0,
                        alignment: MainAxisAlignment.center,
                        size: 22,
                      ),
                  ],
                ),
        ),
        SizedBox(height: acostado ? 10 : 18),
        // Acostado, los dos botones van uno al lado del otro.
        Flex(
          direction: acostado ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: acostado
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.stretch,
          children: [
            _enFila(
              acostado,
              AppButton(
                id: 'comun.minigame_shell.jugar_otra_vez',
                label: Interfaz.t(
                  'comun.minigame_shell.jugar_otra_vez_2',
                  'Jugar otra vez',
                ),
                color: PlayfulColors.green,
                compact: acostado,
                onPressed: _saving ? null : _start,
              ),
            ),
            const SizedBox(height: 10, width: 10),
            _enFila(
              acostado,
              AppButton(
                id: 'comun.minigame_shell.volver',
                label: Interfaz.t('comun.minigame_shell.volver_2', 'Volver'),
                compact: true,
                color: PlayfulColors.blue,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ];
      if (acostado) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
          child: Row(
            children: [
              Expanded(
                child: Encoger(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: arriba,
                  ),
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Encoger(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: abajo,
                  ),
                ),
              ),
            ],
          ),
        );
      }
      // Parado: todo junto, achicado si no entra.
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        child: Encoger(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [...arriba, ...abajo],
          ),
        ),
      );
    },
  );
}

/// En fila, cada botón toma la mitad; en columna, va tal cual.
Widget _enFila(bool fila, Widget hijo) => fila ? Expanded(child: hijo) : hijo;
