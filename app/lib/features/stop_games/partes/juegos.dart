// Parada: qué juego toca en cada parada y cómo se arma.
part of '../stop_game_screen.dart';

extension _ParadaJuegos on _StopGameScreenState {
  /// El plan de la parada: una actividad por cada paso de la secuencia que
  /// manda el servidor.
  ///
  /// Los juegos salen de [_juegosDe], que es la rueda de siempre, y se van
  /// repitiendo si la secuencia pide más juegos que los que tiene la rueda.
  /// Las preguntas son trivia.
  List<_Kind> _makePlan(AgeGroup age) {
    final juegos = _juegosDe(age);
    final secuencia = SecuenciaParada.desdeJson(
      AppScope.of(context).config.aventura,
      age.isKid ? 'ninos' : 'adultos',
    );
    var siguiente = 0;
    return [
      for (final act in secuencia.actividades)
        if (act == Actividad.pregunta)
          _Kind.trivia
        else
          juegos[siguiente++ % juegos.length],
    ];
  }

  /// La rueda de juegos de esta parada, sin las preguntas.
  List<_Kind> _juegosDe(AgeGroup age) {
    final i = widget.stopIndex;
    // Una sola rueda de juegos distintos para todo el mapa: cada parada toma
    // los siguientes de la rueda, así ninguno se repite hasta que pasaron
    // todos (atrapar sale una sola vez por vuelta).
    if (age.isKid) {
      final little = age == AgeGroup.kids3to6;
      final wheel = <_Kind>[
        _Kind.atrapar,
        _Kind.carrera,
        _Kind.rompecabezas,
        _Kind.escena,
        little ? _Kind.oveja : _Kind.bloques,
        _Kind.elegir,
        _Kind.memoria,
        little ? _Kind.historia : _Kind.oveja,
        if (!little) _Kind.honda,
        if (!little) _Kind.historia,
      ];
      // Se devuelve la rueda entera arrancando donde le toca a esta
      // parada: la secuencia decide cuántos de esos juegos se usan.
      final start = (widget.globalIndex * 3) % wheel.length;
      return [
        for (var k = 0; k < wheel.length; k++)
          wheel[(start + k) % wheel.length],
      ];
    }
    // Grandes: primero los de leer y después los de jugar, y en la última
    // parada de la zona se suma «ordenar», que es el más difícil.
    const salon = [
      _Kind.ordenar,
      _Kind.bloques,
      _Kind.memoria,
      _Kind.honda,
      _Kind.rompecabezas,
      _Kind.escena,
    ];
    return [
      i.isEven ? _Kind.verdaderoFalso : _Kind.completar,
      for (var k = 0; k < salon.length; k++)
        salon[(widget.globalIndex + k) % salon.length],
      if (_isFinal) _Kind.ordenar,
    ];
  }

  /// Dibujos de esta parada para las cartas de memoria.
  List<String> get _stopPictures {
    final cfg = _stop.kidsGame;
    return {
      for (final k in const [
        'buenos',
        'correctos',
        'otros',
        'premios',
        'malos',
      ])
        for (final a in (cfg[k] as List? ?? const []).cast<String>())
          if (!a.startsWith('obstaculos/')) gameAsset(a),
    }.toList();
  }

  /// Juego de acción de la zona (carrera o atrapar) distinto al de esta parada.
  /// Juego propio de la parada; si es "atrapar" y la parada anterior de la
  /// zona también lo era, se corre en su lugar.
  Map<String, dynamic> get _ownGame {
    final cfg = _stop.kidsGame;
    final i = widget.stopIndex;
    if (cfg['tipo'] == 'atrapar' &&
        i > 0 &&
        widget.zone.stops[i - 1].kidsGame['tipo'] == 'atrapar') {
      return _carrera;
    }
    return cfg;
  }

  /// Juego de ese tipo: el de esta parada si coincide; si no, otro de la zona.
  Map<String, dynamic>? _ofType(String tipo) {
    if (_stop.kidsGame['tipo'] == tipo) return _stop.kidsGame;
    final stops = widget.zone.stops;
    for (var k = 1; k < stops.length; k++) {
      final st = stops[(widget.stopIndex + k) % stops.length];
      if (st.kidsGame['tipo'] == tipo) return st.kidsGame;
    }
    return null;
  }

