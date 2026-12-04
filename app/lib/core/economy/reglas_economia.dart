/// Reglas de la economía que la app necesita para mostrar (las mismas que
/// usa el servidor). Vienen de `app_config.economia`, así que se cambian sin
/// compilar; el servidor es quien valida.
class ReglasEconomia {
  const ReglasEconomia({
    this.lamparasMax = 5,
    this.recargaSegundos = 1800,
    this.nivelBase = 100,
  });

  /// Lámparas que se recargan solas.
  final int lamparasMax;

  /// Segundos para recargar una Lámpara.
  final int recargaSegundos;

  /// El nivel L empieza en nivelBase * L * (L - 1) Pasos.
  final int nivelBase;

  static const defaults = ReglasEconomia();

  factory ReglasEconomia.fromJson(Map<String, dynamic> j) {
    int de(Object? m, String k, int d, int min) => m is Map && m[k] is num
        ? ((m[k] as num).toInt()).clamp(min, 100000)
        : d;
    final l = j['lamparas'];
    return ReglasEconomia(
      lamparasMax: de(l, 'max', 5, 1),
      recargaSegundos: de(l, 'recarga_min', 30, 1) * 60,
      nivelBase: de(j['niveles'], 'base', 100, 1),
    );
  }
}
