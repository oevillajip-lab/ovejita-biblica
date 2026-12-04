import 'accessory_catalog.dart';

/// Estantes de tesoros: se compran y se pueden tener varios. Cada estante es
/// una hoja y cada tesoro va en un lugar de un estante, guardado en los
/// accesorios puestos como `tesoro:<estante>:<lugar>`. La versión anterior
/// usaba `tesoro:<lugar>` con un solo estante puesto en `estante`; eso se lee
/// como lugares de ese estante y al guardar se pasa a la clave nueva.
abstract final class Estantes {
  /// Clave de un lugar de un estante.
  static String clave(String estante, int lugar) => 'tesoro:$estante:$lugar';

  /// Estantes de la lista [ids] que existen, del más barato al más caro (la
  /// última hoja es la más grande).
  static List<Accessory> ordenar(AccessoryCatalog c, Iterable<String> ids) {
    final out = <Accessory>[
      for (final id in ids.toSet())
        if (c.byId(id) case final a?
            when c.seccionDe(a).modo == ModoSeccion.estante)
          a,
    ];
    out.sort((a, b) {
      final p = (a.precio ?? 0).compareTo(b.precio ?? 0);
      return p != 0 ? p : a.id.compareTo(b.id);
    });
    return out;
  }

  /// Estantes que tiene el jugador.
  static List<Accessory> propios(AccessoryCatalog c, Map<String, int> tengo) =>
      ordenar(c, [
        for (final e in tengo.entries)
          if (e.value > 0) e.key,
      ]);

  /// Estantes que se ven en la ovejita de otro: el de su ícono y los que
  /// tienen tesoros.
  static List<Accessory> deOtro(
    AccessoryCatalog c,
    Map<String, String> puestos,
  ) {
    final ids = <String>[?puestos['estante']];
    for (final k in puestos.keys) {
      final p = k.split(':');
      if (p.length == 3 && p[0] == 'tesoro') ids.add(p[1]);
    }
    return ordenar(c, ids);
  }

  /// Tesoros puestos por estante: estante -> (lugar -> id). Las claves
  /// viejas (`tesoro:<n>`) van al estante [viejo].
  static Map<String, Map<int, String>> porEstante(
    Map<String, String> puestos, {
    String? viejo,
  }) {
    final out = <String, Map<int, String>>{};
    for (final e in puestos.entries) {
      final p = e.key.split(':');
      if (p.first != 'tesoro') continue;
      if (p.length == 3) {
        final i = int.tryParse(p[2]);
        if (i != null) (out[p[1]] ??= {})[i] = e.value;
      } else if (p.length == 2 && viejo != null) {
        final i = int.tryParse(p[1]);
        if (i != null) (out[viejo] ??= {})[i] ??= e.value;
      }
    }
    return out;
  }

  /// Lo puesto, listo para guardar: tesoros con la clave nueva y solo en
  /// lugares que existen de estantes que tiene; `estante` = el más caro (el
  /// del ícono que ven los demás).
  static Map<String, String> normalizar(
    Map<String, String> puestos,
    List<Accessory> propios,
  ) {
    final viejo = puestos['estante'] ?? propios.firstOrNull?.id;
    final por = porEstante(puestos, viejo: viejo);
    final out = <String, String>{
      for (final e in puestos.entries)
        if (!e.key.startsWith('tesoro:') && e.key != 'estante') e.key: e.value,
    };
    final vistos = <String>{};
    for (final est in propios) {
      final total = est.lugares?.total ?? 0;
      for (final l in (por[est.id] ?? const <int, String>{}).entries) {
        if (l.key < total && vistos.add(l.value)) {
          out[clave(est.id, l.key)] = l.value;
        }
      }
    }
    if (propios.isNotEmpty) out['estante'] = propios.last.id;
    return out;
  }

  /// Primer lugar libre, de la primera hoja a la última.
  static ({String estante, int lugar})? libre(
    List<Accessory> propios,
    Map<String, String> puestos,
  ) {
    final por = porEstante(puestos, viejo: puestos['estante']);
    for (final est in propios) {
      final ocupados = por[est.id] ?? const {};
      for (var i = 0; i < (est.lugares?.total ?? 0); i++) {
        if (!ocupados.containsKey(i)) return (estante: est.id, lugar: i);
      }
    }
    return null;
  }

  /// Cuántos tesoros hay puestos.
  static int cuantos(Map<String, String> puestos) =>
      puestos.keys.where((k) => k.startsWith('tesoro:')).length;
}
