/// Logros que manda el servidor (función logros_estado). La lista, las metas
/// y los premios viven en contenido/recursos/assets/logros/logros.json; el
/// servidor cuenta, da y paga. Esta pantalla solo muestra.
class Logro {
  const Logro({
    required this.id,
    required this.grupo,
    required this.nombre,
    required this.texto,
    required this.meta,
    required this.valor,
    required this.premio,
    required this.ganado,
    this.medalla,
  });

  final String id;
  final String grupo;
  final String nombre;
  final String texto;
  final int meta;
  final int valor;
  final int premio;
  final bool ganado;

  /// Imagen propia del logro (null: la del grupo).
  final String? medalla;

  factory Logro.fromJson(Map<String, dynamic> j) => Logro(
    id: (j['id'] as String?) ?? '',
    grupo: (j['grupo'] as String?) ?? '',
    nombre: (j['nombre'] as String?) ?? '',
    texto: (j['texto'] as String?) ?? '',
    meta: ((j['meta'] as num?)?.toInt() ?? 1).clamp(1, 1 << 30),
    valor: (j['valor'] as num?)?.toInt() ?? 0,
    premio: (j['premio'] as num?)?.toInt() ?? 0,
    ganado: j['ganado'] == true,
    medalla: j['medalla'] as String?,
  );
}

class LogroGrupo {
  const LogroGrupo(this.id, this.nombre, this.medalla);

  final String id;
  final String nombre;

  /// Medalla del grupo: la propia o `assets/logros/<id>.png`.
  final String medalla;

  factory LogroGrupo.fromJson(Map<String, dynamic> j) {
    final id = (j['id'] as String?) ?? '';
    return LogroGrupo(
      id,
      (j['nombre'] as String?) ?? id,
      (j['medalla'] as String?) ?? 'assets/logros/$id.png',
    );
  }
}

class LogrosEstado {
  const LogrosEstado({
    this.grupos = const [],
    this.logros = const [],
    this.nuevos = const [],
  });

  final List<LogroGrupo> grupos;
  final List<Logro> logros;

  /// Ids que el servidor acaba de dar al abrir.
  final List<String> nuevos;

  factory LogrosEstado.fromJson(Object? datos) {
    if (datos is! Map) return const LogrosEstado();
    List<Map<String, dynamic>> lista(Object? l) => [
      for (final x in (l is List ? l : const []))
        if (x is Map) Map<String, dynamic>.from(x),
    ];
    return LogrosEstado(
      grupos: [for (final g in lista(datos['grupos'])) LogroGrupo.fromJson(g)],
      logros: [for (final l in lista(datos['logros'])) Logro.fromJson(l)],
      nuevos: [
        for (final n
            in (datos['nuevos'] is List ? datos['nuevos'] as List : const []))
          '$n',
      ],
    );
  }

  /// Los logros en el orden de sus grupos (y dentro, como vienen).
  List<(LogroGrupo, List<Logro>)> porGrupo() {
    final vistos = <String>{};
    final salida = <(LogroGrupo, List<Logro>)>[];
    for (final g in grupos) {
      final suyos = logros.where((l) => l.grupo == g.id).toList();
      vistos.add(g.id);
      if (suyos.isNotEmpty) salida.add((g, suyos));
    }
    // Logros de un grupo que no está en la lista: igual se muestran.
    final sueltos = logros.where((l) => !vistos.contains(l.grupo)).toList();
    if (sueltos.isNotEmpty) {
      salida.add((
        const LogroGrupo('', 'Otros', 'assets/logros/otros.png'),
        sueltos,
      ));
    }
    return salida;
  }
}
