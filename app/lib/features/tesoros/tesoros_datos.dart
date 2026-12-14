import '../../core/accessories/accessory_catalog.dart';
import '../../core/errores/errores.dart';

/// Lo que un jugador ganó jugando y no se viste: sus medallas y sus tesoros
/// (la paloma con el olivo, el pergamino, la honda…). No se compran, no se
/// ponen y no se pierden: se miran.
class TesorosDe {
  const TesorosDe({
    this.medallas = const <Accessory>[],
    this.tesoros = const <Accessory>[],
  });

  /// Lo propio: sale de lo que uno tiene, así que se ve también sin conexión.
  factory TesorosDe.propios(
    AccessoryCatalog? catalogo,
    Map<String, int> tiene,
  ) {
    if (catalogo == null) return const TesorosDe();
    List<Accessory> deSeccion(String seccion) => [
      for (final a in catalogo.items)
        if (a.slot == seccion && (tiene[a.id] ?? 0) > 0) a,
    ];
    return TesorosDe(
      medallas: deSeccion(seccionMedalla),
      tesoros: deSeccion(seccionTesoro),
    );
  }

  /// Lo de otro jugador: lo manda el servidor en su perfil (perfil_jugador →
  /// 'medallas' y 'tesoros').
  factory TesorosDe.desdeJson(Object? medallas, Object? tesoros) => TesorosDe(
    medallas: _lista(medallas, 'perfil_jugador.medallas'),
    tesoros: _lista(tesoros, 'perfil_jugador.tesoros'),
  );

  final List<Accessory> medallas;
  final List<Accessory> tesoros;

  bool get vacio => medallas.isEmpty && tesoros.isEmpty;

  static List<Accessory> _lista(Object? json, String lugar) {
    final lista = <Accessory>[];
    if (json is! List) return lista;
    for (final m in json) {
      if (m is! Map) continue;
      try {
        lista.add(Accessory.fromJson(Map<String, dynamic>.from(m)));
      } catch (fallo, pila) {
        Errores.anotar(fallo, pila, lugar);
      }
    }
    return lista;
  }
}
