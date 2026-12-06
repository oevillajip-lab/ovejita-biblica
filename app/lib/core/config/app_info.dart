import '../interfaz/interfaz.dart';

/// Datos de la app que se muestran al jugador.
class AppInfo {
  AppInfo._();

  /// Getter, no `static final`: así el servidor lo puede cambiar aunque se
  /// lea antes de que termine de cargar la interfaz (ver AppTypography).
  static String get name => Interfaz.t(
    'config.app_info.ovi_aventura_biblica',
    'Ovi: aventura bíblica',
  );

  /// Versión visible de respaldo. La real se lee del teléfono
  /// (UpdateService.installedVersion): queda fija hasta que se publica una
  /// versión nueva; el número de compilación no se muestra.
  static const version = '1.0.0';
}
