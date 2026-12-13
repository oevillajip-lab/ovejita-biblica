// Parada: qué juegos tocan en cada parada y con qué datos se abren. Los
// juegos salen del catálogo (CatalogoJuegos) por su id: ninguno se crea acá.
// Qué pruebas hay, en qué orden y con qué números vive en el servidor
// (juegos.json → «paradas»; ver su _ayuda).
part of '../stop_game_screen.dart';

extension _ParadaJuegos on _StopGameScreenState {
  /// El grupo de edad de la rueda: chicos (3 a 6), niños (7 a 11) o grandes.
  String _grupo(AgeGroup age) => switch (age) {
    AgeGroup.kids3to6 => 'chicos',
    AgeGroup.kids7to11 => 'ninos',
    _ => 'grandes',
  };

  /// El plan de la parada: una prueba (su id) por cada paso de la secuencia
  /// que manda el servidor. Los juegos salen de la rueda de su edad y se
  /// repiten si la secuencia pide más; las preguntas son «preguntas».
  List<String> _makePlan(AgeGroup age) {
    final juegos = _juegosDe(age);
    final secuencia = SecuenciaParada.desdeJson(
      AppScope.of(context).config.aventura,
      age.isKid ? 'ninos' : 'adultos',
    );
    var siguiente = 0;
    return [
      for (final act in secuencia.actividades)
        if (act == Actividad.pregunta || juegos.isEmpty)
          'preguntas'
        else
          juegos[siguiente++ % juegos.length],
    ];
  }

  /// La rueda de esta parada (juegos.json → paradas.rueda, la de su grupo): una
  /// sola rueda para todo el mapa; cada parada arranca donde le toca, así no
  /// se repite ninguno hasta que pasaron todos. «primero» va adelante (uno
  /// por parada, alternando) y «final», al final de la última parada del
  /// mundo.
  List<String> _juegosDe(AgeGroup age) {
    final r = JuegosDatos.mapa('paradas.rueda.${_grupo(age)}');
    List<String> ids(Object? v) => [
      for (final x in v is List ? v : const [])
        if (x is String) x,
    ];
    final rueda = ids(r['juegos']);
    final primero = ids(r['primero']);
    final paso = (r['paso'] as num?)?.toInt() ?? 1;
    final start = rueda.isEmpty
        ? 0
        : (widget.globalIndex * paso) % rueda.length;
    return [
      if (primero.isNotEmpty) primero[widget.stopIndex % primero.length],
      for (var k = 0; k < rueda.length; k++) rueda[(start + k) % rueda.length],
      if (_isFinal) ...ids(r['final']),
    ];
  }

