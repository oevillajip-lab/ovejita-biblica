/// Valores públicos que se pasan al compilar con `--dart-define`.
///
/// Aquí solo van valores que pueden estar en el teléfono. Las claves secretas
/// viven únicamente en el servidor (ver docs/seguridad.md).
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// Si faltan los valores, la app arranca en modo sin conexión con la
  /// configuración por defecto.
  static bool get hasSupabase =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
}
