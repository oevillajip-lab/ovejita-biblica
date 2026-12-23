// Juegos web: lo que el juego le dice a la app y lo que la app le cuenta al
// juego. Ver docs/juegos-web.md.
part of '../juego_web.dart';

/// Un mensaje del juego (JSON con «tipo»); null si no se entiende.
Map<String, dynamic>? mensajeDeJuegoWeb(String texto) {
  try {
    final m = jsonDecode(texto);
    return m is Map<String, dynamic> && m['tipo'] is String ? m : null;
  } on FormatException {
    return null;
  }
}

int _entero(Object? v, int si, {int min = 0, int max = 1 << 30}) =>
    v is num ? v.toInt().clamp(min, max) : si;

extension _Puente on _JuegoWebState {
  /// Le pasa al juego con qué empezar (una sola vez).
  void _iniciar() {
    final web = _web;
    if (web == null || _iniciado || !mounted) return;
    _iniciado = true;
    final app = AppScope.of(context);
    final p = widget.partida;
    final datos = {
      'modo': p.modo.name,
      'edad': p.edad,
      'nivel': p.nivel,
      'personaje': app.mascot?.characterId ?? p.personaje,
      'noche': DayPhase.now() == DayPhase.night,
      'puntos': app.config.pesosDe(widget.id),
      'ajustes': widget.ajustes,
      'mejoras': p.mejoras,
      'lampara': p.lampara,
      'semilla': ?p.semilla,
      'desafio': p.desafio,
      'parada': {...p.parada, 'facil': p.facil, 'final': p.dificil},
    };
    unawaited(
      web
          .runJavaScript(
            'window.oviIniciar && window.oviIniciar(${jsonEncode(datos)});',
          )
          .catchError(
            (Object fallo, StackTrace pila) =>
                Errores.anotar(fallo, pila, 'juego_web.iniciar'),
          ),
    );
  }

  void _recibir(String texto) {
    final m = mensajeDeJuegoWeb(texto);
    if (m == null || !mounted) return;
    switch (m['tipo']) {
      // El juego ya puede recibir los datos (si cargó antes de avisar).
      case 'listo':
        _iniciado = false;
        _iniciar();
        // Recién ahora se puede jugar: lo que tardó en bajarse no cuenta.
        Marcador.instancia.relojDesdeAhora();
      case 'sumar':
        if (m['que'] case final String que) {
          Marcador.instancia.sumar(que, _entero(m['n'], 1, min: 1, max: 50));
        }
      case 'sonido':
        if (m['nombre'] case final String nombre) {
          unawaited(Sonidos.instance.tocar(nombre));
        }
      case 'vibrar':
        switch (m['fuerza']) {
          case 'fuerte':
            Vibrar.fuerte();
          case 'golpe':
            Vibrar.golpe();
          default:
            Vibrar.suave();
        }
      case 'error':
        Errores.anotar(
          'juego web ${widget.id}: ${m['mensaje']}',
          StackTrace.current,
          'juego_web.js',
        );
      case 'fin':
        if (_termino) return;
        _termino = true;
        final datos = <String, int>{
          if (m['datos'] case final Map<String, dynamic> d)
            for (final e in d.entries)
              if (e.value is num) e.key: (e.value as num).toInt(),
        };
        final p = widget.partida;
        final estrellas = _entero(m['estrellas'], 0, max: 3);
        switch (p.modo) {
          case ModoPartida.desafio:
            final mk = m['marca'];
            final marca = mk is Map<String, dynamic> ? mk : const {};
            p.alMarca?.call(
              MarcaDesafio(
                ms: _entero(marca['ms'], 0, max: 24 * 3600 * 1000),
                puntos: _entero(marca['puntos'], 0),
                extra: _entero(marca['extra'], 0, max: 999),
                completo: marca['completo'] != false,
                datos: {
                  if (marca['datos'] case final Map<String, dynamic> d)
                    for (final e in d.entries)
                      if (e.value is num) e.key: (e.value as num).toInt(),
                },
              ),
            );
          case ModoPartida.parada:
            // Las espigas y talentos que juntó (si el juego los cobra en la
            // aventura: games.config.web.juntables_en_parada).
            if (widget.ajustes['juntables_en_parada'] == true) {
              for (var i = 0; i < _entero(m['espigas'], 0, max: 99); i++) {
                p.alJuntar?.call(Juntable.espiga);
              }
              for (var i = 0; i < _entero(m['talentos'], 0, max: 9); i++) {
                p.alJuntar?.call(Juntable.talento);
              }
            }
            p.alEstrellas?.call(estrellas);
          case ModoPartida.libre:
            final inicio = p.nivel;
            p.alCorrer?.call(
              estrellas,
              // Hasta qué nivel llegó (juegos de varias etapas por partida);
              // si no lo dice, uno más si ganó. El servidor pone los topes.
              level: _entero(
                m['nivel'],
                m['gano'] == true ? inicio + 1 : inicio,
                min: inicio,
                max: inicio + 20,
              ),
              espigas: _entero(m['espigas'], 0, max: 99),
              talentos: _entero(m['talentos'], 0, max: 9),
              // La lamparita escondida, si la atrapó (solo si había una).
              lamps: p.lampara ? _entero(m['lamparas'], 0, max: 1) : 0,
              datos: datos,
            );
        }
    }
  }
}
