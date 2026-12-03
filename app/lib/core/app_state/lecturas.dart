// Estado general: Biblia e historias (lo leído y visto, por partida).
part of '../app_state.dart';

extension AppStateLecturas on AppState {
  /// Lecturas que todavía dan Lámpara hoy.
  Future<int> bibleReadsLeft() async {
    try {
      return ((await _client.rpc('bible_reads_left')) as num).toInt();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.bibleReadsLeft');
      return 0;
    }
  }

  /// Avisa que se leyó un capítulo de la Biblia. La primera vez del día
  /// da una Lámpara. Sin conexión queda anotado ([openedAt] = cuándo empezó
  /// a leer) y la Lámpara llega al reconectarse.
  Future<PremioLectura> readBibleChapter({DateTime? openedAt}) async {
    if (auth.currentUser == null) return PremioLectura.ninguno;
    try {
      final data = Map<String, dynamic>.from(
        await _client.rpc('read_bible_chapter') as Map,
      );
      _bibleReadToday = ((data['reads_left'] as num?) ?? 0) <= 0;
      applyTotals(data);
      return (data['lamps_awarded'] as num?) == 1
          ? PremioLectura.lampara
          : PremioLectura.ninguno;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.readBibleChapter');
      var premio = PremioLectura.ninguno;
      if (!_bibleReadToday) {
        await _addPending(
          PartidaPendiente(
            id: PartidaPendiente.newId(),
            kind: 'biblia',
            startedAt:
                openedAt ?? DateTime.now().subtract(const Duration(minutes: 1)),
            finishedAt: DateTime.now(),
          ),
        );
        _bibleReadToday = true;
        premio = PremioLectura.pendiente;
      }
      _goOffline();
      return premio;
    }
  }

  /// Trae del servidor los capítulos leídos de esta partida (sin conexión,
  /// los guardados).
  Future<void> cargarCapitulosLeidos() async {
    final user = auth.currentUser;
    if (user == null) return;
    final partida = _partida;
    try {
      final rows = await _client
          .from('bible_chapters_read')
          .select('libro, capitulo')
          .eq('slot', partida)
          .timeout(const Duration(seconds: 10));
      _capitulosLeidos = {
        for (final r in rows) '${r['libro']}:${r['capitulo']}',
        ..._marcasPendientes,
      };
      unawaited(
        SesionGuardada.merge(user.id, {
          'leidos:$partida': _capitulosLeidos.toList(),
        }),
      );
    } on Object catch (error) {
      debugPrint('Biblia: no se pudieron traer los leídos ($error)');
      final guardados = (await SesionGuardada.load(
        user.id,
      ))?['leidos:$partida'];
      _capitulosLeidos = {
        if (guardados is List) ...guardados.cast<String>(),
        ..._marcasPendientes,
      };
    }
    _avisar();
  }

  void _marcarLeido(String ref) {
    if (!_capitulosLeidos.add(ref)) return;
    final user = auth.currentUser;
    if (user != null) {
      unawaited(
        SesionGuardada.merge(user.id, {
          'leidos:$_partida': _capitulosLeidos.toList(),
        }),
      );
    }
    _avisar();
  }

  /// Trae del servidor las historias vistas de esta partida (el álbum y qué
  /// historia sale después). Las que el teléfono tenía guardadas de antes
  /// se suben una vez.
  Future<void> cargarHistoriasVistas() async {
    final user = auth.currentUser;
    if (user == null) return;
    final partida = _partida;
    final viejas = await StoryCatalog.tomarVistasViejas();
    _historiasPendientes.addAll(viejas);
    await _enviarHistoriasPendientes();
    Set<String> vistas;
    try {
      final rows = await _client
          .from('historias_vistas')
          .select('ref')
          .eq('slot', partida)
          .timeout(const Duration(seconds: 10));
      vistas = {for (final r in rows) r['ref'] as String};
      unawaited(
        SesionGuardada.merge(user.id, {'historias:$partida': vistas.toList()}),
      );
    } on Object catch (error) {
      debugPrint('Historias: no se pudieron traer las vistas ($error)');
      final guardadas = (await SesionGuardada.load(
        user.id,
      ))?['historias:$partida'];
      vistas = {if (guardadas is List) ...guardadas.cast<String>()};
    }
    StoryCatalog.ponerVistas({...vistas, ..._historiasPendientes});
    _avisar();
  }