  /// Una carrera de la zona o, si no tiene, una con fondo parecido.
  Map<String, dynamic> get _carrera {
    for (final st in widget.zone.stops) {
      if (st.kidsGame['tipo'] == 'carrera') return st.kidsGame;
    }
    // Carrera por defecto (contenido/recursos/assets/juegos/juegos.json).
    final fondos = JuegosDatos.lista('carrera_por_defecto.fondos');
    final f = fondos.isEmpty ? '' : fondos[widget.zoneNumber % fondos.length];
    return {
      'tipo': 'carrera',
      'pedido': JuegosDatos.texto('carrera_por_defecto.pedido') ?? '',
      'fondo': 'assets/juegos/fondos/carrera-$f.webp',
      'obstaculos': JuegosDatos.lista('carrera_por_defecto.obstaculos'),
      'premios': JuegosDatos.lista('carrera_por_defecto.premios'),
    };
  }

  Map<String, dynamic>? get _zoneAction {
    // Si el juego propio es de caer o es elegir, la acción es correr.
    final own = _ownGame['tipo'];
    if (own != 'carrera') return _carrera;
    for (final st in widget.zone.stops) {
      final t = st.kidsGame['tipo'];
      if ((t == 'carrera' || t == 'atrapar') && t != own) return st.kidsGame;
    }
    for (final st in widget.zone.stops) {
      final t = st.kidsGame['tipo'];
      if (t == 'carrera' || t == 'atrapar') return st.kidsGame;
    }
    return null;
  }

  Widget _kidsGame(
    Map<String, dynamic> cfg,
    AppScopeData s, {
    bool challenge = false,
  }) {
    final easy = s.ageGroup == AgeGroup.kids3to6;
    final key = ValueKey('$_round-${_testStars.length}');
    return switch (cfg['tipo']) {
      'atrapar' => AtraparGame(
        key: key,
        // De fondo, el paisaje del mundo (el de su carrera), suave.
        config: {'fondo_imagen': _carrera['fondo'], ...cfg},
        easy: easy,
        challenge: challenge,
        characterId: s.characterId,
        onFinish: _testDone,
        alJuntar: _juntar,
      ),
      'carrera' => CarreraGame(
        key: key,
        config: cfg,
        easy: easy,
        challenge: challenge,
        characterId: s.characterId,
        onFinish: _testDone,
        alJuntar: _juntar,
      ),
      _ => ElegirGame(key: key, config: cfg, easy: easy, onFinish: _testDone),
    };
  }

