// Parada: presentación, entre juegos, resultado y puntitos de prueba.
part of '../stop_game_screen.dart';

/// Puntitos arriba: una por prueba, con sus estrellas.
class _TestDots extends StatelessWidget {
  const _TestDots({required this.total, required this.stars});

  final int total;
  final List<int> stars;

  /// Pasadas estas actividades, los casilleros no entran en la pantalla y se
  /// muestra una barra con la cuenta.
  static const _cuantosCaben = 5;

  @override
  Widget build(BuildContext context) {
    if (total > _cuantosCaben) return _barra(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < total; i++)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: i < stars.length
                    ? const Color(0xFFDFF5D8)
                    : (i == stars.length
                          ? Colors.white
                          : const Color(0xB3FFFFFF)),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: i == stars.length
                      ? const Color(0xFFFFB300)
                      : const Color(0x33000000),
                  width: i == stars.length ? 2 : 1,
                ),
              ),
              child: i < stars.length
                  ? TresEstrellas(stars[i], size: 16, espacio: 0)
                  : Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
            ),
        ],
      ),
    );
  }

  /// Una barra con la cuenta, para las paradas largas.
  ///
  /// Lo que importa ahí no es cómo salió cada actividad sino cuánto falta,
  /// sobre todo porque se puede salir a la mitad y volver después.
  Widget _barra(BuildContext context) {
    final hechas = stars.length.clamp(0, total);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : hechas / total,
                minHeight: 14,
                backgroundColor: const Color(0x55FFFFFF),
                valueColor: const AlwaysStoppedAnimation(Color(0xFF6FC45A)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          TextoUnaLinea(
            Interfaz.f('stop_games.pantallas.avance', '{1} de {2}', [
              hechas,
              total,
            ]),
            estilo: const TextStyle(
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _Between extends StatelessWidget {
  const _Between({
    required this.done,
    required this.total,
    required this.lastStars,
    required this.pruebas,
    required this.characterId,
    required this.onNext,
  });

  final int done;
  final int total;
  final int lastStars;

  /// Lo hecho hasta ahora ({'j': prueba, 'e': estrellas}): la cuenta.
  final List<Map<String, Object>> pruebas;
  final String characterId;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    // «Seguir» fijo abajo, siempre a la vista.
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              children: [
                Center(
                  child: MascotAvatar(
                    characterId: characterId,
                    mood: Reacciones.porEstrellas(lastStars),
                    size: box.maxWidth * 0.42,
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: EstrellaIcon(size: 52, ganada: i < lastStars),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    lastStars >= 2
                        ? Interfaz.f(
                            'stop_games.pantallas.muy_bien_vamos_a_la_prueba',
                            '¡Muy bien! Vamos a la prueba {1} de {2}.',
                            [done + 1, total],
                          )
                        : Interfaz.f(
                            'stop_games.pantallas.vamos_a_la_prueba_de',
                            'Vamos a la prueba {1} de {2}.',
                            [done + 1, total],
                          ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // Cómo va la parada: cada prueba y la nota que lleva.
                _Cuenta(pruebas: pruebas, total: total, nota: null),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: AppButton(
            id: 'stop_games.pantallas.seguir',
            label: Interfaz.t('stop_games.pantallas.seguir_2', 'Seguir'),
            color: PlayfulColors.green,
            icon: const Icon(Icons.play_arrow_rounded),
            onPressed: onNext,
          ),
        ),
      ],
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({
    required this.stop,
    required this.isFinal,
    required this.tests,
    required this.characterId,
    required this.busy,
    required this.onPlay,
    required this.onRead,
  });

  final MapStop stop;
  final bool isFinal;
  final int tests;
  final String characterId;
  final bool busy;
  final VoidCallback onPlay;
  final VoidCallback onRead;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: playful ? PlayfulColors.outline : AppColors.goldSoft,
                width: playful ? 3 : 1,
              ),
            ),
            child: Column(
              children: [
                if (isFinal)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE08A),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      Interfaz.t(
                        'stop_games.pantallas.desafio_final_de_la_zona',
                        'DESAFÍO FINAL DE LA ZONA',
                      ),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                Text(
                  stop.title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  stop.summary,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    height: 1.35,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          Center(
            child: MascotAvatar(
              characterId: characterId,
              mood: MascotMood.greeting,
              talking: true,
              size: box.maxWidth * 0.45,
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: GamePill(
              text: Interfaz.f(
                'stop_games.pantallas.pruebas_usa_1',
                '{1} pruebas  ·  usa 1',
                [tests],
              ),
              trailing: const LamparaIcon(size: 22),
            ),
          ),
          const SizedBox(height: 8),
          AppButton(
            id: 'stop_games.pantallas.boton',
            label: busy
                ? 'Encendiendo…'
                : Interfaz.t('stop_games.pantallas.jugar', '¡Jugar!'),
            color: PlayfulColors.green,
            icon: const Icon(Icons.play_arrow_rounded),
            onPressed: busy ? null : onPlay,
          ),
          const SizedBox(height: 12),
          Center(
            child: BotonServidor(
              id: 'stop_games.pantallas.leer_la_historia_en_la_bibli',
              child: TextButton.icon(
                onPressed: onRead,
                icon: Icon(
                  Icons.menu_book_rounded,
                  color: AppColors.textPrimary,
                ),
                label: Text(
                  Interfaz.t(
                    'stop_games.pantallas.leer_la_historia_en_la_bibli_2',
                    'Leer la historia en la Biblia',
                  ),
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundColor: const Color(0xE6FFFFFF),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({
    required this.stars,
    required this.pruebas,
    required this.reward,
    required this.saving,
    required this.isFinal,
    required this.characterId,
    required this.onAgain,
    required this.onMap,
  });

  final int stars;

  /// Cada prueba con sus estrellas: de dónde sale la nota.
  final List<Map<String, Object>> pruebas;
  final Map<String, dynamic>? reward;
  final bool saving;
  final bool isFinal;
  final String characterId;
  final VoidCallback onAgain;
  final VoidCallback onMap;

  @override
  Widget build(BuildContext context) {
    int n(String k) => (reward?[k] as num?)?.toInt() ?? 0;
    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        children: [
          Center(
            child: MascotAvatar(
              characterId: characterId,
              // Triste si perdió, feliz si ganó, sorprendida si fue perfecto.
              mood: Reacciones.porEstrellas(stars),
              size: box.maxWidth * 0.45,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: EstrellaIcon(size: 58, ganada: i < stars),
                ),
            ],
          ),
          const SizedBox(height: 8),
          // De dónde salen esas estrellas: cada prueba y la cuenta.
          _Cuenta(pruebas: pruebas, total: pruebas.length, nota: stars),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: saving
                ? const Center(child: CircularProgressIndicator())
                : reward == null
                ? Text(
                    Interfaz.t(
                      'stop_games.pantallas.no_se_pudo_guardar_tu_avance',
                      'No se pudo guardar tu avance. Revisa tu conexión y juega de nuevo.',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      color: AppColors.textPrimary,
                    ),
                  )
                : Column(
                    children: [
                      Text(
                        stars == 0
                            ? Interfaz.t(
                                'stop_games.pantallas.casi_necesitas_al_menos_una_estrella',
                                '¡Casi! Necesitas al menos una estrella.',
                              )
                            : reward!['first_time'] == true
                            ? (isFinal
                                  ? Interfaz.t(
                                      'stop_games.pantallas.zona_completada',
                                      '¡Zona completada!',
                                    )
                                  : Interfaz.t(
                                      'stop_games.pantallas.parada_completada',
                                      '¡Parada completada!',
                                    ))
                            : Interfaz.t(
                                'stop_games.pantallas.bien_jugado',
                                '¡Bien jugado!',
                              ),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (reward!['pending'] == true && stars > 0)
                        const PremioPendienteAviso()
                      else if (stars > 0 &&
                          reward!['first_time'] != true &&
                          n('steps_awarded') == 0)
                        Text(
                          Interfaz.t(
                            'stop_games.pantallas.los_premios_se_ganan_la_prim',
                            'Los premios se ganan la primera vez que completas la parada.',
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      if (reward!['pending'] != true)
                        RewardRow(
                          steps: n('steps_awarded'),
                          espigas: n('espigas_awarded'),
                          talentos: n('talentos_awarded'),
                          lamps: n('lamps_awarded'),
                          alignment: MainAxisAlignment.center,
                          size: 22,
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 18),
          AppButton(
            id: 'stop_games.pantallas.volver_al_mapa',
            label: Interfaz.t(
              'stop_games.pantallas.volver_al_mapa_2',
              'Volver al mapa',
            ),
            color: PlayfulColors.green,
            onPressed: saving ? null : onMap,
          ),
          const SizedBox(height: 10),
          AppButton(
            id: 'stop_games.pantallas.boton_2',
            label: stars == 0
                ? Interfaz.t(
                    'stop_games.pantallas.intentar_de_nuevo',
                    'Intentar de nuevo',
                  )
                : Interfaz.t(
                    'stop_games.pantallas.jugar_otra_vez',
                    'Jugar otra vez',
                  ),
            compact: true,
            color: PlayfulColors.blue,
            onPressed: saving ? null : onAgain,
          ),
        ],
      ),
    );
  }
}

/// La cuenta de la parada, a la vista: cada prueba con sus estrellas y la
/// nota que da el promedio (hacia abajo). Una prueba sin estrellas se marca:
/// así no se aprueba. Las que se miran (historias) no cuentan.
class _Cuenta extends StatelessWidget {
  const _Cuenta({required this.pruebas, required this.total, this.nota});

  final List<Map<String, Object>> pruebas;
  final int total;

  /// La nota final (la del servidor); null: la que lleva hasta ahora.
  final int? nota;

  @override
  Widget build(BuildContext context) {
    final cuentan = [
      for (final p in pruebas)
        if (!noPuntuan.contains(p['j'])) ((p['e'] as int?) ?? 0).clamp(0, 3),
    ];
    final suma = cuentan.fold<int>(0, (a, b) => a + b);
    final lleva = nota ?? notaDeLaParada(pruebas);
    final hayCero = cuentan.contains(0);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final (i, p) in pruebas.indexed)
                _CuentaPrueba(
                  numero: i + 1,
                  estrellas: noPuntuan.contains(p['j'])
                      ? null
                      : ((p['e'] as int?) ?? 0).clamp(0, 3),
                ),
              for (var i = pruebas.length; i < total; i++)
                _CuentaPrueba(numero: i + 1, estrellas: -1),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: TextoUnaLinea(
                  nota == null
                      ? Interfaz.t('stop_games.pantallas.vas_por', 'Vas por:')
                      : Interfaz.t(
                          'stop_games.pantallas.nota_de_la_parada',
                          'Nota de la parada:',
                        ),
                  estilo: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TresEstrellas(lleva, size: 26),
            ],
          ),
          if (cuentan.isNotEmpty) ...[
            const SizedBox(height: 4),
            TextoUnaLinea(
              hayCero
                  ? Interfaz.t(
                      'stop_games.pantallas.cada_prueba_necesita_al_menos_1',
                      'Cada prueba necesita al menos 1 estrella',
                    )
                  : Interfaz.f(
                      'stop_games.pantallas.cuenta_promedio',
                      '{1} estrellas en {2} pruebas → promedio',
                      [suma, cuentan.length],
                    ),
              estilo: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: hayCero ? PlayfulColors.red : AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Una prueba en la cuenta: su número y sus estrellas (rojo si quedó sin
/// ninguna). [estrellas] null: no cuenta (una historia); -1: falta jugarla.
class _CuentaPrueba extends StatelessWidget {
  const _CuentaPrueba({required this.numero, required this.estrellas});

  final int numero;
  final int? estrellas;

  @override
  Widget build(BuildContext context) {
    final e = estrellas;
    final cero = e == 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: cero ? const Color(0xFFFFE1DC) : const Color(0xFFF4F1EA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: cero ? PlayfulColors.red : const Color(0x22000000),
          width: cero ? 2 : 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$numero',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 6),
          if (e == null)
            Icon(
              Icons.menu_book_rounded,
              size: 18,
              color: AppColors.textSecondary,
            )
          else if (e < 0)
            const TresEstrellas(0, size: 16, espacio: 0)
          else
            TresEstrellas(e, size: 16, espacio: 0),
        ],
      ),
    );
  }
}