  /// Un número de la prueba (juegos.json → paradas.pruebas, la suya): un número
  /// solo, o uno por grupo de edad, con «_final» para la última parada del
  /// mundo (por ejemplo {"chicos": 3, "chicos_final": 4, "grandes": 8}).
  num _valor(Map<String, dynamic> prueba, String k, AgeGroup age, num si) {
    final v = prueba[k];
    if (v is num) return v;
    if (v is! Map) return si;
    final g = _grupo(age);
    for (final clave in [
      if (_isFinal) '${g}_final',
      g,
      if (_isFinal) 'final',
      'normal',
      'todos',
    ]) {
      if (v[clave] case final num n) return n;
    }
    return si;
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

  /// Juego de los chicos con la config de su mundo: el id es su «tipo»
  /// (atrapar o carrera; lo demás, elegir).
  String _idDeTipo(Map<String, dynamic> cfg) => switch (cfg['tipo']) {
    'atrapar' => 'atrapar',
    // La carrera vertical ya no existe: se juega la aventura horizontal (la
    // misma de minijuegos), en el mundo de esta zona.
    'carrera' => 'viajera',
    _ => 'elegir',
  };

  /// ¿La prueba que se juega ahora es un juego acostado (horizontal)?
  bool _horizontalAhora(AppScopeData s) {
    if (_phase != _Phase.playing || _testStars.length >= _plan.length) {
      return false;
    }
    final id = _partidaDe(_plan[_testStars.length], s).$1;
    final web = AppScope.of(context).config.games[id]?.config['web'];
    return web is Map && web['horizontal'] == true;
  }

  Widget _game(AppScopeData s) {
    final key = ValueKey('$_round-${_testStars.length}');
    final prueba = _plan[_testStars.length];
    // Música del juego de esta prueba (o la de historias).
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(Musica.instance.entrar(prueba)),
    );
    if (prueba == 'historia') return _historia(key);
    final (id, partida) = _partidaDe(prueba, s);
    final juego = CatalogoJuegos.abrir(
      AppScope.of(context).config,
      id,
      partida,
    );
    if (juego == null) {
      // Un id que la app no conoce (y el servidor no tiene en HTML): la
      // prueba pasa sola, sin trabar la parada.
      Errores.anotar(
        'parada: juego desconocido «$id»',
        StackTrace.current,
        'stop_game.juego',
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _testDone(3);
      });
      return const SizedBox.shrink();
    }
    return KeyedSubtree(key: key, child: juego);
  }

  /// Qué juego abre la prueba y con qué datos.
  (String, Partida) _partidaDe(String prueba, AppScopeData s) {
    final age = s.ageGroup;
    final cfg = JuegosDatos.mapa('paradas.pruebas.$prueba');
    var id = cfg['juego'] is String ? cfg['juego'] as String : prueba;
    var parada = <String, dynamic>{
      for (final e in cfg.entries)
        if (e.key != 'juego' && e.key != '_ayuda') e.key: e.value,
    };
    var extras = const <String>[];
    var dificil = _isFinal;
    // Los juegos de los chicos usan la config de su mundo (mapa.json).
    Map<String, dynamic>? delMundo;
    switch (prueba) {
      case 'propio':
        delMundo = _ownGame;
      case 'atrapar':
        delMundo = _ofType('atrapar') ?? _carrera;
      case 'carrera':
        delMundo = _carrera;
      case 'elegir':
        delMundo = _ofType('elegir') ?? _carrera;
        dificil = false;
      case 'accion':
        delMundo = _zoneAction ?? _stop.kidsGame;
        dificil = true;
    }
    if (delMundo != null) {
      id = _idDeTipo(delMundo);
      parada = {
        // De fondo de atrapar, el paisaje del mundo (el de su carrera).
        if (id == 'atrapar') 'fondo_imagen': _carrera['fondo'],
        if (id == 'viajera') ...{
          'nivel': widget.zoneNumber,
          'largo_factor': JuegosDatos.numero('paradas.largo_viajera', 0.25),
        },
        ...delMundo,
      };
    }
    // Escena para armar: si el mundo no tiene, otro juego (el que diga la
    // prueba para cada edad).
    if (id == 'escena') {
      final armar = JuegosDatos.mapa('escenas_para_armar.${widget.zone.id}');
      final lugares = armar['lugares'];
      if (lugares is List && lugares.isNotEmpty) {
        parada = {
          ...parada,
          'titulo': armar['titulo'],
          'fondo': armar['fondo'],
          'lugares': lugares,
          'nombres': {
            for (final l in lugares)
              if (l is List && l.isNotEmpty)
                l.first.toString(): _nombreDe(l.first.toString()),
          },
        };
      } else {
        final otro = cfg['sin_escena'];
        id = otro is Map
            ? (otro[_grupo(age)] ?? otro['todos'] ?? 'bloques') as String
            : 'bloques';
      }
    }
    // Rompecabezas: la escena del mundo o un pedazo de su ilustración
    // alrededor de la parada. Un mundo por capas no tiene ilustración: se
    // juega a la memoria con los dibujos de la parada.
    if (id == 'rompecabezas') {
      final escenas = JuegosDatos.lista(
        'rompecabezas_por_zona.${widget.zone.id}',
      );
      final img = widget.zone.image;
      if (escenas.isNotEmpty) {
        final imagen = escenas[widget.stopIndex % escenas.length];
        parada['imagen'] = imagen;
        extras = [imagen];
      } else if (img != null) {
        const ancho = 0.85;
        final alto = ancho * widget.zone.width / widget.zone.height;
        parada['imagen'] = img;
        parada['recorte'] = {
          'x': (_stop.x - ancho / 2).clamp(0.0, 1.0),
          'y': (_stop.y - alto / 2).clamp(0.0, 1.0),
          'w': ancho,
          'h': alto,
        };
        extras = [img];
      } else {
        id = 'memoria';
        parada = Map<String, dynamic>.from(
          JuegosDatos.mapa('paradas.pruebas.memoria'),
        )..remove('juego');
      }
      parada['lado'] = _valor(parada, 'lado', age, 3);
    }
    if (id == 'memoria') {
      final cartas = _stopPictures;
      parada['cartas'] = cartas;
      parada['parejas'] = _valor(parada, 'parejas', age, 6);
      extras = cartas;
    }
    // Los números por edad, ya resueltos (los juegos reciben uno solo).
    if (id == 'ordenar') {
      parada['eventos'] = [for (final st in widget.zone.stops) st.title];
    }
    for (final k in const ['segundos', 'cantidad']) {
      if (parada[k] is Map) parada[k] = _valor(parada, k, age, 60);
    }
    return (
      id,
      Partida(
        modo: ModoPartida.parada,
        edad: _level(s),
        parada: parada,
        extras: extras,
        contexto: {
          'preguntas': widget.zone.questions,
          'libros': _books,
          'eventos': [for (final st in widget.zone.stops) st.title],
        },
        personaje: s.characterId,
        facil: age == AgeGroup.kids3to6,
        dificil: dificil,
        alEstrellas: _testDone,
        alJuntar: _juntar,
      ),
    );
  }

  /// La historia de la parada (no es un juego: se mira).
  /// El nombre del personaje del álbum (si no está, su id).
  String _nombreDe(String id) =>
      [
        for (final p in personajes)
          if (p.id == id) p.nombre,
      ].firstOrNull ??
      id;

  Widget _historia(Key key) {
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