  Widget _game(AppScopeData s) {
    final kids = s.ageGroup.isKid;
    final easy = s.ageGroup == AgeGroup.kids3to6;
    final key = ValueKey('$_round-${_testStars.length}');
    final kind = _plan[_testStars.length];
    // Música del juego de esta prueba (o la de historias).
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(Musica.instance.entrar(kind.name)),
    );
    switch (kind) {
      case _Kind.own:
        return _kidsGame(_ownGame, s, challenge: _isFinal);
      case _Kind.atrapar:
        return _kidsGame(
          _ofType('atrapar') ?? _carrera,
          s,
          challenge: _isFinal,
        );
      case _Kind.carrera:
        return _kidsGame(_carrera, s, challenge: _isFinal);
      case _Kind.elegir:
        return _kidsGame(_ofType('elegir') ?? _carrera, s);
      case _Kind.tocar:
        return TocaGame(key: key, level: _level(s), onFinish: _testDone);
      case _Kind.oveja:
        return RebanoGame(
          key: key,
          ageLevel: _level(s),
          startLevel: 1,
          showIntro: false,
          onRun: (
            stars, {
            required level,
            espigas = 0,
            talentos = 0,
            lamps = 0,
            datos = const {},
          }) => _testDone(stars),
        );
      case _Kind.bloques:
        return BloquesGame(key: key, level: _level(s), onFinish: _testDone);
      case _Kind.honda:
        return HondaGame(key: key, level: _level(s), onFinish: _testDone);
      case _Kind.escena:
        final e = escenaParaArmar(widget.zone.id);
        if (e == null) {
          return _level(s) == 0
              ? OvejaGame(
                  key: key,
                  level: 0,
                  characterId: s.characterId,
                  onFinish: _testDone,
                  alJuntar: _juntar,
                )
              : BloquesGame(key: key, level: _level(s), onFinish: _testDone);
        }
        return EscenaGame(
          key: key,
          escena: e,
          level: _level(s),
          onFinish: _testDone,
        );
      case _Kind.historia:
        // Una historia distinta en cada parada (primero las no vistas).
        _story ??= StoryCatalog.pickFor(
          widget.zone.id,
          widget.globalIndex,
        ).then(_conRecursos);
        return FutureBuilder<Historia?>(
          key: key,
          future: _story,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (_saliendo) return const SizedBox.shrink();
            final h = snap.data;
            if (h == null) {
              // Zona sin historias: la parada sigue con lo demás.
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _testDone(3);
              });
              return const SizedBox.shrink();
            }
            return StoryPlayer(
              historia: h,
              minSeconds: 3,
              onFinish: () async {
                // Personajes nuevos en la historia: aviso antes de seguir.
                await avisarPersonajesNuevos(context, h);
                if (mounted) _testDone(3);
              },
            );
          },
        );
      case _Kind.accion:
        final cfg = _zoneAction;
        if (cfg == null) return _kidsGame(_stop.kidsGame, s, challenge: true);
        return _kidsGame(cfg, s, challenge: true);
      case _Kind.memoria:
        return MemoriaGame(
          key: key,
          pairs: easy ? (_isFinal ? 4 : 3) : (kids ? 6 : 8),
          seconds: easy ? 75 : (kids ? 90 : 75),
          pictures: _stopPictures,
          onFinish: _testDone,
        );
      case _Kind.rompecabezas:
        final scenes = JuegosDatos.lista(
          'rompecabezas_por_zona.${widget.zone.id}',
        );
        if (scenes.isNotEmpty) {
          return RompecabezasGame(
            key: key,
            image: scenes[widget.stopIndex % scenes.length],
            side: easy ? (_isFinal ? 3 : 2) : (kids ? 3 : 4),
            seconds: easy ? 90 : (kids ? 120 : 150),
            source: const Rect.fromLTWH(0, 0, 1, 1),
            onFinish: _testDone,
          );
        }
        // Un mundo por capas no tiene una ilustración para recortar: su
        // fondo es liso y daría un rompecabezas de puro pasto. Se juega a
        // la memoria con los dibujos de la parada.
        final img = widget.zone.image;
        if (img == null) {
          return MemoriaGame(
            key: key,
            pairs: easy ? (_isFinal ? 4 : 3) : (kids ? 6 : 8),
            seconds: easy ? 75 : (kids ? 90 : 75),
            pictures: _stopPictures,
            onFinish: _testDone,
          );
        }
        return RompecabezasGame(
          key: key,
          image: img,
          side: easy ? (_isFinal ? 3 : 2) : (kids ? 3 : 4),
          seconds: easy ? 90 : (kids ? 120 : 150),
          source: Rect.fromCenter(
            center: Offset(_stop.x, _stop.y),
            width: 0.85,
            height: 0.85 * widget.zone.width / widget.zone.height,
          ),
          onFinish: _testDone,
        );
      case _Kind.trivia:
        return TriviaStopGame(
          key: key,
          questions: widget.zone.questions,
          books: _books,
          formats: const ['opciones', 'quien_dijo'],
          count: _isFinal ? 4 : 3,
          seconds: kids ? 35 : 20,
          onFinish: _testDone,
        );
      case _Kind.verdaderoFalso:
        return TriviaStopGame(
          key: key,
          questions: widget.zone.questions,
          books: _books,
          formats: const ['verdadero_falso'],
          count: 4,
          seconds: 12,
          title: Interfaz.t(
            'stop_games.juegos.verdadero_o_falso',
            'Verdadero o falso',
          ),
          onFinish: _testDone,
        );
      case _Kind.completar:
        return TriviaStopGame(
          key: key,
          questions: widget.zone.questions,
          books: _books,
          formats: const ['completar'],
          count: 3,
          seconds: 25,
          title: Interfaz.t(
            'stop_games.juegos.completa_el_versiculo',
            'Completa el versículo',
          ),
          onFinish: _testDone,
        );
      case _Kind.ordenar:
        return OrdenarGame(
          key: key,
          events: [for (final st in widget.zone.stops) st.title],
          seconds: _isFinal ? 90 : 75,
          onFinish: _testDone,
        );
    }
  }

  Future<void> _readBible() async {
    var repo = await BibleRepository.elegida(AppScope.of(context).preferences);
    BibleBook? book;
    try {
      book = await repo.book(_stop.bookId);
    } catch (fallo, pila) {
      // La elegida todavía no se descargó: la que viene en el juego.
      Errores.anotar(fallo, pila, 'stop_game_screen.readBible');
      repo = BibleRepository();
      book = await repo.book(_stop.bookId);
    }
    final libro = book;
    final version = repo;
    if (libro == null || !mounted) return;
    await Navigator.of(context).push(
      RutaServidor<void>(
        builder: (_) => BibleReaderScreen(
          repository: version,
          book: libro,
          chapter: _stop.chapter,
        ),
      ),
    );
  }
}
