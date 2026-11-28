/// Moneda del juego. Hoy se llama "Pasos", pero el nombre y el ícono vienen
/// de la configuración remota (`app_config.currency`), así que se pueden
/// cambiar sin publicar otra versión.
class CurrencyDefinition {
  const CurrencyDefinition({
    required this.name,
    required this.longName,
    required this.iconAsset,
  });

  /// Nombre corto para botones y contadores: "Pasos".
  final String name;

  /// Nombre completo para el tutorial: "Pasos del Peregrino".
  final String longName;

  /// Archivo del ícono dentro de assets/icons/.
  final String iconAsset;

  static const pasos = CurrencyDefinition(
    name: 'Pasos',
    longName: 'Pasos del Peregrino',
    iconAsset: 'icono-pasos.svg',
  );

  factory CurrencyDefinition.fromJson(Map<String, dynamic> json) {
    return CurrencyDefinition(
      name: json['name'] as String? ?? pasos.name,
      longName: json['long_name'] as String? ?? pasos.longName,
      iconAsset: json['icon'] as String? ?? pasos.iconAsset,
    );
  }
}