  void _historiaVista(String ref) {
    _historiasPendientes.add(ref);
    final user = auth.currentUser;
    if (user != null) {
      unawaited(
        SesionGuardada.merge(user.id, {
          'historias:$_partida': [...StoryCatalog.vistas],
        }),
      );
    }
    unawaited(_enviarHistoriasPendientes());
  }

  Future<void> _enviarHistoriasPendientes() async {
    if (_historiasPendientes.isEmpty || auth.currentUser == null) return;
    final refs = _historiasPendientes.toList();
    try {
      await _client.rpc('historias_marcar', params: {'p_refs': refs});
      _historiasPendientes.removeAll(refs);
    } on Object catch (error) {
      debugPrint('Historias: vistas pendientes sin enviar ($error)');
    }
  }

  Future<void> _enviarMarcasPendientes() async {
    for (final ref in _marcasPendientes.toList()) {
      final p = ref.split(':');
      try {
        await _client.rpc(
          'marcar_capitulo_leido',
          params: {'p_libro': p.first, 'p_capitulo': int.parse(p.last)},
        );
        _marcasPendientes.remove(ref);
      } on Object catch (error) {
        debugPrint('Biblia: marca pendiente sin enviar ($error)');
        return;
      }
    }
  }

  /// Empieza a leer un capítulo ('capitulo', 'GEN:12') o a ver una historia
  /// ('historia', 'eden|La creación'). El servidor mide el tiempo.
  Future<LecturaEnCurso> empezarLectura(String tipo, String ref) async {
    final ahora = DateTime.now();
    try {
      final data = Map<String, dynamic>.from(
        await _client
                .rpc('empezar_lectura', params: {'p_tipo': tipo, 'p_ref': ref})
                .timeout(const Duration(seconds: 8))
            as Map,
      );
      if (data['ok'] == true) {
        return LecturaEnCurso(
          tipo: tipo,
          ref: ref,
          id: (data['id'] as num).toInt(),
          segundos: (data['segundos'] as num?)?.toInt() ?? 25,
          empezo: ahora,
        );
      }
    } on Object catch (error) {
      debugPrint('Lectura: sin servidor, se mide en el teléfono ($error)');
      _goOffline();
    }
    return LecturaEnCurso(
      tipo: tipo,
      ref: ref,
      id: null,
      segundos: tipo == 'capitulo' ? 25 : 20,
      empezo: ahora,
    );
  }

  /// Termina la lectura: queda marcada y, si corresponde, da la Lámpara
  /// (sin conexión, queda anotada y llega al reconectarse).
  Future<PremioLectura> terminarLectura(LecturaEnCurso l) async {
    semillasUltimaLectura = 0;
    if (l.tipo == 'capitulo') _marcarLeido(l.ref);
    final id = l.id;
    if (id != null) {
      try {
        final data = Map<String, dynamic>.from(
          await _client.rpc('terminar_lectura', params: {'p_id': id}) as Map,
        );
        if (data['ok'] == true) {
          semillasUltimaLectura = (data['semillas'] as num?)?.toInt() ?? 0;
          // Una lectura corta que completó su capítulo: queda leído.
          if (data['capitulo'] case final String cap) _marcarLeido(cap);
          if (l.tipo == 'dia') return PremioLectura.ninguno;
          _bibleReadToday = ((data['quedan'] as num?) ?? 0) <= 0;
          applyTotals(data);
          return (data['lamps_awarded'] as num?) == 1
              ? PremioLectura.lampara
              : PremioLectura.ninguno;
        }
        return PremioLectura.ninguno;
      } on Object catch (error) {
        debugPrint('Lectura: se termina sin conexión ($error)');
      }
    }
    if (l.tipo == 'dia') return PremioLectura.ninguno;
    if (l.tipo == 'capitulo') _marcasPendientes.add(l.ref);
    return readBibleChapter(openedAt: l.empezo);
  }
}
